extends Node
## Hand input for Mind the Hue. Add as an autoload called HandTracking.
##
## Listens for hand_tracker.py on UDP and turns the two hands into game input:
##   brush hand  -> brush_pos (screen pixels), brush_visible, brush_down (pinch to paint)
##   other hand  -> rotate_down and rotate_delta (pinch and drag to turn the model)
## With no tracker running it falls back to the mouse: left button paints, right drag rotates.

# ---- settings: these are the numbers to match to the watercolour web demo ----
@export var port := 4242
@export var brush_side := "Right"      ## the player's own hand that holds the brush
@export var pinch_on := 0.35           ## thumb to index gap (in palm lengths) that starts painting
@export var pinch_off := 0.50          ## gap that stops painting; bigger than pinch_on so it doesn't flicker
@export var frame_margin := 0.12       ## edge of the camera view that maps past the screen, so corners are reachable
@export var lost_after := 0.25         ## seconds without seeing a hand before it counts as gone
@export var smooth_min_cutoff := 1.2   ## brush smoothing (One Euro filter): lower = steadier when slow
@export var smooth_beta := 0.02        ##   higher = less lag when moving fast
@export var rotate_gain := 3.0         ## how far the model turns per hand movement
@export var mouse_fallback := true
@export var split_players := true      ## two people, one webcam: whoever is on the left half is player 1, the right half is player 2
var painter_player := 1                ## which player holds the brush; the other one steers (pinch and drag turns the view)

# ---- what the game reads ----
var tracker_connected := false
var brush_pos := Vector2.ZERO
var brush_visible := false
var brush_down := false
var rotate_down := false
var rotate_delta := Vector2.ZERO       ## this frame's turn, in radians (x = around up, y = tilt)
var hands_seen := 0
var starting := 0.0                    ## counts down while the webcam window is opening
## both players at once: player -> {pos (pixels), visible, down, busy}. "busy" is set by the painter while
## that hand is holding a brush stroke or a button, so it doesn't also turn the view.
var hands := {1: {"pos": Vector2.ZERO, "visible": false, "down": false, "busy": false}, 2: {"pos": Vector2.ZERO, "visible": false, "down": false, "busy": false}}
var _filters := {}
var _grab := {1: Vector2.INF, 2: Vector2.INF}

var _udp := PacketPeerUDP.new()
var _latest := {}                      ## side -> {"lm": PackedFloat32Array, "time": float}
var _aspect := 4.0 / 3.0
var _last_packet := -100.0
var _brush_pinched := false
var _rotate_pinched := false
var _rotate_last := Vector2.ZERO
var _fx: OneEuro
var _fy: OneEuro
var _mouse_rot_last := Vector2.ZERO


class OneEuro:
	var min_cutoff: float
	var beta: float
	var d_cutoff := 1.0
	var x_prev := 0.0
	var dx_prev := 0.0
	var started := false

	func _init(mc: float, b: float) -> void:
		min_cutoff = mc
		beta = b

	func reset() -> void:
		started = false

	func _alpha(cutoff: float, dt: float) -> float:
		var tau := 1.0 / (TAU * cutoff)
		return 1.0 / (1.0 + tau / dt)

	func filter(x: float, dt: float) -> float:
		if not started:
			started = true
			x_prev = x
			dx_prev = 0.0
			return x
		var dx := (x - x_prev) / dt
		dx_prev = lerpf(dx_prev, dx, _alpha(d_cutoff, dt))
		var cutoff := min_cutoff + beta * absf(dx_prev)
		x_prev = lerpf(x_prev, x, _alpha(cutoff, dt))
		return x_prev


func _ready() -> void:
	_fx = OneEuro.new(smooth_min_cutoff, smooth_beta)
	_fy = OneEuro.new(smooth_min_cutoff, smooth_beta)
	var err := _udp.bind(port, "127.0.0.1")
	if err != OK:
		push_warning("HandTracking: could not listen on UDP port %d (error %d)" % [port, err])


