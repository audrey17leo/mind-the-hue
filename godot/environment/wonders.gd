extends Node3D
## The bigger pieces: ancient trees, the boathouse and its pond, the stone bowls, London across the water,
## and a few fireflies round the player.

@export var follow: Node3D
const DIR := "res://environment/"
var _motes: Array[Node3D] = []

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
			if it["a"] == "skyline":
				(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if it["solid"]:
				(m as MeshInstance3D).create_trimesh_collision()
		if it["a"] == "boathouse":
			n.add_child(_smoke(Vector3(-0.22, 3.78, -1.2)))
			n.add_child(_island())
	for w: Dictionary in _read("wells.json"):
		_dig_well(w)
	_make_motes()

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

## Wet blots of paint curling out of the boathouse stovepipe: somebody has the kettle on.
func _smoke(at: Vector3) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.position = at
	p.amount = 11
	p.lifetime = 6.5
	p.preprocess = 6.5
	p.visibility_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 8, 6))
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.25, 1, 0)
	pm.spread = 9.0
	pm.initial_velocity_min = 0.42
	pm.initial_velocity_max = 0.56
	pm.gravity = Vector3(0.05, 0.01, 0)
	pm.scale_min = 0.85
	pm.scale_max = 1.25
	pm.anim_offset_min = 0.0                         # a different blot each time
	pm.anim_offset_max = 1.0
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.30))
	grow.add_point(Vector2(0.4, 0.68))
	grow.add_point(Vector2(1, 1))
	var grow_tex := CurveTexture.new()
	grow_tex.curve = grow
	pm.scale_curve = grow_tex
	p.process_material = pm
	var blot := QuadMesh.new()
	blot.size = Vector2(1.5, 1.5)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://environment/smoke.gdshader")
	mat.set_shader_parameter("grain", load("res://environment/paint/paper_grain.png"))
	blot.material = mat
	p.draw_pass_1 = blot
	p.draw_order = GPUParticles3D.DRAW_ORDER_LIFETIME
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p

## Keeps the mage from floating through the boathouse rock.
func _island() -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var tube := CylinderShape3D.new()
	tube.radius = 3.3
	tube.height = 6.0
	shape.shape = tube
	shape.position.y = 1.0
	body.add_child(shape)
	return body

func _read(file: String) -> Array:
	var d = JSON.parse_string(FileAccess.get_file_as_string(DIR + file))
	return d if d is Array else []

func _process(_d: float) -> void:
	if follow:
		RenderingServer.global_shader_parameter_set("mage_at", follow.global_position + Vector3(0, 0.9, 0))
		for m in _motes:
			m.global_position = follow.global_position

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
	_motes.append(_flock(dot, 22, Vector2(0.34, 0.34), BaseMaterial3D.BLEND_MODE_ADD, Color(1, 0.98, 0.7)))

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
