extends Control
## What the players see on top of the painting: both brushes, both palettes, the drying ring, and district names.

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

func _line(text: String, y: float, size: int, alpha := 1.0) -> void:
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var at := Vector2((get_viewport_rect().size.x - w) * 0.5, y)
	draw_string_outline(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, int(size * 0.42), Color(1, 0.985, 0.95, 0.88 * alpha))
	draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(INK, alpha))

func _draw() -> void:
	var view := get_viewport_rect().size
	var now := Time.get_ticks_msec() / 1000.0
	for c in painter.chips:
		var p: int = c["player"]
		var on: bool = painter.colour_index[p] == c["value"]
		var mid: Vector2 = (c["rect"] as Rect2).get_center()
		if on:
			_blob(mid, 30.0, Color(1, 0.985, 0.95), c["value"] + p)
		_blob(mid, 23.0 if on else 18.0, painter.palettes[p][c["value"]][1], c["value"] * 2.0 + p)
	if show_words and game_mode.progress_text != "":
		_line(game_mode.progress_text, 58.0, 30)
	if show_words and game_mode.hint != "":
		_line(game_mode.hint, 92.0, 20)
	var wet: Dictionary = painter.waiting()
	for p in HandTracking.hands:
		var h: Dictionary = HandTracking.hands[p]
		if not h["visible"]:
			continue
		var b: Vector2 = h["pos"]
		_blob(b, 15.0 if h["down"] else 11.0, painter.colour_of(p), now * 2.0 + p)
		draw_arc(b, 19.0, 0, TAU, 40, Color(1, 0.985, 0.95, 0.9), 3.0, true)
		if not wet.is_empty():
			draw_arc(b, 26.0, -PI / 2, -PI / 2 + TAU * float(wet["left"]), 48, painter.colour_of(int(wet["player"])), 6.0, true)
	if show_words and moods and moods.card_age < 5.0:
		var a := smoothstep(0.2, 1.2, moods.card_age) * (1.0 - smoothstep(3.6, 5.0, moods.card_age))
		_line(moods.card, view.y * 0.40, 76, a)
		_line(moods.card_line, view.y * 0.40 + 42.0, 26, a)
