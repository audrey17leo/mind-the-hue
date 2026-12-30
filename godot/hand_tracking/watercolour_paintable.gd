extends MeshInstance3D
## Put this on any MeshInstance3D (a building, a tree, a bench) to make it paintable.
## It starts colourless and the watercolour brush brings colour back where you paint.
## The mesh needs UVs that don't overlap. Imported models built for this have them;
## for a whole imported scene, use paint_all.gd instead of adding this by hand.

const SHADER := preload("res://hand_tracking/watercolour_paint.gdshader")
const PAINT_LAYER := 1 << 19          ## physics layer 20, only used by the brush ray

@export var paint_resolution := 0              ## paint texture size; 0 picks one from the object's size
@export var texels_per_metre := 48.0           ## used when paint_resolution is 0
@export_range(0.0, 1.0) var colourless := 0.9  ## how grey it looks before painting
@export var stamp_strength := 0.10             ## how much each brush dab adds; lower = more watercolour glazing
@export var triplanar_scale := 0.0             ## base texture repeats per metre; 0 uses the mesh UVs, below 0 the second UV set
@export var triplanar_by_material := {}        ## per material name, overrides triplanar_scale
@export var finish_by_material := {}           ## what each material is built of, see `finish` in watercolour_paint.gdshader; "Part/Material" beats "Material"
@export var texture_by_material := {}          ## and the painting it wears, for leaves and grass
@export var part := ""
@export var canvas := true                     ## false: this part keeps its own colour and can't be painted
@export var natural_materials: Array = []      ## surfaces with these materials keep their own colour even on a canvas part

var paint_image: Image
var paint_texture: ImageTexture
var px_per_metre := 48.0
var _set_up := false
var _dirty := false
var _mdts: Array[MeshDataTool] = []
var _face_offsets: Array[int] = []
var _stamps := {}                      ## cache of brush dab images by colour and size
var _canvas_surfaces: Array[int] = []


func _ready() -> void:
	setup()


func setup() -> void:
	if _set_up or mesh == null:
		return
	_set_up = true
	add_to_group("paintable")
	set_process(true)

	# a private copy of the mesh with plain arrays: MeshDataTool can read it,
	# and two objects sharing one mesh don't end up sharing paint
	var mats: Array[Material] = []
	for s in mesh.get_surface_count():
		mats.append(get_active_material(s))
	var src := mesh
	var am := ArrayMesh.new()
	for s in src.get_surface_count():
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, src.surface_get_arrays(s))
	mesh = am

	var offset := 0
	var world_area := 0.0
	var uv_area := 0.0
	var sc := global_transform.basis.get_scale()
	var s2 := (sc.x * sc.y + sc.y * sc.z + sc.z * sc.x) / 3.0
	for s in mesh.get_surface_count():
		var mdt := MeshDataTool.new()
		mdt.create_from_surface(mesh, s)
		_mdts.append(mdt)
		_face_offsets.append(offset)
		offset += mdt.get_face_count()
		for f in mdt.get_face_count():
			var a := mdt.get_face_vertex(f, 0)
			var b := mdt.get_face_vertex(f, 1)
			var c := mdt.get_face_vertex(f, 2)
			world_area += (mdt.get_vertex(b) - mdt.get_vertex(a)).cross(mdt.get_vertex(c) - mdt.get_vertex(a)).length() * 0.5 * s2
			var ua := mdt.get_vertex_uv(a)
			var ub := mdt.get_vertex_uv(b) - ua
			var uc := mdt.get_vertex_uv(c) - ua
			uv_area += absf(ub.x * uc.y - ub.y * uc.x) * 0.5

	var res := paint_resolution
	if res <= 0:
		var want := texels_per_metre * sqrt(world_area / maxf(uv_area, 0.0001))
		res = clampi(nearest_po2(int(want)), 256, 2048)
	px_per_metre = res * sqrt(uv_area / maxf(world_area, 0.0001))

	paint_image = Image.create_empty(res, res, false, Image.FORMAT_RGBA8)
	paint_image.fill(Color(0, 0, 0, 0))
	paint_texture = ImageTexture.create_from_image(paint_image)

	for s in mesh.get_surface_count():
		var base := mats[s] as BaseMaterial3D
		var sm := ShaderMaterial.new()
		sm.shader = SHADER
		var tex: Texture2D = null
		var col := Color.WHITE
		var tri := triplanar_scale
		var cutout := false
		if base:
			tex = base.albedo_texture
			col = base.albedo_color
			tri = float(triplanar_by_material.get(base.resource_name, triplanar_scale))
			cutout = base.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
		sm.set_shader_parameter("use_alpha_cutout", cutout)
		sm.set_shader_parameter("albedo_tex", tex)
		sm.set_shader_parameter("use_albedo_tex", tex != null)
		sm.set_shader_parameter("albedo_color", col)
		sm.set_shader_parameter("triplanar_scale", tri)
		sm.set_shader_parameter("paint_tex", paint_texture)
		var kind := base.resource_name if base else ""
		if finish_by_material.has(kind):
			sm.set_shader_parameter("finish", int(finish_by_material.get(part + "/" + kind, finish_by_material[kind])))
			sm.set_shader_parameter("stone", load("res://environment/paint/wc_stone.png"))
		if texture_by_material.has(kind):
			sm.set_shader_parameter("albedo_tex", load(texture_by_material[kind]))
			sm.set_shader_parameter("use_albedo_tex", true)
		var paint_here := canvas and not (base and natural_materials.has(base.resource_name))
		sm.set_shader_parameter("canvas", paint_here)
		if paint_here:
			_canvas_surfaces.append(s)
		sm.set_shader_parameter("colourless", colourless)
		if paint_here and ResourceLoader.exists("res://environment/paint/brushwork.png"):
			sm.set_shader_parameter("brushwork", load("res://environment/paint/brushwork.png"))
		set_surface_override_material(s, sm)

	# collision so the brush ray can find this mesh; it moves with the mesh
	create_trimesh_collision()
	for c in get_children():
		var body := c as StaticBody3D
		if body:
			body.collision_layer = PAINT_LAYER
			body.collision_mask = 0
			body.set_meta("paintable", self)


