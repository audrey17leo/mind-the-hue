extends Node3D
## Put this on the node the second hand turns (pinch and drag).
## On a model: it spins the model. On a pivot holding the camera: it orbits the camera round the scene.

@export var yaw_sign := 1.0            ## -1 makes it feel like grabbing the world when this is a camera pivot
@export var min_tilt_deg := -35.0
@export var max_tilt_deg := 35.0
@export var ease_back := 0.0           ## > 0 makes the tilt drift back to level when you let go

func _process(delta: float) -> void:
	var d: Vector2 = HandTracking.rotate_delta
	if d != Vector2.ZERO:
		rotation.y += d.x * yaw_sign
		rotation.x = clampf(rotation.x + d.y, deg_to_rad(min_tilt_deg), deg_to_rad(max_tilt_deg))
	elif ease_back > 0.0 and not HandTracking.rotate_down:
		rotation.x = lerpf(rotation.x, 0.0, clampf(ease_back * delta, 0.0, 1.0))
