extends Node3D
## A pigeon pottering about: every few seconds it pecks at the ground or turns a little.

@export var peck_every := Vector2(1.5, 4.0)   ## seconds between moves, min and max

var _rng := RandomNumberGenerator.new()
var _base_rot := Vector3.ZERO
var _t := 0.0
var _next := 1.0

func _ready() -> void:
	_rng.randomize()
	_base_rot = rotation
	_next = _rng.randf_range(peck_every.x, peck_every.y)

func _process(delta: float) -> void:
	_t += delta
	if _t < _next:
		return
	_t = 0.0
	_next = _rng.randf_range(peck_every.x, peck_every.y)
	var tw := create_tween()
	if _rng.randf() < 0.65:
		# peck: tip forward onto the beak and back up, twice
		for i in 2:
			tw.tween_property(self, "rotation:x", _base_rot.x - deg_to_rad(28), 0.12).set_trans(Tween.TRANS_SINE)
			tw.tween_property(self, "rotation:x", _base_rot.x, 0.16).set_trans(Tween.TRANS_SINE)
	else:
		# shuffle round to face somewhere new
		_base_rot.y += deg_to_rad(_rng.randf_range(-70, 70))
		tw.tween_property(self, "rotation:y", _base_rot.y, 0.35).set_trans(Tween.TRANS_SINE)
