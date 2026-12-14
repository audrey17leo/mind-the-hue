extends Node
## WASD walks the camera around the quad, relative to where it is facing. Hold Shift to go faster.
## The left hand still turns the view; this only moves where you stand.

@export var target: Node3D                 ## the camera pivot
@export var speed := 8.0                   ## metres per second
@export var run_multiplier := 2.0
@export var bounds := 45.0                 ## how far from the Portico you can wander
@export var smoothing := 10.0              ## higher stops and starts more sharply

var _velocity := Vector3.ZERO


func _process(delta: float) -> void:
	if target == null:
		return
	var input := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	var basis := Basis(Vector3.UP, target.rotation.y)     # yaw only, so looking down never slows you
	var wish := (basis.x * input.x + basis.z * input.y)
	if wish.length() > 1.0:
		wish = wish.normalized()
	var top := speed * (run_multiplier if Input.is_physical_key_pressed(KEY_SHIFT) else 1.0)
	_velocity = _velocity.lerp(wish * top, clampf(smoothing * delta, 0.0, 1.0))
	var p := target.position + _velocity * delta
	var flat := Vector2(p.x, p.z).limit_length(bounds)
	target.position = Vector3(flat.x, p.y, flat.y)
