extends Control
## What the players see on top of the painting: both brushes, both palettes, the hand-tracking button, and district names.

@export var painter: Node
@export var game_mode: Node
@export var moods: Node
@export var show_words := false          ## district names, hints and progress; off for now
const INK := Color(0.20, 0.17, 0.28)
var _font: Font

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = load("res://environment/fonts/hand.ttf") if ResourceLoader.exists("res://environment/fonts/hand.ttf") else ThemeDB.fallback_font

func _process(_delta: float) -> void:
	queue_redraw()

func _blob(at: Vector2, r: float, c: Color, seed_: float) -> void:     # a dab of paint, not a perfect circle
	var pts := PackedVector2Array()
	for i in 40:
		var a := i / 40.0 * TAU
		pts.append(at + Vector2(cos(a), sin(a)) * r * (1.0 + 0.05 * sin(a * 3.0 + seed_) + 0.035 * sin(a * 7.0 + seed_ * 2.0)))
	draw_colored_polygon(pts, c)
	pts.append(pts[0])
	draw_polyline(pts, c.darkened(0.25), 2.0, true)

## A little hand, top right. Pale: the webcam isn't on, click it (or press H) to start. Coloured: it can see your hands.
func hand_spot() -> Vector2:
	return Vector2(get_viewport_rect().size.x - 52.0, 52.0)

func _hand_button(_view: Vector2) -> void:
	var at := hand_spot()
	var on: bool = HandTracking.tracker_connected
	var waiting: bool = HandTracking.starting > 0.0 and not on
	var skin := Color("4cc3b4") if on and HandTracking.hands_seen > 0 else Color("f7c948") if on else Color(0.62, 0.60, 0.68)
	if waiting:
		skin = skin.lerp(Color("f7c948"), 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006))
	_blob(at, 27.0, Color(1, 0.985, 0.95, 0.92), 2.0)
	for i in 4:                                  # fingers
		var x := (i - 1.5) * 5.6
		draw_line(at + Vector2(x, 3), at + Vector2(x * 1.12, -11.0 + absf(i - 1.4) * 2.2), skin, 5.0, true)
		draw_circle(at + Vector2(x * 1.12, -11.0 + absf(i - 1.4) * 2.2), 2.5, skin)
	draw_line(at + Vector2(-7, 9), at + Vector2(-15, 1), skin, 5.2, true)
	draw_circle(at + Vector2(-15, 1), 2.6, skin)
	draw_circle(at + Vector2(0, 7), 10.5, skin)

func _input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT and click.position.distance_to(hand_spot()) < 30.0:
		HandTracking.start_tracker()
		get_viewport().set_input_as_handled()

func _line(text: String, y: float, size: int, alpha := 1.0) -> void:
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var at := Vector2((get_viewport_rect().size.x - w) * 0.5, y)
	draw_string_outline(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, int(size * 0.42), Color(1, 0.985, 0.95, 0.88 * alpha))
	draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(INK, alpha))

func _draw() -> void:
	if painter.asleep:                          # someone is talking: put the paints away
		return
	var view := get_viewport_rect().size
	var now := Time.get_ticks_msec() / 1000.0
	for c in painter.chips:
		var p: int = c["player"]
		var on: bool = painter.colour_index[p] == c["value"]
		var mid: Vector2 = (c["rect"] as Rect2).get_center()
		if painter.wanted == p:                  # this section still needs your colour
			mid.y -= absf(sin(now * 5.0 + c["value"] * 0.7)) * 14.0
		if on:
			_blob(mid, 30.0, Color(1, 0.985, 0.95), c["value"] + p)
		_blob(mid, 23.0 if on else 18.0, painter.palettes[p][c["value"]][1], c["value"] * 2.0 + p)
	if show_words and game_mode.progress_text != "":
		_line(game_mode.progress_text, 58.0, 30)
	if show_words and game_mode.hint != "":
		_line(game_mode.hint, 92.0, 20)
	for p in HandTracking.hands:
		var h: Dictionary = HandTracking.hands[p]
		if not h["visible"]:
			continue
		var b: Vector2 = h["pos"]
		_blob(b, 15.0 if h["down"] else 11.0, painter.colour_of(p), now * 2.0 + p)
		draw_arc(b, 19.0, 0, TAU, 40, Color(1, 0.985, 0.95, 0.9), 3.0, true)
	_hand_button(view)
	if show_words and moods and moods.card_age < 5.0:
		var a := smoothstep(0.2, 1.2, moods.card_age) * (1.0 - smoothstep(3.6, 5.0, moods.card_age))
		_line(moods.card, view.y * 0.40, 76, a)
		_line(moods.card_line, view.y * 0.40 + 42.0, 26, a)