## Opens the hand tracker (a separate little program that watches the webcam). The first time, it sets itself up.
func start_tracker() -> void:
	if tracker_connected or starting > 0.0:
		return
	var home := ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
	if OS.get_name() == "macOS":
		# a fresh launcher written by the game opens straight away; a downloaded one gets stopped by macOS
		var go := OS.get_user_data_dir().path_join("hand tracker.command")
		var f := FileAccess.open(go, FileAccess.WRITE)
		if f == null:
			return
		f.store_string("#!/bin/bash\nexec bash \"%s\"\n" % home.path_join("Start hand tracker.command").c_escape())
		f.close()
		FileAccess.set_unix_permissions(go, 0b111101101 as FileAccess.UnixPermissionFlags)
		OS.create_process("/usr/bin/open", [go])
	elif OS.get_name() == "Windows":
		OS.shell_open(home.path_join("Start hand tracker.bat"))
	else:
		return
	starting = 90.0

func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and not event.is_echo() and event.physical_keycode == KEY_H:
		start_tracker()

func _process(delta: float) -> void:
	starting = maxf(0.0, starting - delta)
	var now := Time.get_ticks_msec() / 1000.0
	_read_packets(now)
	tracker_connected = now - _last_packet < 1.0
	rotate_delta = Vector2.ZERO
	if tracker_connected and split_players:
		_update_both(now, maxf(delta, 0.001))
	elif tracker_connected:
		_update_from_hands(now, maxf(delta, 0.001))
	elif mouse_fallback:
		_update_from_mouse()
		for p in hands:
			var mine: bool = p == painter_player
			hands[p]["pos"] = brush_pos if mine else hands[p]["pos"]
			hands[p]["visible"] = mine
			hands[p]["down"] = mine and brush_down
	else:
		brush_visible = false
		brush_down = false
		rotate_down = false


func _read_packets(now: float) -> void:
	while _udp.get_available_packet_count() > 0:
		var data = JSON.parse_string(_udp.get_packet().get_string_from_utf8())
		if typeof(data) != TYPE_DICTIONARY:
			continue
		_last_packet = now
		_aspect = float(data.get("aspect", _aspect))
		var hands: Array = data.get("hands", [])
		hands_seen = hands.size()
		for h in hands:
			var lm := PackedFloat32Array(h.get("lm", []))
			if lm.size() == 63:
				var key := str(h.get("side", ""))
				if split_players:
					key = "P1" if lm[0] < 0.5 else "P2"
				_latest[key] = {"lm": lm, "time": now}


func _point(lm: PackedFloat32Array, i: int) -> Vector2:
	# landmark in camera units with x stretched by the aspect ratio, so distances are true
	return Vector2(lm[i * 3] * _aspect, lm[i * 3 + 1])


func _pinch_ratio(lm: PackedFloat32Array) -> float:
	var palm := _point(lm, 0).distance_to(_point(lm, 9))
	return _point(lm, 4).distance_to(_point(lm, 8)) / maxf(palm, 0.0001)


func _pinch_spot(lm: PackedFloat32Array) -> Vector2:
	# between thumb tip and index tip, in 0..1 camera space
	return Vector2((lm[12] + lm[24]) * 0.5, (lm[13] + lm[25]) * 0.5)


func _hand(side: String, now: float):
	if _latest.has(side) and now - _latest[side]["time"] < lost_after:
		return _latest[side]["lm"]
	return null


