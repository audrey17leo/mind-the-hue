extends Node
## Two players, one wash. How you paint something as big as the Portico.
##
## A landmark is a handful of big sections (the dome, the columns, a wing), never fiddly little parts.
## You stand back and point; anywhere on a section counts. One player lays a wash and the whole section goes wet.
## While it's still wet, the other player drops their colour in: the two pigments run together, the section
## wakes in the colour you mixed, and a flood of colour pours out of it across the district.
## Too slow? It dries pale. Nothing is lost, just wet it again.

signal section_woke(landmark: String, awake: int, total: int, at: Vector3)

const PAINT_LAYER := 1 << 19
const MAX_WASHES := 8
## which parts of a model belong together, by the start of their name
const SECTIONS := [["Column", "columns"], ["Entablature", "pediment"], ["Pediment", "pediment"], ["PorticoWall", "front wall"], ["MainBlock", "front wall"],
	["Dome", "dome"], ["Lantern", "dome"], ["WingLeft", "left wing"], ["WingRight", "right wing"], ["Hedge", "garden"], ["Tree", "garden"], ["Planter", "garden"], ["Bowl", "bowl"], ["Water", "bowl"]]

@export var camera: Camera3D
@export var mage: Node3D
@export var reach := 60.0                ## stand right back and see the whole thing
@export var wet_for := 9.0               ## seconds the second player has to join in
@export var spread_time := 1.8
@export var palettes := {
	1: [["sunflower", Color("f7c948")], ["poppy", Color("f0665c")], ["sage", Color("9ccc7a")]],
	2: [["sky", Color("6fa4f2")], ["violet", Color("b083ea")], ["teal", Color("4cc3b4")]],
}

var colour_index := {1: 0, 2: 0}
var hover := {1: "", 2: ""}              ## the section under each brush
var chips: Array = []
var last_mix := Color.WHITE
var _sections := {}                      ## "landmark/section" -> state
var _was := {1: false, 2: false}
var _over := {1: "", 2: ""}            ## landmark/section under each brush
var _glow := {}

func _ready() -> void:
	add_to_group("duet_painter")

func colour_of(p: int) -> Color:
	return palettes[p][colour_index[p]][1]

func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	var n: int = key.keycode - KEY_1
	var p: int = HandTracking.painter_player
	if n >= 0 and n < palettes[p].size():
		colour_index[p] = n
	elif key.keycode == KEY_TAB:
		HandTracking.painter_player = 3 - p
	elif key.keycode == KEY_R:
		reset()

func reset() -> void:
	for s in _sections.values():
		for part in s["parts"]:
			if is_instance_valid(part):
				part.set_washes(PackedVector4Array(), PackedVector4Array(), 0)
	_sections.clear()

func section_name(part: Node) -> String:
	var n := str(part.get_meta("part", part.name))
	for s in SECTIONS:
		if n.begins_with(s[0]):
			return s[1]
	return n.to_lower()

func progress(landmark: String) -> Vector2i:
	var seen := {}
	for node in get_tree().get_nodes_in_group("paintable"):
		if node.is_canvas() and str(node.get_meta("landmark", "")) == landmark:
			seen[landmark + "/" + section_name(node)] = true
	var awake := 0
	for k in seen:
		if _sections.has(k) and _sections[k]["awake"]:
			awake += 1
	return Vector2i(awake, seen.size())

## The section that is wet and waiting: {name, player, left} or empty.
func waiting() -> Dictionary:
	for k in _sections:
		var s: Dictionary = _sections[k]
		if not s["awake"] and s["wet"] > 0.0:
			return {"name": s["name"], "player": s["by"], "left": s["wet"] / wet_for}
	return {}