## True when players can paint this part.
func is_canvas() -> bool:
	return not _canvas_surfaces.is_empty()


## Roughly how far a wash has to spread from any point to cover the whole part, in metres.
func fill_radius() -> float:
	var box := global_transform * get_aabb()
	return box.size.length()


## Wet paint for the whole landmark, shared by all its parts.
func set_water(w: PaintWater) -> void:
	for s in _canvas_surfaces:
		var sm := get_surface_override_material(s) as ShaderMaterial
		if sm:
			sm.set_shader_parameter("water", w.texture())
			sm.set_shader_parameter("water_from", w.origin)
			sm.set_shader_parameter("water_cell", w.cell)
			sm.set_shader_parameter("water_dims", Vector3(w.dims))
			sm.set_shader_parameter("water_across", float(w.across))
			sm.set_shader_parameter("wet_paint", true)


## Places spread evenly over this part, in world space, with the way each one faces: [[where, normal], ...]
func sample_points(per_square_metre: float, most: int) -> Array:
	var areas := PackedFloat32Array()
	var faces: Array = []
	var total := 0.0
	for s in _canvas_surfaces:
		if s >= _mdts.size():
			continue
		var m := _mdts[s]
		for f in m.get_face_count():
			var a := global_transform * m.get_vertex(m.get_face_vertex(f, 0))
			var b := global_transform * m.get_vertex(m.get_face_vertex(f, 1))
			var c := global_transform * m.get_vertex(m.get_face_vertex(f, 2))
			var cr := (b - a).cross(c - a)
			if cr.length() < 1e-6:
				continue
			total += cr.length() * 0.5
			areas.append(total)
			faces.append([a, b, c, (global_transform.basis * m.get_face_normal(f)).normalized()])
	var out := []
	var n := clampi(int(total * per_square_metre), 12, most)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(name))
	if faces.is_empty():
		return out
	for i in n:
		var k := mini(areas.bsearch(total * (i + 0.5) / n), faces.size() - 1)
		var u := rng.randf()
		var v := rng.randf()
		if u + v > 1.0:
			u = 1.0 - u
			v = 1.0 - v
		var q: Array = faces[k]
		out.append([q[0] + (q[1] - q[0]) * u + (q[2] - q[0]) * v, q[3]])
	return out


## The two colours that woke this part.
func set_pigments(a: Color, b: Color) -> void:
	for s in _canvas_surfaces:
		var sm := get_surface_override_material(s) as ShaderMaterial
		if sm:
			sm.set_shader_parameter("pigment_a", Vector3(a.r, a.g, a.b))
			sm.set_shader_parameter("pigment_b", Vector3(b.r, b.g, b.b))


