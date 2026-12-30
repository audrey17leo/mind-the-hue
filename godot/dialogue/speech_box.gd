class_name SpeechBox
extends CanvasLayer
## The speech box: a torn piece of watercolour paper at the bottom of the screen, with the speaker's name on a dab of their colour.
## say() shows a list of lines one at a time. Go on with a click, a pinch, Space, Enter or E.

signal finished
const FONT := preload("res://dialogue/speech.woff2")
const PAPER := Color("fff8ea")
const INK := Color("6d5a55")
@export var letters_a_second := 34.0
var open := false
var _lines: Array = []
var _at := 0
var _shown := 0.0
var _who := ""
var _tint := Color.WHITE
var _pop := 0.0                    ## 0 hidden, 1 fully open
var _sheet: Control
var _voice: AudioStreamPlayer
var _pitch := 1.0
var _was_down := false
var _hold := 0.0                   ## a moment when presses don't count, so the click that opened it doesn't skip a line

func _ready() -> void:
	layer = 20
	_sheet = Control.new()
	_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.draw.connect(_paint)
	add_child(_sheet)
	_voice = AudioStreamPlayer.new()
	_voice.stream = _mumble()
	_voice.volume_db = -13.0
	_voice.max_polyphony = 3
	add_child(_voice)

func say(who: String, tint: Color, lines: Array, pitch := 1.0) -> void:
	if lines.is_empty():
		return
	_who = who
	_tint = tint
	_lines = lines
	_pitch = pitch
	_at = 0
	_shown = 0.0
	_hold = 0.25
	_was_down = true
	open = true