func _update_from_hands(now: float, dt: float) -> void:
	var view := get_viewport().get_visible_rect().size
	var brush_key := brush_side
	var other_side := "Left" if brush_side == "Right" else "Right"
	if split_players:
		brush_key = "P%d" % painter_player
		other_side = "P%d" % (3 - painter_player)

	# brush hand
	var b = _hand(brush_key, now)
	if b == null:
		brush_visible = false
		brush_down = false
		_brush_pinched = false
		_fx.reset()
		_fy.reset()
	else:
		var ratio := _pinch_ratio(b)
		if _brush_pinched and ratio > pinch_off:
			_brush_pinched = false
		elif not _brush_pinched and ratio < pinch_on:
			_brush_pinched = true
		var spot := _pinch_spot(b)
		if split_players:                  # each player's half of the camera reaches the whole screen
			spot.x = clampf((spot.x - (0.0 if painter_player == 1 else 0.5)) * 2.0, 0.0, 1.0)
		var u := clampf((spot.x - frame_margin) / (1.0 - 2.0 * frame_margin), 0.0, 1.0)
		var v := clampf((spot.y - frame_margin) / (1.0 - 2.0 * frame_margin), 0.0, 1.0)
		brush_pos = Vector2(_fx.filter(u, dt) * view.x, _fy.filter(v, dt) * view.y)
		brush_visible = true
		brush_down = _brush_pinched

	# rotate hand
	var r = _hand(other_side, now)
	if r == null:
		rotate_down = false
		_rotate_pinched = false
	else:
		var ratio2 := _pinch_ratio(r)
		var spot2 := _pinch_spot(r)
		if _rotate_pinched and ratio2 > pinch_off:
			_rotate_pinched = false
		elif not _rotate_pinched and ratio2 < pinch_on:
			_rotate_pinched = true
			_rotate_last = spot2
		if _rotate_pinched:
			rotate_delta = (spot2 - _rotate_last) * rotate_gain * TAU * 0.25
			_rotate_last = spot2
		rotate_down = _rotate_pinched


## Two people, two brushes, both live. Pinching the landmark paints; pinching anywhere else grabs the view and turns it.
func _update_both(now: float, dt: float) -> void:
	var view := get_viewport().get_visible_rect().size
	for p in hands:
		var h: Dictionary = hands[p]
		var lm = _hand("P%d" % p, now)
		if not _filters.has(p):
			_filters[p] = [OneEuro.new(smooth_min_cutoff, smooth_beta), OneEuro.new(smooth_min_cutoff, smooth_beta)]
		if lm == null:
			h["visible"] = false
			h["down"] = false
			h["busy"] = false
			_grab[p] = Vector2.INF
			_filters[p][0].reset()
			_filters[p][1].reset()
			continue
		var ratio := _pinch_ratio(lm)
		if h["down"] and ratio > pinch_off:
			h["down"] = false
			h["busy"] = false
		elif not h["down"] and ratio < pinch_on:
			h["down"] = true
		var spot := _pinch_spot(lm)
		var u := clampf(((spot.x - (0.0 if p == 1 else 0.5)) * 2.0 - frame_margin) / (1.0 - 2.0 * frame_margin), 0.0, 1.0)
		var v := clampf((spot.y - frame_margin) / (1.0 - 2.0 * frame_margin), 0.0, 1.0)
		h["pos"] = Vector2(_filters[p][0].filter(u, dt) * view.x, _filters[p][1].filter(v, dt) * view.y)
		h["visible"] = true
		if h["down"] and not h["busy"]:
			if _grab[p] != Vector2.INF:
				rotate_delta += (spot - _grab[p]) * rotate_gain * TAU * 0.25
			_grab[p] = spot
		else:
			_grab[p] = Vector2.INF
	brush_pos = hands[painter_player]["pos"]
	brush_visible = hands[painter_player]["visible"]
	brush_down = hands[painter_player]["down"]


func _update_from_mouse() -> void:
	brush_pos = get_viewport().get_mouse_position()
	brush_visible = true
	brush_down = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var right := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	var view := get_viewport().get_visible_rect().size
	var m := brush_pos / view
	if right and rotate_down:
		rotate_delta = (m - _mouse_rot_last) * rotate_gain * TAU * 0.25
	_mouse_rot_last = m
	rotate_down = right
