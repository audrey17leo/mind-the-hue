extends Node3D
## Two views, one camera. Exploring, you look down on the world like a model on a table.
## Reach a big landmark and the camera swings down and turns to face it, so you can see all of what you're painting.
## Pinch-drag (or right-drag) still turns and tilts it from there.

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
var easel := 0.0                                    ## 0 exploring, 1 painting a landmark
var _tilt := 0.0
var _turn_for := 0.0

@onready var _camera: Camera3D = $Camera3D

func _ready() -> void:
	snap()

func snap() -> void:
	easel = _want()
	_place()

func _want() -> float:
	return smoothstep(arrive_at, settled_at, mage.global_position.distance_to(landmark)) if mage else 0.0

func _process(delta: float) -> void:
	var before := easel
	easel = lerpf(easel, _want(), 1.0 - exp(-delta * 2.2))
	if before < 0.15 and easel >= 0.15:
		_turn_for = 2.5                             # turn to face it once, then leave the view to the players
	var d: Vector2 = HandTracking.rotate_delta
	if d != Vector2.ZERO:
		_turn_for = 0.0
		rotation.y -= d.x
		_tilt = clampf(_tilt + d.y, deg_to_rad(-22.0), deg_to_rad(22.0))
	elif _turn_for > 0.0 and mage:
		_turn_for -= delta
		var to := landmark - mage.global_position
		rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-delta * 2.0))
	_place()

func _place() -> void:
	rotation.x = clampf(deg_to_rad(lerpf(explore_tilt, easel_tilt, easel)) + _tilt, deg_to_rad(-75.0), deg_to_rad(5.0))
	_camera.transform = Transform3D(Basis.IDENTITY, Vector3(0, lerpf(0.0, 0.9, easel), lerpf(explore_distance, easel_distance, easel)))
	_camera.fov = lerpf(explore_fov, easel_fov, easel)