## A tiny made-up voice: one short soft hoot, played at a different pitch for every letter.
func _mumble() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 0.075)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / rate
		var k := float(i) / n
		var v := sin(TAU * 330.0 * t) + 0.45 * sin(TAU * 660.0 * t) + 0.18 * sin(TAU * 990.0 * t)
		data.encode_s16(i * 2, int(v * 0.5 * sin(PI * k) * (1.0 - k * 0.5) * 20000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w

func _process(delta: float) -> void:
	_pop = move_toward(_pop, 1.0 if open else 0.0, delta * 5.0)
	_hold = maxf(0.0, _hold - delta)
	if open:
		var line: String = _lines[_at]
		var before := int(_shown)
		_shown = minf(_shown + letters_a_second * delta, line.length())
		for i in range(before, int(_shown)):
			if i % 2 == 0 and line[i] != " " and line[i] != ".":
				_voice.pitch_scale = _pitch * randf_range(0.88, 1.18) * (1.25 if line[i] == line[i].to_upper() and line[i] != line[i].to_lower() else 1.0)
				_voice.play()
		var down: bool = HandTracking.hands[1]["down"] or HandTracking.hands[2]["down"]        # a mouse click counts as a pinch
		if down and not _was_down and _hold <= 0.0:
			_next()
		_was_down = down
	_sheet.queue_redraw()

func _unhandled_key_input(event: InputEvent) -> void:
	if open and _hold <= 0.0 and event.pressed and not event.is_echo() and event.physical_keycode in [KEY_SPACE, KEY_ENTER, KEY_E]:
		_next()
		get_viewport().set_input_as_handled()

func _next() -> void:
	if _shown < _lines[_at].length():
		_shown = _lines[_at].length()
	elif _at < _lines.size() - 1:
		_at += 1
		_shown = 0.0
	else:
		open = false
		finished.emit()

func _edge(rect: Rect2, wob: float, seed_: float, power: float) -> PackedVector2Array:        # a soft, hand-torn shape
	var pts := PackedVector2Array()
	var c := rect.get_center()
	for i in 120:
		var a := i / 120.0 * TAU
		var x := signf(cos(a)) * pow(absf(cos(a)), power)
		var y := signf(sin(a)) * pow(absf(sin(a)), power)
		var k := sin(a * 3.0 + seed_) * 0.55 + sin(a * 7.0 + seed_ * 2.3) * 0.30 + sin(a * 19.0 + seed_ * 5.1) * 0.15
		pts.append(c + Vector2(x * (rect.size.x * 0.5 + k * wob), y * (rect.size.y * 0.5 + k * wob * 0.8)))
	return pts

func _paint() -> void:
	if _pop <= 0.0 or _lines.is_empty():
		return
	var view := _sheet.get_viewport_rect().size
	var u := view.y / 648.0
	var ease_ := 1.0 - pow(1.0 - _pop, 3.0)
	var size := Vector2(minf(700.0 * u, view.x * 0.86), 158.0 * u)
	var box := Rect2(Vector2((view.x - size.x) * 0.5, view.y - size.y - 26.0 * u + (1.0 - ease_) * 60.0 * u), size)
	_sheet.modulate.a = ease_
	_sheet.draw_colored_polygon(_edge(Rect2(box.position + Vector2(0, 6) * u, box.size), 9.0 * u, 1.3, 0.36), Color(0.25, 0.2, 0.35, 0.20))
	var sheet := _edge(box, 9.0 * u, 1.3, 0.36)
	_sheet.draw_colored_polygon(sheet, PAPER)
	_sheet.draw_colored_polygon(_edge(Rect2(box.position + Vector2(size.x * 0.60, size.y * 0.45), size * Vector2(0.36, 0.48)), 12.0 * u, 4.0, 0.7), Color(_tint, 0.07))        # a faint wash of their colour
	sheet.append(sheet[0])
	_sheet.draw_polyline(sheet, Color(_tint.lerp(INK, 0.35), 0.35), 2.0 * u, true)                                                         # where the paint dried at the edge
	# the name, on a tilted dab of paint
	var ns := int(24 * u)
	var nw := FONT.get_string_size(_who, HORIZONTAL_ALIGNMENT_LEFT, -1, ns).x
	_sheet.draw_set_transform(box.position + Vector2(24, -2) * u, deg_to_rad(-3.5))
	var tab := Rect2(0, -20.0 * u, nw + 46.0 * u, 42.0 * u)
	_sheet.draw_colored_polygon(_edge(tab, 3.5 * u, 2.2, 0.55), _tint.darkened(0.10))
	_sheet.draw_string(FONT, Vector2(23.0 * u, 9.0 * u), _who, HORIZONTAL_ALIGNMENT_LEFT, -1, ns, PAPER)
	_sheet.draw_set_transform(Vector2.ZERO)
	# the words, wrapped first so they never jump to the next row halfway through
	var fs := int(27 * u)
	var row := 0
	var left := int(_shown)
	var rows := _wrap(_lines[_at], size.x - 100.0 * u, fs)
	var top := (158.0 - (rows.size() - 1) * 38.0) * 0.5 + 10.0
	for text in rows:
		if left <= 0:
			break
		_sheet.draw_string(FONT, box.position + Vector2(50.0, top + row * 38.0) * u, text.substr(0, left), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, INK)
		left -= text.length() + 1
		row += 1
	if open and _shown >= _lines[_at].length():        # more to come
		var tip := Vector2(box.get_center().x, box.end.y - 7.0 * u + sin(Time.get_ticks_msec() * 0.007) * 3.5 * u)
		_sheet.draw_colored_polygon(PackedVector2Array([tip + Vector2(-13, -8) * u, tip + Vector2(-5, -10) * u, tip + Vector2(5, -10) * u, tip + Vector2(13, -8) * u, tip + Vector2(3, 6) * u, tip + Vector2(-3, 6) * u]), Color("f5b83d"))

func _wrap(text: String, width: float, fs: int) -> PackedStringArray:
	var rows := PackedStringArray()
	var row := ""
	for word in text.split(" "):
		var longer := word if row == "" else row + " " + word
		if row != "" and FONT.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width:
			rows.append(row)
			row = word
		else:
			row = longer
	rows.append(row)
	return rows
