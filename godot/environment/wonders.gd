extends Node3D
## The magical layer: giant arches, spires and waterfalls, ancient trees, curling vines, the meadow,
## fireflies and butterflies round the player, and the watercolour coat over the whole picture (P turns it off and on).

@export var follow: Node3D
const DIR := "res://environment/"
const TINY := 24.0
var _motes: Array[Node3D] = []
var _coat: CanvasLayer

func _ready() -> void:
	for it: Dictionary in _read("wonders.json"):
		var n := (load("%sassets/%s.glb" % [DIR, it["a"]]) as PackedScene).instantiate() as Node3D
		var p: Array = it["p"]
		n.position = Vector3(p[0], p[1], p[2])
		n.rotation.y = it["r"]
		n.scale = Vector3.ONE * float(it["s"])
		add_child(n)
		for m in n.find_children("*", "MeshInstance3D", true, false):
			PaintLibrary.dress((m as MeshInstance3D).mesh)
			if it["solid"]:
				(m as MeshInstance3D).create_trimesh_collision()
	for w: Dictionary in _read("wells.json"):
		_dig_well(w)
	_grow_meadow()
	_make_motes()
	_coat = CanvasLayer.new()
	_coat.layer = 0
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = preload("res://environment/watercolour_screen.gdshader")
	m.set_shader_parameter("brush", load(DIR + "brush.png"))
	r.material = m
	_coat.add_child(r)
	add_child(_coat)

## A stone bowl the two of you fill together. Small enough to learn on, and it wakes a whole district.
func _dig_well(w: Dictionary) -> void:
	var name_ := "the %s well" % str(w["name"]).trim_prefix("the ")
	for part in ["Bowl", "Water"]:
		var n := (load("%sassets/well_%s.glb" % [DIR, part.to_lower()]) as PackedScene).instantiate() as Node3D
		n.position = Vector3(w["p"][0], w["p"][1], w["p"][2])
		add_child(n)
		for m in n.find_children("*", "MeshInstance3D", true, false):
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color("f3ecdf")
			(m as MeshInstance3D).set_surface_override_material(0, mat)
			m.set_script(preload("res://hand_tracking/watercolour_paintable.gd"))
			m.set("colourless", 0.6)
			m.call("setup")
			m.set_meta("landmark", name_)
			m.set_meta("part", part)

func _read(file: String) -> Array:
	var d = JSON.parse_string(FileAccess.get_file_as_string(DIR + file))
	return d if d is Array else []

func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_pressed() and not e.is_echo() and (e as InputEventKey).physical_keycode == KEY_P:
		_coat.visible = not _coat.visible

func _process(_d: float) -> void:
	if follow:
		for m in _motes:
			m.global_position = follow.global_position

func _grow_meadow() -> void:
	var d := _read("meadow.json")
	var looks: Array[Mesh] = []
	for n in ["meadow_grass", "meadow_grass_b", "meadow_bloom", "meadow_bloom_b"]:
		var s := (load("%sassets/%s.glb" % [DIR, n]) as PackedScene).instantiate()
		var mesh := (s.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		s.free()
		PaintLibrary.dress(mesh)
		looks.append(mesh)
	var beds := {}
	for i in range(0, d.size(), 7):
		var key := Vector3i(floori(d[i] / TINY), floori(d[i + 2] / TINY), int(d[i + 6]))
		if not beds.has(key):
			beds[key] = []
		beds[key].append(i)
	for key: Vector3i in beds:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = looks[key.z]
		mm.instance_count = beds[key].size()
		var mid := Vector3((key.x + 0.5) * TINY, 0, (key.y + 0.5) * TINY)
		var k := 0
		for i: int in beds[key]:
			mm.set_instance_transform(k, Transform3D(Basis(Vector3.UP, d[i + 3]).scaled(Vector3.ONE * d[i + 4]), Vector3(d[i], d[i + 1], d[i + 2]) - mid))
			mm.set_instance_custom_data(k, Color(d[i + 5], 0, 0))
			k += 1
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.position = mid
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 75.0
		add_child(mi)

func _make_motes() -> void:
	# fireflies: soft glowing dots drifting up out of the grass
	var dot := GradientTexture2D.new()
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(1.0, 0.5)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.16, 0.3, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 0.85), Color(1, 1, 0.6), Color(0.9, 1, 0.35, 0.35), Color(0.8, 1, 0.3, 0)])
	dot.gradient = g
	_motes.append(_flock(dot, 90, Vector2(0.34, 0.34), BaseMaterial3D.BLEND_MODE_ADD, Color(1, 0.98, 0.7)))
	for c in [Color("5fe0f5"), Color("f27acb"), Color("fff3a8")]:
		_motes.append(_flock(load(DIR + "textures/butterfly.png"), 12, Vector2(0.3, 0.3), BaseMaterial3D.BLEND_MODE_MIX, c))

func _flock(tex: Texture2D, amount: int, size: Vector2, blend: int, tint: Color) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.visibility_aabb = AABB(Vector3(-20, -3, -20), Vector3(40, 10, 40))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(16, 1.6, 16)
	pm.emission_shape_offset = Vector3(0, 1.2, 0)
	pm.gravity = Vector3(0, 0.02, 0)
	pm.initial_velocity_min = 0.1
	pm.initial_velocity_max = 0.5
	pm.spread = 180.0
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.6
	pm.scale_min = 0.5
	pm.scale_max = 1.3
	var fade := Curve.new()
	for q in [Vector2(0, 0), Vector2(0.15, 1), Vector2(0.8, 1), Vector2(1, 0)]:
		fade.add_point(q)
	var ft := CurveTexture.new()
	ft.curve = fade
	pm.scale_curve = ft
	p.process_material = pm
	var quad := QuadMesh.new()
	quad.size = size
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = blend as BaseMaterial3D.BlendMode
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.albedo_texture = tex
	m.albedo_color = tint
	quad.material = m
	p.draw_pass_1 = quad
	add_child(p)
	return p
