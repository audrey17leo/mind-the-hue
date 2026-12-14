extends Node3D
## Plays the Paint Mage's Hover clip on loop.

func _ready() -> void:
	var anim := find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim and anim.has_animation("Hover"):
		anim.get_animation("Hover").loop_mode = Animation.LOOP_LINEAR
		anim.play("Hover")
