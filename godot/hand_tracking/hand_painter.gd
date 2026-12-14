extends Node
## Turns the brush hand into watercolour strokes on anything with watercolour_paintable.gd.
## The default brush (key 7) brings back each object's own colour, and keeps feeding a bloom that spreads
## that colour out into everything nearby. Keys 1 to 6 glaze the Paint Mage's wing shades on top.
## R clears everything back to grey.

const PAINT_LAYER := 1 << 19          ## must match watercolour_paintable.gd

@export var camera: Camera3D
@export var brush_radius_m := 0.35       ## brush size in metres, the same on every object
@export var colours: Array[Color] = [
	Color("e2678c"), Color("e8b03a"), Color("e88a3a"), Color("e65d5a"), Color("6a55b0"), Color("2f8f84"), Color.WHITE,
]
@export var max_jump_uv := 0.08        ## a bigger UV jump between frames is a seam or another face: start a new stroke

var colour_index := 6                  ## starts on the restoring brush
var current_colour: Color:
	get:
		return colours[colour_index]

var _last_target: Node = null
var _last_uv := Vector2(-1, -1)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo:
		var n: int = key.keycode - KEY_1
		if n >= 0 and n < colours.size():
			colour_index = n
		elif key.keycode == KEY_R:
			ColourBloom.clear()
			for node in get_tree().get_nodes_in_group("paintable"):
				node.clear_paint()


func _physics_process(_delta: float) -> void:
	if camera == null or not HandTracking.brush_down:
		_last_target = null
		return
	var screen: Vector2 = HandTracking.brush_pos
	var from := camera.project_ray_origin(screen)
	var to := from + camera.project_ray_normal(screen) * 500.0
	var query := PhysicsRayQueryParameters3D.create(from, to, PAINT_LAYER)
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		_last_target = null
		return
	var target = hit["collider"].get_meta("paintable", null)
	if target == null:
		_last_target = null
		return
	ColourBloom.feed(hit["position"])
	var uv: Vector2 = target.uv_from_hit(hit["position"], int(hit.get("face_index", -1)))
	if uv.x < 0.0:
		_last_target = null
		return
	if target == _last_target and uv.distance_to(_last_uv) < max_jump_uv:
		target.paint_stroke(_last_uv, uv, current_colour, brush_radius_m)
	else:
		target.paint_dab(uv, current_colour, brush_radius_m)
	_last_target = target
	_last_uv = uv
