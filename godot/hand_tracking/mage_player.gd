extends CharacterBody3D
## You are the Paint Mage. WASD flies her around, relative to where the camera faces.
## Shift goes faster, Space does her flying loop. She hovers just above whatever is
## under her, so she rises up the Portico steps, and walls and columns stop her.
## The camera pivot follows her; the pilot's hand (or right-drag) still turns the view.

@export var camera_pivot: Node3D
@export var speed := 5.0                   ## metres per second
@export var run_multiplier := 1.8
@export var hover_height := 0.35           ## how far above the ground she floats
@export var turn_speed := 10.0
@export var bounds := 170.0                ## how far from the Hub she can wander
@export var camera_height := 1.4           ## the point the camera orbits, above her feet

var can_move := true
var _anim: AnimationPlayer
var _looping := false

const GROUND_MASK := 1 | (1 << 19)         ## the island (layer 1) and the paintable landmarks
const WATER_LEVEL := -0.55                 ## she skims over the Thames and the sea


func _ready() -> void:
	_anim = find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _anim:
		for clip in ["Hover", "Fly"]:
			if _anim.has_animation(clip):
				_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		if _anim.has_animation("Jump"):
			_anim.get_animation("Jump").loop_mode = Animation.LOOP_NONE
		_anim.animation_finished.connect(_on_anim_finished)
		_play("Hover", 0.0)
	if camera_pivot:
		camera_pivot.global_position = global_position + Vector3.UP * camera_height


func _physics_process(delta: float) -> void:
	var input := Vector2.ZERO
	if can_move:
		input = Vector2(
			float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
			float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	var yaw := camera_pivot.rotation.y if camera_pivot else 0.0
	var b := Basis(Vector3.UP, yaw)
	var wish := b.x * input.x + b.z * input.y
	if wish.length() > 1.0:
		wish = wish.normalized()
	var top := speed * (run_multiplier if Input.is_physical_key_pressed(KEY_SHIFT) else 1.0)
	var flat := Vector3(velocity.x, 0, velocity.z).lerp(wish * top, clampf(10.0 * delta, 0.0, 1.0))

	# float a little above whatever is underneath: paving, a step, a lawn
	var from := global_position + Vector3.UP * 3.0
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 30.0, GROUND_MASK)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var ground_y: float = hit["position"].y if not hit.is_empty() else WATER_LEVEL
	ground_y = maxf(ground_y, WATER_LEVEL)
	var climb := (ground_y + hover_height - global_position.y) * 8.0

	velocity = Vector3(flat.x, climb, flat.z)
	move_and_slide()
	var p := Vector2(global_position.x, global_position.z).limit_length(bounds)
	global_position = Vector3(p.x, global_position.y, p.y)

	var horiz := Vector2(velocity.x, velocity.z)
	if horiz.length() > 0.3:
		rotation.y = lerp_angle(rotation.y, atan2(velocity.x, velocity.z), turn_speed * delta)

	if camera_pivot:
		var target := global_position + Vector3.UP * camera_height
		camera_pivot.global_position = camera_pivot.global_position.lerp(target, clampf(8.0 * delta, 0.0, 1.0))

	if _looping or _anim == null:
		return
	if can_move and Input.is_physical_key_pressed(KEY_SPACE) and _anim.has_animation("Jump"):
		_looping = true
		_anim.play("Jump", 0.15)
	elif horiz.length() > 0.4:
		_play("Fly", 0.3)
	else:
		_play("Hover", 0.3)


func _play(clip: String, blend: float) -> void:
	if _anim and _anim.has_animation(clip) and _anim.current_animation != clip:
		_anim.play(clip, blend)


func _on_anim_finished(clip: StringName) -> void:
	if clip == "Jump":
		_looping = false
		_play("Fly" if Vector2(velocity.x, velocity.z).length() > 0.4 else "Hover", 0.25)
