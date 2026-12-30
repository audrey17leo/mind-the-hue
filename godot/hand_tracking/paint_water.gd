class_name PaintWater
extends Node
## Wet paint for one landmark. Brushes drop paint in, it bleeds outwards, mixes and dries where it stops.
## Two small off-screen canvases take turns: each one draws the next moment of the other.

const SHEET := preload("res://hand_tracking/paint_water.gdshader")
const MAX_DABS := 24
var dims := Vector3i.ONE
var across := 1
var cell := 0.3
var origin := Vector3.ZERO
var still_for := 99.0                      ## seconds since anything was painted; the paint stops being worked out once it has dried
var dry_after := 9.0
var _views: Array[SubViewport] = []
var _mats: Array[ShaderMaterial] = []
var _queue: Array = []
var _wipe := 0
var _dry := false

func setup(box: AABB, parts: Array) -> void:
	box = box.grow(box.get_longest_axis_size() * 0.02 + 0.15)
	cell = maxf(box.get_longest_axis_size() / 150.0, 0.06)
	origin = box.position
	dims = Vector3i((box.size / cell).ceil()) + Vector3i.ONE
	across = maxi(1, ceili(sqrt(float(dims.z) * dims.y / dims.x)))
	var sheet := Vector2i(dims.x * across, dims.y * ceili(float(dims.z) / across))
	for i in 2:
		var v := SubViewport.new()
		v.size = sheet
		v.disable_3d = true
		v.transparent_bg = true
		v.use_hdr_2d = true
		v.render_target_update_mode = SubViewport.UPDATE_ONCE
		v.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
		var r := ColorRect.new()
		r.size = sheet
		var m := ShaderMaterial.new()
		m.shader = SHEET
		m.set_shader_parameter("dims", dims)
		m.set_shader_parameter("across", across)
		r.material = m
		v.add_child(r)
		add_child(v)
		_views.append(v)
		_mats.append(m)
	for i in 2:
		_mats[i].set_shader_parameter("prev", _views[1 - i].get_texture())
	_wipe = 3
	for p in parts:
		p.set_water(self)

func texture() -> Texture2D:
	return _views[1].get_texture()

## Paint at a place: colour, how wide in metres, how much.
func drop(at: Vector3, radius: float, colour: Color, amount: float) -> void:
	var c := Color(maxf(colour.r, 0.02), maxf(colour.g, 0.02), maxf(colour.b, 0.02))
	var q := (at - origin) / cell - Vector3(0.5, 0.5, 0.5)
	_queue.append([Vector4(q.x, q.y, q.z, maxf(radius / cell, 1.6)), Vector4(-log(c.r), -log(c.g), -log(c.b), amount)])
	still_for = 0.0

func wipe() -> void:
	_queue.clear()
	_wipe = 3
	still_for = 0.0

func _process(delta: float) -> void:
	still_for += delta
	var run := still_for < dry_after or _wipe > 0 or not _queue.is_empty()
	for v in _views:
		v.render_target_update_mode = SubViewport.UPDATE_ALWAYS if run else SubViewport.UPDATE_DISABLED
	if not run:
		if not _dry:
			_dry = true
			_mats[0].set_shader_parameter("dab_count", 0)
		return
	_dry = false
	var pos := PackedVector4Array()
	var ink := PackedVector4Array()
	pos.resize(MAX_DABS)
	ink.resize(MAX_DABS)
	var n := 0 if _wipe > 0 else mini(_queue.size(), MAX_DABS)
	for i in n:
		pos[i] = _queue[i][0]
		ink[i] = _queue[i][1]
	_queue = _queue.slice(n)
	_mats[0].set_shader_parameter("dabs", pos)
	_mats[0].set_shader_parameter("inks", ink)
	_mats[0].set_shader_parameter("dab_count", n)
	for m in _mats:
		m.set_shader_parameter("wipe", _wipe > 0)
	_wipe = maxi(0, _wipe - 1)
