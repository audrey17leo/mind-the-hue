class_name ColourLife
extends Node
## Keeps the map of where colour has come back. London starts desaturated and only painting changes that:
## waking part of a landmark sends its colour flooding out through everything around it.

signal flooded(region: int)
const SIZE := Vector2i(512, 358)
const METRES := Vector2(358.2, 250.2)
const HUB := Vector2(175.5, 90.0)
var whole := 0.0                          ## share of the city restored, 0 to 1
var _img: Image
var _tex: ImageTexture
var _dot: Image
var _masks: Array[Image] = []
var _floods: Array = []
var _tick := 0.0
var _dirty := true

func _enter_tree() -> void:
	add_to_group("colour_life")
	_img = Image.create_empty(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
	_img.fill(Color(1, 1, 1, 0))
	_tex = ImageTexture.create_from_image(_img)
	_dot = Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			_dot.set_pixel(x, y, Color(1, 1, 1, 1.0 - smoothstep(0.72, 1.0, Vector2(x - 31.5, y - 31.5).length() / 31.5)))
	for i in 5:
		var m := (load("res://environment/textures/region_%d.png" % i) as Texture2D).get_image()
		if m.is_compressed():
			m.decompress()
		m.convert(Image.FORMAT_RGBA8)
		_masks.append(m)
	RenderingServer.global_shader_parameter_set("life_map", _tex)
	RenderingServer.global_shader_parameter_set("life_all", 0.0)

func pixel(at: Vector3) -> Vector2:
	return Vector2(at.x + HUB.x, at.z + HUB.y) / METRES * Vector2(SIZE)

func at(where: Vector3) -> float:
	var p := Vector2i(pixel(where)).clamp(Vector2i.ZERO, SIZE - Vector2i.ONE)
	return _img.get_pixelv(p).a

func drop(where: Vector3, radius: float, region := -1) -> void:
	var d := maxi(2, int(radius * 2.0 * SIZE.x / METRES.x))
	var s := _dot.duplicate() as Image
	s.resize(d, d, Image.INTERPOLATE_BILINEAR)
	var to := Vector2i(pixel(where)) - Vector2i(d, d) / 2
	if region < 0:
		_img.blend_rect(s, Rect2i(0, 0, d, d), to)
	else:                                   # stay inside the district
		var sheet := Image.create_empty(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
		sheet.blit_rect(s, Rect2i(0, 0, d, d), to)
		_img.blend_rect_mask(sheet, _masks[region], Rect2i(Vector2i.ZERO, SIZE), Vector2i.ZERO)
	_dirty = true

func flood(where: Vector3, radius: float, region: int, seconds := 6.0) -> void:
	_floods.append({"p": where, "r": 2.0, "to": radius, "v": radius / seconds, "region": region})
	flooded.emit(region)

func set_whole(share: float) -> void:
	whole = share

func restore_all() -> void:
	_img.fill(Color.WHITE)
	_dirty = true
	whole = 1.0

func _process(delta: float) -> void:
	var shown: float = get_meta("shown", 0.0)
	if absf(shown - whole) > 0.001:
		shown = move_toward(shown, whole, delta * 0.12)
		set_meta("shown", shown)
		RenderingServer.global_shader_parameter_set("life_all", shown)
	_tick += delta
	if _tick < 0.08:
		return
	for i in range(_floods.size() - 1, -1, -1):
		var f: Dictionary = _floods[i]
		f["r"] += f["v"] * _tick
		drop(f["p"], minf(f["r"], f["to"]), f["region"])
		if f["r"] >= f["to"]:
			_floods.remove_at(i)
	_tick = 0.0
	if _dirty:
		_tex.update(_img)
		_dirty = false
