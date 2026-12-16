extends Node
## Paint by part, for two players.
## The painter points at a part of a landmark (a column, the pediment, a hedge) and pinches:
## a wash of their colour blooms out over that part like wet watercolour, stopping at its edges.
## Washes are transparent glazes, so colours from the two players mix where they overlap.
## A part only wakes up, going from a pale wash to full colour, once BOTH players have painted it,
## so the two of you have to swap roles to finish a landmark.

const PAINT_LAYER := 1 << 19
const MAX_WASHES := 8                    ## must match watercolour_paint.gdshader

@export var camera: Camera3D
@export var mage: Node3D
@export var reach := 14.0                ## the painter can only paint within this many metres of the mage
@export var spread_time := 1.4           ## seconds for a wash to cover a whole part
@export var sleeping_strength := 0.5     ## how strong a wash is until the part wakes
@export var awake_strength := 0.92
@export var palettes := {
	1: [["sunflower", Color("f4cf5a")], ["poppy", Color("ec6f63")], ["sage", Color("b5cf8a")]],
	2: [["sky", Color("7fa8ec")], ["violet", Color("b08fe0")], ["teal", Color("68c3b6")]],
}

var colour_index := {1: 0, 2: 0}
var hover_part: Node = null              ## the part under the brush right now, if it can be painted
var hover_reason := ""                   ## why the part under the brush can't be painted, if it can't
var chips: Array = []                    ## on-screen palette and swap buttons: {rect, kind, value}

var _parts := {}                         ## paintable -> {"washes": [...], "players": {}}
var _was_down := false

var current_colour: Color:
	get:
		var p: int = HandTracking.painter_player
		return palettes[p][colour_index[p]][1]
var current_colour_name: String:
	get:
		var p: int = HandTracking.painter_player
		return palettes[p][colour_index[p]][0]


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	var n: int = key.keycode - KEY_1
	var p: int = HandTracking.painter_player
	if n >= 0 and n < palettes[p].size():
		colour_index[p] = n
	elif key.keycode == KEY_TAB:
		swap_roles()
	elif key.keycode == KEY_R:
		reset()


func swap_roles() -> void:
	HandTracking.painter_player = 3 - HandTracking.painter_player


func reset() -> void:
	for part in _parts:
		if is_instance_valid(part):
			part.set_washes(PackedVector4Array(), PackedVector4Array(), 0)
	_parts.clear()


## How many canvas parts of a landmark are awake, out of how many.
func progress(landmark: String) -> Vector2i:
	var total := 0
	var awake := 0
	for node in get_tree().get_nodes_in_group("paintable"):
		if node.is_canvas() and str(node.get_meta("landmark", "")) == landmark:
			total += 1
			if _parts.has(node) and _parts[node]["players"].size() >= 2:
				awake += 1
	return Vector2i(awake, total)


func _physics_process(_delta: float) -> void:
	var down: bool = HandTracking.brush_down
	var pressed := down and not _was_down
	_was_down = down

	_layout_chips()
	if pressed:
		for c in chips:
			if c["rect"].has_point(HandTracking.brush_pos):
				if c["kind"] == "colour":
					colour_index[HandTracking.painter_player] = c["value"]
				else:
					swap_roles()
				return

	var hit := _pick()
	hover_part = null
	hover_reason = ""
	if hit.is_empty():
		return
	var part = hit["part"]
	if not part.is_canvas():
		return
	if mage and mage.global_position.distance_to(hit["position"]) > reach:
		hover_reason = "far"
		return
	hover_part = part
	if pressed:
		_add_wash(part, hit["position"])


func _process(delta: float) -> void:
	for part in _parts.keys():
		if not is_instance_valid(part):
			_parts.erase(part)
			continue
		var data: Dictionary = _parts[part]
		var changed := false
		for w in data["washes"]:
			if w["r"] < w["target"]:
				w["r"] = minf(w["target"], w["r"] + w["target"] / spread_time * delta)
				changed = true
		if changed or data.get("dirty", false):
			data["dirty"] = false
			_push(part, data)


func _add_wash(part, at: Vector3) -> void:
	if not _parts.has(part):
		_parts[part] = {"washes": [], "players": {}, "dirty": true}
	var data: Dictionary = _parts[part]
	var washes: Array = data["washes"]
	if washes.size() >= MAX_WASHES:
		washes.pop_front()                   # the oldest layer makes way
	var player: int = HandTracking.painter_player
	washes.append({"pos": at, "r": 0.0, "target": part.fill_radius(), "col": current_colour})
	data["players"][player] = true
	data["dirty"] = true


func _push(part, data: Dictionary) -> void:
	var strength := awake_strength if data["players"].size() >= 2 else sleeping_strength
	var pos := PackedVector4Array()
	var col := PackedVector4Array()
	pos.resize(MAX_WASHES)
	col.resize(MAX_WASHES)
	var washes: Array = data["washes"]
	for i in washes.size():
		var w: Dictionary = washes[i]
		var c: Color = w["col"]
		pos[i] = Vector4(w["pos"].x, w["pos"].y, w["pos"].z, w["r"])
		col[i] = Vector4(c.r, c.g, c.b, strength)
	part.set_washes(pos, col, washes.size())


func _pick() -> Dictionary:
	if camera == null or not HandTracking.brush_visible:
		return {}
	var screen: Vector2 = HandTracking.brush_pos
	var from := camera.project_ray_origin(screen)
	var q := PhysicsRayQueryParameters3D.create(from, from + camera.project_ray_normal(screen) * 500.0, PAINT_LAYER)
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return {}
	var part = hit["collider"].get_meta("paintable", null)
	if part == null:
		return {}
	return {"position": hit["position"], "part": part}


## The painter's colours and a swap button, bottom left. Pinch one to pick it.
func _layout_chips() -> void:
	chips.clear()
	var view := get_viewport().get_visible_rect().size
	var p: int = HandTracking.painter_player
	var x := 24.0
	var y := view.y - 96.0
	for i in palettes[p].size():
		chips.append({"rect": Rect2(x, y, 56, 56), "kind": "colour", "value": i})
		x += 66.0
	chips.append({"rect": Rect2(x + 10.0, y + 8.0, 96, 40), "kind": "swap", "value": 0})
