extends Node3D
## Two views, one camera. Exploring, you look down on the world like a model on a table.
## Reach a big landmark and the camera swings down and turns to face it, so you can see all of what you're painting.
## You can look anywhere from there, from straight down to up at the sky. The lower you look, the closer the camera comes in behind the mage.
##   trackpad: two-finger swipe looks, pinch zooms      mouse: right-drag looks, wheel zooms
##   keys: arrows look, C puts the view back            webcam: pinch thin air and drag

@export var mage: Node3D
@export var explore_tilt := -42.0
@export var explore_distance := 19.0
@export var explore_fov := 38.0
@export var easel_tilt := 1.5
@export var easel_distance := 13.0
@export var easel_fov := 58.0
@export var landmark := Vector3(-85.5, 0, -27)     ## the Portico; more landmarks can be added to the list later
@export var arrive_at := 47.0                      ## metres from the landmark where the view starts to swing down
@export var settled_at := 37.0
@export var low_distance := 6.5                     ## how close the camera sits once you look along the ground
@export var low_fov := 62.0
@export var trackpad_gain := 0.07
@export var key_gain := 1.5                         ## arrow keys, radians a second
var easel := 0.0                                    ## 0 exploring, 1 painting a landmark
var _tilt := 0.0
var _turn_for := 0.0
var _zoom := 1.0
var _look := Vector2.ZERO                           ## trackpad movement since the last frame
var _boom := 0.0
var talk_to: Node3D                                 ## whoever is speaking: the camera comes down to the two of you
var _talk := 0.0

@onready var _camera: Camera3D = $Camera3D

func _ready() -> void:
	snap()

func snap() -> void:
	easel = _want()
	_place()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventPanGesture:
		_look += (event as InputEventPanGesture).delta * trackpad_gain
	elif event is InputEventMagnifyGesture:
		_zoom = clampf(_zoom / maxf((event as InputEventMagnifyGesture).factor, 0.1), 0.45, 1.8)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom = clampf(_zoom * 0.93, 0.45, 1.8)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom = clampf(_zoom / 0.93, 0.45, 1.8)
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_C:
		_tilt = 0.0
		_zoom = 1.0

func _want() -> float:
	return smoothstep(arrive_at, settled_at, mage.global_position.distance_to(landmark)) if mage else 0.0

func _process(delta: float) -> void:
	var before := easel
	easel = lerpf(easel, _want(), 1.0 - exp(-delta * 2.2))
	if before < 0.15 and easel >= 0.15:
		_turn_for = 2.5                             # turn to face it once, then leave the view to the players
	var keys := Vector2(
			float(Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_LEFT)),
			float(Input.is_physical_key_pressed(KEY_UP)) - float(Input.is_physical_key_pressed(KEY_DOWN)))
	# x turns right, y looks up. Drag, swipe or pinch towards what you want to see.
	var hand: Vector2 = HandTracking.rotate_delta
	var d := Vector2(hand.x, -hand.y) + Vector2(keys.x, keys.y * 0.7) * key_gain * delta + Vector2(-_look.x, _look.y)
	_look = Vector2.ZERO
	if d != Vector2.ZERO:
		_turn_for = 0.0
		rotation.y -= d.x
		var base := _base()
		_tilt = clampf(_tilt + d.y, deg_to_rad(-80.0) - base, deg_to_rad(28.0) - base)
	elif _turn_for > 0.0 and mage:
		_turn_for -= delta
		_tilt = lerpf(_tilt, 0.0, 1.0 - exp(-delta * 2.0))
		var to := landmark - mage.global_position
		rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-delta * 2.0))
	_talk = lerpf(_talk, 1.0 if talk_to else 0.0, 1.0 - exp(-delta * 4.0))
	if talk_to and mage:                            # swing round so you see both of you, side on
		var to := talk_to.global_position - mage.global_position
		var side := atan2(-to.x, -to.z) + 0.75
		rotation.y = lerp_angle(rotation.y, side, 1.0 - exp(-delta * 3.0))
		global_position = global_position.lerp((talk_to.global_position + mage.global_position) * 0.5 + Vector3.UP * 0.75, 1.0 - exp(-delta * 9.0))
	_place()

func _base() -> float:
	return deg_to_rad(lerpf(explore_tilt, easel_tilt, easel))

func _place() -> void:
	var pitch := clampf(_base() + _tilt, deg_to_rad(-80.0), deg_to_rad(28.0))
	var floor_ := deg_to_rad(lerpf(-5.0, easel_tilt, easel))          # the camera itself never swings below this, it just looks up
	rotation.x = minf(pitch, floor_)
	var low := smoothstep(deg_to_rad(explore_tilt), deg_to_rad(-8.0), pitch) * (1.0 - easel)      # 1 when looking along the ground
	var back := lerpf(lerpf(explore_distance, low_distance, low), easel_distance, easel) * _zoom
	var up := lerpf(0.55 * low, 0.9, easel)
	rotation.x = lerpf(rotation.x, deg_to_rad(-17.0), _talk)
	pitch = lerpf(pitch, rotation.x, _talk)
	back = lerpf(back, 6.8, _talk)
	up = lerpf(up, 0.0, _talk)
	low = maxf(low, _talk)
	_boom = back if _boom == 0.0 else _boom
	_boom = minf(lerpf(_boom, back, 0.2), _clear(up, back, low))
	_camera.transform = Transform3D(Basis(Vector3.RIGHT, pitch - rotation.x), Vector3(0, up, _boom))
	_camera.fov = lerpf(lerpf(lerpf(explore_fov, low_fov, low), easel_fov, easel), 46.0, _talk)

## Stops the camera sinking into a hill or a wall when it is low down.
func _clear(up: float, back: float, low: float) -> float:
	if low < 0.35 or not is_inside_tree():
		return back
	var from := to_global(Vector3(0, up, 0))
	var q := PhysicsRayQueryParameters3D.create(from, to_global(Vector3(0, up - 0.35, back + 0.5)), 1)
	if mage is CollisionObject3D:
		q.exclude = [(mage as CollisionObject3D).get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return back if hit.is_empty() else maxf(from.distance_to(hit["position"]) - 0.5, 1.6)