func _physics_process(_delta: float) -> void:
	_layout_chips()
	for p in HandTracking.hands:
		var h: Dictionary = HandTracking.hands[p]
		var pressed: bool = h["down"] and not _was[p]
		_was[p] = h["down"]
		hover[p] = ""
		_over[p] = ""
		if not h["visible"]:
			continue
		if pressed:
			var used := false
			for c in chips:
				if (c["rect"] as Rect2).grow(10.0).has_point(h["pos"]):
					if c["kind"] == "swap":
						HandTracking.painter_player = 3 - HandTracking.painter_player
					elif c["player"] == p:
						colour_index[p] = c["value"]
					used = true
					break
			if used:
				h["busy"] = true
				continue
		var hit := _aim(p, h["pos"])
		if hit.is_empty():
			continue
		hover[p] = section_name(hit["part"])
		_over[p] = str(hit["part"].get_meta("landmark", "")) + "/" + hover[p]
		if pressed:
			h["busy"] = true
			wash(p, hit["part"], hit["position"])

## Player p lays a wash on whatever section this part belongs to.
func wash(p: int, part: Node, at: Vector3) -> void:
	var landmark := str(part.get_meta("landmark", ""))
	var section := section_name(part)
	var key := landmark + "/" + section
	if not _sections.has(key):
		var parts := []
		for n in get_tree().get_nodes_in_group("paintable"):
			if n.is_canvas() and str(n.get_meta("landmark", "")) == landmark and section_name(n) == section:
				parts.append(n)
		_sections[key] = {"name": section, "landmark": landmark, "parts": parts, "washes": [], "wet": 0.0, "by": 0, "awake": false, "strength": 0.0}
	var s: Dictionary = _sections[key]
	var far := 1.0                             # reach the farthest corner of the section, wherever they pointed
	for n in s["parts"]:
		var box: AABB = n.global_transform * n.get_aabb()
		for i in 8:
			far = maxf(far, at.distance_to(box.get_endpoint(i)))
	if s["wet"] <= 0.0 and not s["awake"]:
		s["washes"].clear()
	if s["washes"].size() >= 4:
		s["washes"].pop_front()
	s["washes"].append({"pos": at, "r": 0.0, "to": far * 1.05, "col": colour_of(p)})
	if s["wet"] > 0.0 and s["by"] != p and not s["awake"]:
		s["awake"] = true
		s["wet"] = 0.0
		var a: Color = s["washes"][0]["col"]
		last_mix = a * colour_of(p)
		var done := progress(landmark)
		section_woke.emit(landmark, done.x, done.y, at)
	elif not s["awake"]:
		s["wet"] = wet_for
		s["by"] = p
	var first: Color = s["washes"][0]["col"]
	var last: Color = s["washes"][-1]["col"]
	for n in s["parts"]:
		n.set_pigments(first, last)

