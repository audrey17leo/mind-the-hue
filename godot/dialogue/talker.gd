class_name Talker
extends Node3D
## Somebody who needs help. A plain circle for now: to use a real character, give `model` a scene.
## They run up shouting, tell you what's wrong, lead you there along the path, and cheer up as you paint.

@export var model: PackedScene
var info: Dictionary
var stage := "meet"                  ## meet, leading, arrive, working, done
var mage: Node3D
var painter: Node
var box: SpeechBox
var trail: PackedVector2Array        ## the way from where they start to their landmark
var cam: Node3D
var _step := 0
var _body: Node3D
var _call: Label3D
var _t := 0.0
var _pace := 0.0
var _said_working := false
var _talking := false

func _ready() -> void:
	add_to_group("talkers")
	var tint := Color(str(info["colour"]))
	if model:
		_body = model.instantiate()
	else:
		var q := QuadMesh.new()
		q.size = Vector2.ONE * 1.5
		var m := ShaderMaterial.new()
		m.shader = load("res://dialogue/dot.gdshader")
		m.set_shader_parameter("tint", tint)
		m.set_shader_parameter("grain", load("res://environment/paint/paper_grain.png"))
		q.material = m
		var mi := MeshInstance3D.new()
		mi.mesh = q
		_body = mi
	add_child(_body)
	_call = Label3D.new()
	_call.font = SpeechBox.FONT
	_call.font_size = 96
	_call.pixel_size = 0.0065
	_call.outline_size = 34
	_call.modulate = tint.darkened(0.15)
	_call.outline_modulate = SpeechBox.PAPER
	_call.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_call.no_depth_test = true
	_call.position.y = 2.1
	add_child(_call)

func near() -> bool:
	return Vector2(mage.global_position.x - global_position.x, mage.global_position.z - global_position.z).length() < 4.2

## Can you talk to them right now?
func ready_to_talk() -> bool:
	return near() and not box.open and stage != "leading"

func talk() -> void:
	var lines: Array = info[stage]
	var from := stage
	box.say(str(info["name"]), Color(str(info["colour"])), lines, 1.25)
	mage.can_move = false
	cam.talk_to = self
	_talking = true
	await box.finished
	_talking = false
	mage.can_move = true
	cam.talk_to = null
	if from == "meet":
		stage = "leading"
	elif from == "arrive":
		stage = "working"
	_said_working = true

func _process(delta: float) -> void:
	_t += delta
	var flat := Vector2(global_position.x, global_position.z)
	var them := Vector2(mage.global_position.x, mage.global_position.z)
	var done: Vector2i = painter.progress(str(info["landmark"]))
	if done.y > 0 and done.x == done.y and stage != "done" and not box.open:
		stage = "done"                                  # woke it, with or without being asked
		_said_working = false
	if stage == "working" and _said_working and done.x > 0:
		_said_working = false                           # something new to say
	var goal := flat
	if box.open:
		if _talking and flat.distance_to(them) > 0.1:      # face each other
			mage.rotation.y = lerp_angle(mage.rotation.y, atan2(flat.x - them.x, flat.y - them.y), 1.0 - exp(-delta * 8.0))
	elif stage in ["meet", "arrive"] and flat.distance_to(them) < 16.0 and flat.distance_to(them) > 3.0:
		goal = them                                     # here they come
	elif stage == "leading":
		while _step < trail.size() - 1 and flat.distance_to(trail[_step]) < 1.2:
			_step += 1
		if flat.distance_to(them) < 9.0:                # stay a little ahead, wait if you fall behind
			goal = trail[_step]
		if _step >= trail.size() - 1 and flat.distance_to(trail[-1]) < 1.3:
			stage = "arrive"
	elif stage == "done" and flat.distance_to(them) > 3.0 and flat.distance_to(them) < 30.0:
		goal = them
	var way := goal - flat
	_pace = lerpf(_pace, 6.4 if way.length() > 0.6 else 0.0, 1.0 - exp(-delta * 7.0))
	if way.length() > 0.05:
		flat += way.normalized() * minf(_pace * delta, way.length())
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(flat.x, global_position.y + 4.0, flat.y), Vector3(flat.x, global_position.y - 12.0, flat.y), 1))
	var floor_y: float = hit["position"].y if not hit.is_empty() else global_position.y
	global_position = Vector3(flat.x, lerpf(global_position.y, floor_y, 1.0 - exp(-delta * 12.0)), flat.y)
	# hop when running, tremble when panicking, bounce for joy
	var hop := absf(sin(_t * 9.0)) * 0.42 * clampf(_pace / 5.0, 0.0, 1.0)
	if stage == "done":
		hop = maxf(hop, absf(sin(_t * 6.5)) * 0.6)
	var shake := sin(_t * 38.0) * 0.035 if stage == "meet" and not box.open else 0.0
	_body.position = Vector3(shake, 0.80 + hop, 0)
	var squash := 1.0 - 0.12 * (1.0 - clampf(hop / 0.2, 0.0, 1.0)) * clampf(_pace / 5.0, 0.0, 1.0)
	_body.scale = Vector3(2.0 - squash, squash, 1.0)
	var word := ""
	if not box.open:
		if ready_to_talk() and not (_said_working and stage in ["working", "done"]):
			word = "E"
		elif stage == "meet":
			word = str(info["shout"])
		elif stage == "leading":
			word = "this way!" if flat.distance_to(them) > 6.0 else ""
	_call.text = word
	_call.position.y = 1.95 + hop + 0.08 * sin(_t * 5.0)
