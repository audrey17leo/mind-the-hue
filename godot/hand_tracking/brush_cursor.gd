extends Control
## The painter's brush on screen, their palette and the Swap button (bottom left),
## the landmark's progress (top) and a hint about what to do next (bottom).

@export var painter: Node
@export var game_mode: Node

const INK := Color(0.12, 0.12, 0.12)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var view := get_viewport_rect().size
	var colour: Color = painter.get("current_colour") if painter else Color.WHITE
	var p: int = HandTracking.painter_player

	# who is doing what, and whether the webcam is talking to us
	var status := "webcam hands: %d" % HandTracking.hands_seen if HandTracking.tracker_connected else "no webcam tracker: mouse mode"
	draw_string(font, Vector2(16, 28), "Player %d paints, Player %d flies   %s   R resets" % [p, 3 - p, status], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, INK)

	# progress across the top
	var progress: String = game_mode.get("progress_text") if game_mode else ""
	if progress != "":
		_banner(progress, Vector2(view.x * 0.5, 64.0), 20)

	# palette and swap, bottom left
	if painter:
		var names: Array = painter.get("palettes")[p]
		var picked: int = painter.get("colour_index")[p]
		for c in painter.get("chips"):
			var r: Rect2 = c["rect"]
			if c["kind"] == "colour":
				var i: int = c["value"]
				draw_circle(r.get_center(), r.size.x * 0.5, names[i][1])
				if i == picked:
					draw_arc(r.get_center(), r.size.x * 0.5 + 4.0, 0.0, TAU, 48, INK, 3.0, true)
				draw_string(font, Vector2(r.position.x, r.end.y + 18.0), names[i][0], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 13, INK)
			else:
				draw_rect(r, Color(1, 1, 1, 0.85))
				draw_rect(r, INK, false, 1.5)
				draw_string(font, Vector2(r.position.x, r.position.y + 26.0), "Swap", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 18, INK)

	# hint along the bottom
	var hint: String = game_mode.get("hint") if game_mode else ""
	if hint != "":
		_banner(hint, Vector2(view.x * 0.5, view.y - 36.0), 20)

	# the brush itself
	if HandTracking.brush_visible:
		var b: Vector2 = HandTracking.brush_pos
		if HandTracking.brush_down:
			draw_circle(b, 14.0, Color(colour, 0.85))
		draw_arc(b, 16.0, 0.0, TAU, 40, Color(0.1, 0.1, 0.1, 0.6), 2.0, true)
		draw_arc(b, 14.0, 0.0, TAU, 40, colour, 3.0, true)
		draw_string(font, b + Vector2(20, -12), "P%d" % p, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, INK)


func _banner(text: String, centre: Vector2, size: int) -> void:
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
	var at := Vector2(centre.x - w.x * 0.5, centre.y)
	draw_rect(Rect2(at - Vector2(14, size + 4), w + Vector2(28, 14)), Color(1, 1, 1, 0.82))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, INK)