## Anything you can still paint breathes softly. Whatever a brush is over lights up, all of that section at once.
func _light_up(delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	for n in get_tree().get_nodes_in_group("paintable"):
		if not n.is_canvas():
			continue
		var key := str(n.get_meta("landmark", "")) + "/" + section_name(n)
		var s: Dictionary = _sections.get(key, {})
		var want := 0.0
		if not s.get("awake", false):
			want = 0.03 + 0.03 * sin(t * 2.0)
			if s.get("wet", 0.0) > 0.0:
				want = 0.10 + 0.08 * sin(t * 6.0)            # wet: hurry up
			if key == _over[1] or key == _over[2]:
				want += 0.16
		var g: float = lerpf(_glow.get(n, 0.0), want, 1.0 - exp(-delta * 10.0))
		_glow[n] = g
		n.set_instance_shader_parameter("pulse", g)

func _process(delta: float) -> void:
	_light_up(delta)
	for s in _sections.values():
		var want := 0.95 if s["awake"] else 0.62 if s["wet"] > 0.0 else 0.20
		s["strength"] = move_toward(s["strength"], want, delta * (1.2 if want > s["strength"] else 0.25))
		if s["wet"] > 0.0:
			s["wet"] = maxf(0.0, s["wet"] - delta)
		for w in s["washes"]:
			w["r"] = minf(w["to"], w["r"] + w["to"] / spread_time * delta)
		var pos := PackedVector4Array()
		var col := PackedVector4Array()
		pos.resize(MAX_WASHES)
		col.resize(MAX_WASHES)
		for i in s["washes"].size():
			var w: Dictionary = s["washes"][i]
			pos[i] = Vector4(w["pos"].x, w["pos"].y, w["pos"].z, w["r"])
			var c: Color = w["col"]
			if s["awake"]:                       # the two pigments become one clean, bright colour
				c = _mixed(s["washes"])
				var k: float = 1.0 / float(s["washes"].size())
				c = Color(pow(c.r, k), pow(c.g, k), pow(c.b, k))
			col[i] = Vector4(c.r, c.g, c.b, s["strength"])
		for n in s["parts"]:
			if is_instance_valid(n):
				n.set_washes(pos, col, s["washes"].size())

## Mix like paint, not like light: yellow and blue make green. Then brighten it so it never dries muddy.
func _mixed(washes: Array) -> Color:
	var c := Color(1, 1, 1)
	for w in washes:
		c *= w["col"] as Color
	var n: float = 1.0 / float(washes.size())
	c = Color(pow(c.r, n), pow(c.g, n), pow(c.b, n))
	return Color.from_hsv(c.h, clampf(c.s * 1.6, 0.42, 0.60), clampf(c.v * 1.2, 0.0, 0.93))

## Hands wobble and hedges are thin, so the brush leans towards what you most likely mean:
## first whatever your partner has just wetted, then anything close by that still needs paint.
func _aim(p: int, screen: Vector2) -> Dictionary:
	var direct := _pick(screen)
	var best := _wants(p, direct)
	if best == 2 or (best == 1 and not _partner_waiting(p)):
		return direct
	var found := direct
	var unit: float = get_viewport().get_visible_rect().size.y / 100.0
	for ring in [2.2, 4.4, 6.6]:
		for i in 10:
			var h := _pick(screen + Vector2.from_angle(TAU * (i + ring) / 10.0) * ring * unit)
			var score := _wants(p, h)
			if score > best:
				best = score
				found = h
		if best == 2 or (best == 1 and not _partner_waiting(p)):
			break
	return found

func _state(hit: Dictionary) -> Dictionary:
	return _sections.get(str(hit["part"].get_meta("landmark", "")) + "/" + section_name(hit["part"]), {})

func _wants(p: int, hit: Dictionary) -> int:
	if hit.is_empty():
		return -1
	var s := _state(hit)
	if s.get("awake", false):
		return 0
	return 2 if s.get("wet", 0.0) > 0.0 and s.get("by", 0) != p else 1

func _partner_waiting(p: int) -> bool:
	for s in _sections.values():
		if not s["awake"] and s["wet"] > 0.0 and s["by"] != p:
			return true
	return false

func _pick(screen: Vector2) -> Dictionary:
	if camera == null:
		return {}
	var from := camera.project_ray_origin(screen)
	var q := PhysicsRayQueryParameters3D.create(from, from + camera.project_ray_normal(screen) * 200.0, PAINT_LAYER)
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return {}
	var part = hit["collider"].get_meta("paintable", null)
	if part == null or not part.is_canvas() or (mage and mage.global_position.distance_to(hit["position"]) > reach):
		return {}
	return {"position": hit["position"], "part": part}

## Player 1's colours sit bottom left, player 2's bottom right.
func _layout_chips() -> void:
	chips.clear()
	var view := get_viewport().get_visible_rect().size
	for p in palettes:
		for i in palettes[p].size():
			var x: float = 30.0 + i * 64.0 if p == 1 else view.x - 30.0 - 54.0 - (palettes[p].size() - 1 - i) * 64.0
			chips.append({"rect": Rect2(x, view.y - 88.0, 54, 54), "kind": "colour", "player": p, "value": i})
