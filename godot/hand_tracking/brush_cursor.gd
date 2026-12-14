extends Control
## Draws the brush on screen: a ring while hovering, a filled dab while painting,
## plus a small status line so you can tell whether the webcam tracker is connected.

@export var painter: Node

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	var colour: Color = painter.get("current_colour") if painter else Color.WHITE
	if HandTracking.brush_visible:
		var p: Vector2 = HandTracking.brush_pos
		if HandTracking.brush_down:
			draw_circle(p, 14.0, Color(colour, 0.85))
		draw_arc(p, 16.0, 0.0, TAU, 40, Color(0.1, 0.1, 0.1, 0.6), 2.0, true)
		draw_arc(p, 14.0, 0.0, TAU, 40, colour, 2.0, true)
	var status := "webcam hands: %d" % HandTracking.hands_seen if HandTracking.tracker_connected else "no tracker: mouse mode (left paints, right drag turns)"
	draw_string(ThemeDB.fallback_font, Vector2(16, 28), status + "   walk: WASD   restore colour: 7   tints: 1-6   reset: R", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.15, 0.15, 0.15))
	draw_rect(Rect2(Vector2(16, 40), Vector2(28, 14)), colour)
	draw_rect(Rect2(Vector2(16, 40), Vector2(28, 14)), Color(0.15, 0.15, 0.15), false, 1.0)
	if colour == Color.WHITE:
		draw_string(ThemeDB.fallback_font, Vector2(50, 53), "restore", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.15, 0.15, 0.15))
