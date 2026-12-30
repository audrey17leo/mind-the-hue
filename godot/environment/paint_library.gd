class_name PaintLibrary
extends RefCounted
## One painted-paper material per swatch in res://environment/paint. The meshes name the swatch they want.

const SHADER := preload("res://environment/paper.gdshader")
const OWN := {"plain": 0.0, "bark_birch": 0.0, "wash": 0.0, "starwarm": 0.25, "starcool": 0.35, "moss": 0.35, "pebble": 0.35, "scales": 0.2, "cap": 0.1, "ink": 0.0, "lamp": 0.0, "glow": 0.0, "foam": 0.0, "gold": 0.3, "petal": 0.25, "stone": 0.3, "iron": 0.25, "wood": 0.45, "red": 0.35, "frost": 0.5, "rock": 0.5, "cliff": 0.5, "vine": 0.35, "ancient": 0.35, "teal": 0.5, "violet": 0.5, "lime": 0.45, "ground_winter": 0.15, "shingle": 0.12, "oak": 0.4, "darkbark": 0.25, "mossy": 0.45, "clover": 0.45, "warmstone": 0.2, "coolstone": 0.15, "plaster": 0.2, "clay": 0.4, "amber": 0.6, "candle": 0.0, "pebbleskin": 0.0, "mosshair": 0.12}
const METRES := {"clover": 1.0, "pebbleskin": 1.2, "mosshair": 1.6, "shingle": 0.75, "oak": 0.8, "darkbark": 0.8, "mossy": 1.0, "warmstone": 0.45, "coolstone": 0.6, "plaster": 0.35, "clay": 0.8}       # cottage swatches, repeats per metre
const SPECIAL := {"waterfall": "res://environment/falling_water.gdshader"}
static var _made := {}

static func get_paint(swatch: String) -> ShaderMaterial:
	if _made.has(swatch):
		return _made[swatch]
	var m := ShaderMaterial.new()
	if swatch.begins_with("wc_"):                # cut and painted card
		m.shader = load("res://environment/card.gdshader")
		m.set_shader_parameter("paint", load("res://environment/paint/%s.png" % swatch))
		m.set_shader_parameter("grain", load("res://environment/paint/paper_grain.png"))
		m.set_shader_parameter("metres", {"wc_stone": 0.28, "wc_moss": 0.45, "wc_wood": 0.55, "wc_pad": 0.40, "wc_rubble": 0.30, "wc_bark": 0.55}.get(swatch, 0.45))
		m.set_shader_parameter("contrast", {"wc_plain": 0.6, "wc_wood": 0.80, "wc_stone": 0.9, "wc_rubble": 0.95, "wc_bark": 0.75}.get(swatch, 0.8))
		m.set_shader_parameter("wander", {"wc_stone": 0.22, "wc_plain": 0.30, "wc_rubble": 0.12, "wc_bark": 0.10, "wc_wood": 0.14, "wc_moss": 0.15, "wc_pad": 0.15}.get(swatch, 0.22))
		_made[swatch] = m
		return m
	if swatch in ["soft", "softlight", "eye"]:                # the Pebbles and their house
		m.shader = load("res://environment/soft_paper.gdshader")
		m.set_shader_parameter("grain", load("res://environment/paint/paper_grain.png"))
		m.set_shader_parameter("glow", 0.55 if swatch == "softlight" else 0.0)
		m.set_shader_parameter("keep_colour", swatch == "eye")
		_made[swatch] = m
		return m
	if SPECIAL.has(swatch):
		m.shader = load(SPECIAL[swatch])
		m.set_shader_parameter("brush", load("res://environment/brush.png"))
		if swatch == "waterfall":
			m.set_shader_parameter("paint", load("res://environment/paint/waterfall.png"))
		_made[swatch] = m
		return m
	m.shader = SHADER
	m.set_shader_parameter("keep_colour", swatch == "ink")
	m.set_shader_parameter("glow", 1.6 if swatch == "glow" else 1.1 if swatch == "lamp" else 0.9 if swatch == "amber" else 0.45 if swatch == "candle" else 0.2 if swatch.begins_with("star") else 0.0)
	if swatch in ["rock", "cliff", "vine", "ancient", "starwarm", "starcool"]:
		m.set_shader_parameter("metres", Vector2(1, 1))
	var path := "res://environment/paint/%s.png" % ("wash" if swatch in ["bark_birch", "pebbleskin"] else "clover" if swatch == "mosshair" else "frost" if swatch in ["plain", "glow", "foam", "ink", "lamp", "candle"] else "ember" if swatch == "starwarm" else "aurora" if swatch == "starcool" else swatch)
	if ResourceLoader.exists(path):
		m.set_shader_parameter("paint", load(path))
	m.set_shader_parameter("own", OWN.get(swatch, 0.6))
	if swatch.begins_with("bark") or swatch == "wood":
		m.set_shader_parameter("metres", Vector2(1.1, 0.35))
	if swatch in ["stone", "bark_birch", "wash", "warmstone"]:
		m.set_shader_parameter("contrast", 1.05 if swatch in ["stone", "warmstone"] else 1.5)
	if swatch in ["mosshair", "coolstone", "pebbleskin"]:
		m.set_shader_parameter("contrast", 0.75)
	if swatch == "moss":
		m.set_shader_parameter("metres", Vector2(1.3, 1.3))
	if METRES.has(swatch):
		m.set_shader_parameter("metres", Vector2.ONE * float(METRES[swatch]))
	if swatch == "amber":                    # one whole glowing pane, not a random patch
		m.set_shader_parameter("metres", Vector2(1, 1))
		m.set_shader_parameter("whole", true)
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
