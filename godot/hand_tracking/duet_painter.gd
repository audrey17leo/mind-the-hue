extends Node
## Two players, two brushes, one watercolour. How you paint something as big as the Portico.
##
## Point and drag. Paint goes down where the brush goes, bleeds outwards, runs into the other player's colour and
## mixes with it (see paint_water.gd). Nothing dries up or gets taken away.
## A landmark is a few big sections: the dome, the columns, a wing. When about half of what you can see of a section
## is covered and both of you have put colour on it, the rest fills itself in and it wakes: a flood of colour
## pours out of it across the district.

signal section_woke(landmark: String, awake: int, total: int, at: Vector3)
signal brushed(landmark: String, at: Vector3, share: float)       ## every so often while painting: how much of the landmark is covered

const PAINT_LAYER := 1 << 19
## which parts of a model belong together, by the start of their name
const SECTIONS := [["Column", "columns"], ["Entablature", "pediment"], ["Pediment", "pediment"], ["PorticoWall", "front wall"], ["MainBlock", "front wall"],
	["Dome", "dome"], ["Lantern", "dome"], ["WingLeft", "left wing"], ["WingRight", "right wing"], ["Hedge", "garden"], ["Tree", "garden"], ["Planter", "garden"], ["Bowl", "bowl"], ["Water", "bowl"]]

@export var camera: Camera3D
@export var mage: Node3D
@export var reach := 60.0                ## stand right back and see the whole thing
@export var brush_size := 0.040          ## brush width, as a share of how far away you are
@export var enough := 0.5                ## how much of what you can see has to be covered
@export var both := 0.10                 ## and how much of it each player has to have touched
@export var palettes := {
	1: [["sunflower", Color("fbc02d")], ["poppy", Color("ee4f45")], ["sage", Color("7cc05a")]],
	2: [["sky", Color("4a90f0")], ["violet", Color("9b62e0")], ["teal", Color("2bb5a3")]],
}

var colour_index := {1: 0, 2: 0}
var hover := {1: "", 2: ""}              ## the section under each brush
var chips: Array = []
var asleep := false                      ## no painting while someone is talking
var wanted := 0                          ## the player whose colour a nearly finished section is missing (0: nobody)
var _sections := {}                      ## "landmark/section" -> state
var _waters := {}                        ## landmark -> its wet paint
var _was := {1: false, 2: false}
var _over := {1: "", 2: ""}              ## landmark/section under each brush
var _last := {1: Vector3.INF, 2: Vector3.INF}
var _glow := {}
var _told := 0.0
var _wanted_until := 0.0

func _ready() -> void:
	add_to_group("duet_painter")

func colour_of(p: int) -> Color:
	return palettes[p][colour_index[p]][1]

func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	var n: int = key.keycode - KEY_1
	if n >= 0 and n < 6:                     # 1 2 3 are player one's colours, 4 5 6 are player two's
		var p := 1 if n < 3 else 2
		colour_index[p] = n % 3
		if not HandTracking.tracker_connected:
			HandTracking.painter_player = p
	elif key.keycode == KEY_TAB:
		HandTracking.painter_player = 3 - HandTracking.painter_player
	elif key.keycode == KEY_R:
		reset()

func reset() -> void:
	for w in _waters.values():
		w.wipe()
	_sections.clear()
	wanted = 0

func section_name(part: Node) -> String:
	var n := str(part.get_meta("part", part.name))
	for s in SECTIONS:
		if n.begins_with(s[0]):
			return s[1]
	return n.to_lower()

func _key(part: Node) -> String:
	return str(part.get_meta("landmark", "")) + "/" + section_name(part)

func progress(landmark: String) -> Vector2i:
	var seen := {}
	for node in get_tree().get_nodes_in_group("paintable"):
		if node.is_canvas() and str(node.get_meta("landmark", "")) == landmark:
			seen[_key(node)] = true
	var awake := 0
	for k in seen:
		if _sections.has(k) and _sections[k]["awake"]:
			awake += 1
	return Vector2i(awake, seen.size())

