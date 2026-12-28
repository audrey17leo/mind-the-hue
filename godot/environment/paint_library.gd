class_name PaintLibrary
extends RefCounted
## One painted-paper material per swatch in res://environment/paint. The meshes name the swatch they want.

const SHADER := preload("res://environment/paper.gdshader")
const OWN := {"plain": 0.0, "wash": 0.0, "starwarm": 0.25, "starcool": 0.35, "moss": 0.35, "pebble": 0.35, "scales": 0.2, "cap": 0.1, "ink": 0.0, "lamp": 0.0, "glow": 0.0, "foam": 0.0, "gold": 0.3, "petal": 0.25, "stone": 0.3, "iron": 0.25, "wood": 0.45, "red": 0.35, "frost": 0.5, "rock": 0.5, "cliff": 0.5, "vine": 0.35, "ancient": 0.35, "teal": 0.5, "violet": 0.5, "lime": 0.45, "ground_winter": 0.15}
const SPECIAL := {"meadow": "res://environment/meadow.gdshader", "bloom": "res://environment/meadow.gdshader", "waterfall": "res://environment/falling_water.gdshader"}
static var _made := {}

static func get_paint(swatch: String) -> ShaderMaterial:
	if _made.has(swatch):
		return _made[swatch]
	var m := ShaderMaterial.new()
	if SPECIAL.has(swatch):
		m.shader = load(SPECIAL[swatch])
		m.set_shader_parameter("brush", load("res://environment/brush.png"))
		if swatch == "waterfall":
			m.set_shader_parameter("paint", load("res://environment/paint/waterfall.png"))
		m.set_shader_parameter("bloom", swatch == "bloom")
		_made[swatch] = m
		return m
	m.shader = SHADER
	m.set_shader_parameter("keep_colour", swatch == "ink")
	m.set_shader_parameter("glow", 1.6 if swatch == "glow" else 1.1 if swatch == "lamp" else 0.2 if swatch.begins_with("star") else 0.0)
	if swatch in ["rock", "cliff", "vine", "ancient", "starwarm", "starcool"]:
		m.set_shader_parameter("metres", Vector2(1, 1))
	var path := "res://environment/paint/%s.png" % ("ground_winter" if swatch in ["plain", "glow", "foam", "ink", "lamp"] else "ember" if swatch == "starwarm" else "aurora" if swatch == "starcool" else swatch)
	if ResourceLoader.exists(path):
		m.set_shader_parameter("paint", load(path))
	m.set_shader_parameter("own", OWN.get(swatch, 0.6))
	if swatch.begins_with("bark") or swatch == "wood":
		m.set_shader_parameter("metres", Vector2(1.1, 0.35))
	if swatch == "pine":
		m.set_shader_parameter("patch_size", Vector2(0.28, 1.5))
	_made[swatch] = m
	return m

## Swap every surface of an imported mesh to its painted-paper material.
static func dress(mesh: Mesh) -> void:
	for i in mesh.get_surface_count():
		var m := mesh.surface_get_material(i)
		if m and not (m is ShaderMaterial):
			mesh.surface_set_material(i, get_paint(m.resource_name))