## Hand the players' washes to every paintable surface of this part.
func set_washes(pos: PackedVector4Array, col: PackedVector4Array, count: int) -> void:
	for s in _canvas_surfaces:
		var sm := get_surface_override_material(s) as ShaderMaterial
		if sm:
			sm.set_shader_parameter("wash_pos", pos)
			sm.set_shader_parameter("wash_col", col)
			sm.set_shader_parameter("wash_count", count)


func _process(_delta: float) -> void:
	if _dirty:
		paint_texture.update(paint_image)
		_dirty = false


## UV under a ray hit, or Vector2(-1, -1) if it can't be worked out.
func uv_from_hit(world_pos: Vector3, face_index: int) -> Vector2:
	if face_index < 0:
		return Vector2(-1, -1)
	for s in range(_mdts.size() - 1, -1, -1):
		if face_index >= _face_offsets[s]:
			var mdt := _mdts[s]
			var f := face_index - _face_offsets[s]
			if f >= mdt.get_face_count():
				return Vector2(-1, -1)
			var p := global_transform.affine_inverse() * world_pos
			var ia := mdt.get_face_vertex(f, 0)
			var ib := mdt.get_face_vertex(f, 1)
			var ic := mdt.get_face_vertex(f, 2)
			var w := _barycentric(p, mdt.get_vertex(ia), mdt.get_vertex(ib), mdt.get_vertex(ic))
			return mdt.get_vertex_uv(ia) * w.x + mdt.get_vertex_uv(ib) * w.y + mdt.get_vertex_uv(ic) * w.z
	return Vector2(-1, -1)


func _barycentric(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var v0 := b - a
	var v1 := c - a
	var v2 := p - a
	var d00 := v0.dot(v0)
	var d01 := v0.dot(v1)
	var d11 := v1.dot(v1)
	var d20 := v2.dot(v0)
	var d21 := v2.dot(v1)
	var den := d00 * d11 - d01 * d01
	if absf(den) < 1e-12:
		return Vector3(1, 0, 0)
	var v := (d11 * d20 - d01 * d21) / den
	var w := (d00 * d21 - d01 * d20) / den
	return Vector3(1.0 - v - w, v, w)


## Brush size in metres becomes pixels on this object's paint texture.
func radius_px(radius_m: float) -> int:
	return maxi(2, int(radius_m * px_per_metre))


## One dab of watercolour at a UV spot.
func paint_dab(uv: Vector2, colour: Color, radius_m: float) -> void:
	var r := radius_px(radius_m)
	var stamp := _get_stamp(colour, r)
	var size := paint_image.get_width()
	var at := Vector2i(int(uv.x * size) - r, int(uv.y * size) - r)
	paint_image.blend_rect(stamp, Rect2i(Vector2i.ZERO, stamp.get_size()), at)
	_dirty = true


## Dabs spaced along a stroke between two UV spots, so fast hands leave a line not dots.
func paint_stroke(from_uv: Vector2, to_uv: Vector2, colour: Color, radius_m: float) -> void:
	var r := radius_px(radius_m)
	var dist_px := from_uv.distance_to(to_uv) * paint_image.get_width()
	var steps := mini(maxi(1, int(dist_px / maxf(r * 0.35, 1.0))), 200)
	for i in range(1, steps + 1):
		paint_dab(from_uv.lerp(to_uv, float(i) / steps), colour, radius_m)


func clear_paint() -> void:
	paint_image.fill(Color(0, 0, 0, 0))
	_dirty = true


func _get_stamp(colour: Color, r: int) -> Image:
	var key := "%s_%d" % [colour.to_html(false), r]
	if _stamps.has(key):
		return _stamps[key]
	# soft round dab with more pigment at the rim, like a drying watercolour edge, plus paper grain
	var size := r * 2 + 1
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	for y in size:
		for x in size:
			var d := Vector2(x - r, y - r).length() / float(r)
			if d >= 1.0:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var body := 1.0 - smoothstep(0.5, 1.0, d)
			var rim := smoothstep(0.55, 0.88, d) * (1.0 - smoothstep(0.88, 1.0, d))
			var grain := 0.8 + rng.randf() * 0.4
			var a := clampf((body * 0.55 + rim * 0.9) * grain * stamp_strength, 0.0, 1.0)
			var c := colour.darkened(0.22 * rim)
			img.set_pixel(x, y, Color(c.r, c.g, c.b, a))
	_stamps[key] = img
	return img