func _physics_process(delta: float) -> void:
	_layout_chips()
	if asleep:
		_last = {1: Vector3.INF, 2: Vector3.INF}
		return
	_wanted_until -= delta
	if _wanted_until <= 0.0:
		wanted = 0
	for p in HandTracking.hands:
		var h: Dictionary = HandTracking.hands[p]
		var pressed: bool = h["down"] and not _was[p]
		_was[p] = h["down"]
		hover[p] = ""
		_over[p] = ""
		if not h["visible"] or not h["down"]:
			_last[p] = Vector3.INF
		if not h["visible"]:
			continue
		if pressed and _press_chip(p, h["pos"]):
			h["busy"] = true
			h["chip"] = true
			continue
		if not h["down"]:
			h["chip"] = false
		if h.get("chip", false):
			continue
		var hit := _aim(h["pos"], pressed)
		if hit.is_empty():
			_last[p] = Vector3.INF
			continue
		hover[p] = section_name(hit["part"])
		_over[p] = _key(hit["part"])
		if pressed:
			h["busy"] = true                     # this hand is painting now, so it doesn't turn the view until it lets go
		if h["down"] and h["busy"]:
			_brush(p, hit["part"], hit["position"], delta)

func _press_chip(p: int, at: Vector2) -> bool:
	for c in chips:
		if (c["rect"] as Rect2).grow(10.0).has_point(at):
			if c["player"] == p or not HandTracking.tracker_connected:
				colour_index[c["player"]] = c["value"]
				if not HandTracking.tracker_connected:
					HandTracking.painter_player = c["player"]        # one mouse: picking the other side's colour picks up their brush
			return true
	return false

## Drag the brush to here. Fast hands leave a line, not dots. Holding still keeps feeding paint in.
func _brush(p: int, part: Node, at: Vector3, delta: float) -> void:
	var r := clampf(camera.global_position.distance_to(at) * brush_size, 0.16, 2.2)
	var from: Vector3 = _last[p]
	var w := water_for(str(part.get_meta("landmark", "")))
	if from == Vector3.INF or from.distance_to(at) > r * 9.0:
		w.drop(at, r, colour_of(p), 0.85)
		_mark(p, part, at, r)
		_last[p] = at
	elif from.distance_to(at) > r * 0.35:
		var steps := clampi(ceili(from.distance_to(at) / (r * 0.45)), 1, 16)
		for i in range(1, steps + 1):
			var q := from.lerp(at, float(i) / steps)
			w.drop(q, r, colour_of(p), 0.55)
			_mark(p, part, q, r)
		_last[p] = at
	else:
		w.drop(at, r * 0.8, colour_of(p), 1.6 * delta)
	_told -= delta
	if _told <= 0.0:
		_told = 0.35
		brushed.emit(str(part.get_meta("landmark", "")), at, covered(str(part.get_meta("landmark", ""))))

## The wet paint round a landmark, made the first time someone paints it.
func water_for(landmark: String) -> PaintWater:
	if _waters.has(landmark):
		return _waters[landmark]
	var parts := []
	var box := AABB()
	for n in get_tree().get_nodes_in_group("paintable"):
		if n.is_canvas() and str(n.get_meta("landmark", "")) == landmark:
			var b: AABB = n.global_transform * n.get_aabb()
			box = b if parts.is_empty() else box.merge(b)
			parts.append(n)
	var w := PaintWater.new()
	add_child(w)
	w.setup(box, parts)
	_waters[landmark] = w
	return w

func _section(key: String) -> Dictionary:
	if not _sections.has(key):
		var parts := []
		var points := []
		for n in get_tree().get_nodes_in_group("paintable"):
			if n.is_canvas() and _key(n) == key:
				parts.append(n)
		for n in parts:
			points.append_array(n.sample_points(2.0, maxi(24, int(420.0 / parts.size()))))
		var who := PackedByteArray()
		who.resize(points.size())
		_sections[key] = {"landmark": key.get_slice("/", 0), "name": key.get_slice("/", 1), "parts": parts, "points": points, "who": who, "awake": false, "share": 0.0}
	return _sections[key]

