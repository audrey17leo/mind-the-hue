extends Node
## You should feel it when you cross into a new district: the sky, sun, shadows, haze and weather all turn over
## the space of a few steps, and a hand-lettered name fades up.

@export var mage: Node3D
@export var world: WorldEnvironment
@export var sun: DirectionalLight3D
const NAMES := ["Bloomsbury", "Westminster", "The City", "South Bank", "Trafalgar Square"]
const LINES := ["where it is always the first snow", "where it is always four o'clock", "where the river learned to fly", "where the market never closes", "where all the colours used to meet"]
const HEART := [Vector2(-80, -26), Vector2(97, -20), Vector2(82, 54), Vector2(-74, 87)]
#                        winter            summer            spring            autumn            hub
const SUN := [Color("ffdcb8"), Color("ffe6bc"), Color("ffdfcb"), Color("ffcf98"), Color("ffe2c0")]
const SUN_E := [0.96, 1.08, 1.0, 1.06, 1.02]
const SHADOW := [Color("8db6ea"), Color("94b6d8"), Color("aeb0e0"), Color("b39cc8"), Color("a3b4de")]
const SHADOW_E := [0.84, 0.70, 0.78, 0.78, 0.78]
const HAZE := [Color("d5e0f2"), Color("bfe6e2"), Color("f3d3e4"), Color("f6bd8e"), Color("dcdcea")]
const HAZE_D := [0.92, 0.84, 0.88, 0.92, 0.88]          ## how thick the far haze gets
const TILT := [Vector3(-34, -52, 0), Vector3(-44, -48, 0), Vector3(-40, -50, 0), Vector3(-32, -54, 0), Vector3(-40, -50, 0)]
var share := PackedFloat32Array([0, 0, 0, 0, 1])   ## winter, summer, spring, autumn, Hub
var region := 4
var card := ""
var card_line := ""
var card_age := 99.0
var _life: ColourLife
var _weather: Array[GPUParticles3D] = []
var _maps: Array[Image] = []
var _colour := 0.4

func _ready() -> void:
	_life = get_tree().get_first_node_in_group("colour_life")
	for i in 4:                             # soft versions of the district shapes, so the change takes about 20 metres
		var m := (load("res://environment/textures/region_%d.png" % i) as Texture2D).get_image()
		if m.is_compressed():
			m.decompress()
		m.resize(64, 45, Image.INTERPOLATE_LANCZOS)
		m.resize(32, 22, Image.INTERPOLATE_BILINEAR)
		_maps.append(m)
	_weather = [_fall("snow", 160, 0.10, 1.0, Color("ffffff")), _fall("seed", 24, 0.20, -0.15, Color("fffbe0")), _fall("petal", 70, 0.20, 0.8, Color("ffc3da")), _fall("leaf", 50, 0.26, 1.1, Color("f59a45"))]
	_step(1000.0)
	card_age = 0.0
	card = NAMES[4]
	card_line = LINES[4]

func _process(delta: float) -> void:
	card_age += delta
	_step(delta)

func _step(delta: float) -> void:
	if mage == null:
		return
	var p := mage.global_position
	var uv := Vector2(p.x + 175.5, p.z + 90.0) / Vector2(358.2, 250.2)
	var hub := 1.0 - smoothstep(19.0, 33.0, Vector2(p.x, p.z).length())
	var want := PackedFloat32Array([0, 0, 0, 0, hub])
	var total := 0.0001
	for i in 4:
		want[i] = _soft(_maps[i], uv)
		total += want[i]
	var best := 4
	for i in 4:
		want[i] *= (1.0 - hub) / total
	var k := 1.0 - exp(-delta * 1.6)
	for i in 5:
		share[i] = lerpf(share[i], want[i], k)
		if share[i] > share[best]:
			best = i
	if best != region and share[best] > 0.55:
		region = best
		card = NAMES[best]
		card_line = LINES[best]
		card_age = 0.0
	var living := _life.at(p) if _life else 1.0
	_colour = lerpf(_colour, 0.72 + 0.28 * maxf(living, _life.whole if _life else 1.0), 1.0 - exp(-delta * 0.9))
	var sc := Color(0, 0, 0)
	var sh := Color(0, 0, 0)
	var hz := Color(0, 0, 0)
	var se := 0.0
	var she := 0.0
	var hd := 0.0
	var tilt := Vector3.ZERO
	for i in 5:
		var w := share[i]
		sc += SUN[i] * w
		sh += SHADOW[i] * w
		hz += HAZE[i] * w
		se += SUN_E[i] * w
		she += SHADOW_E[i] * w
		hd += HAZE_D[i] * w
		tilt += TILT[i] * w
	sun.light_color = _pale(sc)
	sun.light_energy = se
	sun.rotation_degrees = tilt
	var env := world.environment
	env.ambient_light_color = _pale(sh)
	env.ambient_light_energy = she
	env.fog_light_color = _pale(hz)
	env.fog_density = hd
	var sky := env.sky.sky_material as ShaderMaterial
	sky.set_shader_parameter("here", Vector4(share[0], share[1], share[2], share[3]))
	var wx := Vector4()
	var wz := Vector4()
	for i in 4:
		var d: Vector2 = (HEART[i] - Vector2(p.x, p.z)).normalized()
		wx[i] = d.x
		wz[i] = d.y
	sky.set_shader_parameter("way_x", wx)
	sky.set_shader_parameter("way_z", wz)
	sky.set_shader_parameter("colour", _colour)
	for i in 4:
		_weather[i].global_position = p + Vector3(0, 5, 0)
		_weather[i].amount_ratio = clampf(share[i] * 1.3 - 0.1, 0.0, 1.0)
		_weather[i].emitting = share[i] > 0.12

func _pale(c: Color) -> Color:
	var g := c.get_luminance()
	return Color(g, g, g * 1.02).lerp(Color(c.r, c.g, c.b), 0.35 + 0.65 * _colour)

func _soft(m: Image, uv: Vector2) -> float:
	var q := (uv * Vector2(m.get_size()) - Vector2(0.5, 0.5)).clamp(Vector2.ZERO, Vector2(m.get_size()) - Vector2(1.01, 1.01))
	var a := Vector2i(q)
	var f := q - Vector2(a)
	return lerpf(lerpf(m.get_pixel(a.x, a.y).a, m.get_pixel(a.x + 1, a.y).a, f.x), lerpf(m.get_pixel(a.x, a.y + 1).a, m.get_pixel(a.x + 1, a.y + 1).a, f.x), f.y)

func _fall(what: String, amount: int, size: float, speed: float, tint: Color) -> GPUParticles3D:
	var g := GPUParticles3D.new()
	g.amount = amount
	g.lifetime = 11.0
	g.preprocess = 6.0
	g.visibility_aabb = AABB(Vector3(-24, -10, -24), Vector3(48, 20, 48))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(20, 4, 20)
	pm.direction = Vector3(0.5, -1, 0.2) if speed > 0 else Vector3(0.6, 0.4, 0.2)
	pm.spread = 20.0
	pm.initial_velocity_min = absf(speed) * 0.6
	pm.initial_velocity_max = absf(speed) * 1.2 + 0.1
	pm.gravity = Vector3.ZERO
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.angular_velocity_min = -70.0
	pm.angular_velocity_max = 70.0
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.5
	pm.scale_min = 0.5
	pm.scale_max = 1.3
	pm.hue_variation_min = -0.04
	pm.hue_variation_max = 0.04
	g.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = load("res://environment/textures/fall_%s.png" % what)
	m.albedo_color = tint
	quad.material = m
	g.draw_pass_1 = quad
	add_child(g)
	return g