## Remember which places this dab reached, once it has bled a little, and wake the section if that's enough.
func _mark(p: int, part: Node, at: Vector3, r: float) -> void:
	var landmark := str(part.get_meta("landmark", ""))
	var near := {}
	for n in get_tree().get_nodes_in_group("paintable"):
		if n.is_canvas() and str(n.get_meta("landmark", "")) == landmark and (n.global_transform * n.get_aabb()).grow(r * 1.5).has_point(at):
			near[_key(n)] = true
	for key in near:
		var s := _section(key)
		if s["awake"]:
			continue
		var pts: Array = s["points"]
		var who: PackedByteArray = s["who"]
		var eye := camera.global_position
		var seen := 0
		var got := 0
		var mine := [0, 0, 0]
		for i in pts.size():
			if (pts[i][0] as Vector3).distance_squared_to(at) < r * r * 2.6:
				who[i] = who[i] | p
			if (pts[i][1] as Vector3).dot(eye - pts[i][0]) <= 0.0:
				continue
			seen += 1
			if who[i]:
				got += 1
				mine[1] += who[i] & 1
				mine[2] += who[i] >> 1
		s["who"] = who
		s["share"] = float(got) / maxf(1.0, seen)
		var need := maxf(1.0, both * seen)
		if s["share"] >= enough:
			if mine[1] >= need and mine[2] >= need:
				wake(key, at)
			else:
				wanted = 1 if mine[1] < need else 2             # half done, but only one of you has been here
				_wanted_until = 3.0

func wake(key: String, at: Vector3) -> void:
	var s := _section(key)
	if s["awake"]:
		return
	s["awake"] = true
	wanted = 0
	_fill(s, at)
	var done := progress(s["landmark"])
	section_woke.emit(s["landmark"], done.x, done.y, at)

## The rest of the section fills itself in, spreading out from the last stroke in both players' colours.
func _fill(s: Dictionary, at: Vector3) -> void:
	var w := water_for(s["landmark"])
	var pts: Array = s["points"]
	var who: PackedByteArray = s["who"]
	var todo := []
	for i in pts.size():
		if who[i] == 0:
			todo.append([(pts[i][0] as Vector3).distance_to(at), pts[i][0]])
	todo.sort_custom(func(a, b): return a[0] < b[0])
	var a := colour_of(1)
	var b := colour_of(2)
	var r := maxf(w.cell * 3.2, 0.3)
	var each := maxi(1, ceili(todo.size() / 110.0))
	for i in todo.size():
		var q: Vector3 = todo[i][1]
		var side := smoothstep(0.35, 0.65, 0.5 + 0.5 * sin(q.x * 0.55 / w.cell * 0.3 + sin(q.y * 0.4 / w.cell * 0.3) * 1.7 + q.z * 0.3))
		w.drop(q, r, Color(pow(a.r, 1.0 - side) * pow(b.r, side), pow(a.g, 1.0 - side) * pow(b.g, side), pow(a.b, 1.0 - side) * pow(b.b, side)), 0.8)
		if i % each == each - 1:
			await get_tree().process_frame

## Share of a landmark that has paint on it.
func covered(landmark: String) -> float:
	var total := 0.0
	for s in _sections.values():
		if s["landmark"] == landmark:
			total += 1.0 if s["awake"] else s["share"]
	return total / maxf(1.0, progress(landmark).y)

## Whatever a brush is over lifts very slightly, all of that section at once.
func _process(delta: float) -> void:
	for n in get_tree().get_nodes_in_group("paintable"):
		if not n.is_canvas():
			continue
		var key := _key(n)
		var want := 0.0
		if (key == _over[1] or key == _over[2]) and not _sections.get(key, {}).get("awake", false) and not (HandTracking.hands[1]["down"] or HandTracking.hands[2]["down"]):
			want = 0.05
		var g: float = lerpf(_glow.get(n, 0.0), want, 1.0 - exp(-delta * 10.0))
		_glow[n] = g
		n.set_instance_shader_parameter("pulse", g)

## Hands wobble and hedges are thin: if a press just misses, take the nearest thing you could have meant.
func _aim(screen: Vector2, pressed: bool) -> Dictionary:
	var hit := _pick(screen)
	if not hit.is_empty() or not pressed:
		return hit
	var unit: float = get_viewport().get_visible_rect().size.y / 100.0
	for ring in [1.5, 3.0]:
		for i in 8:
			hit = _pick(screen + Vector2.from_angle(TAU * i / 8.0) * ring * unit)
			if not hit.is_empty():
				return hit
	return {}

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
