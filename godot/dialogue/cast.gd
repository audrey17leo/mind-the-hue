extends Node
## Reads characters.json and puts everyone in the world. To change what someone says, edit that file: no code needed.

@export var mage: Node3D
@export var painter: Node
@export var camera_pivot: Node3D
var box: SpeechBox

func _ready() -> void:
	box = SpeechBox.new()
	add_child(box)
	var trails: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://dialogue/trails.json"))
	for c: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://dialogue/characters.json")):
		var t := Talker.new()
		t.info = c
		t.mage = mage
		t.painter = painter
		t.box = box
		t.cam = camera_pivot
		for p in trails.get(c["name"], [c["waits_at"]]):
			t.trail.append(Vector2(p[0], p[1]))
		t.position = Vector3(c["starts_at"][0], 0.5, c["starts_at"][1])
		add_child(t)

## E, or a click or pinch on them, starts talking.
func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and not event.is_echo() and event.physical_keycode == KEY_E:
		for t: Talker in get_tree().get_nodes_in_group("talkers"):
			if t.ready_to_talk():
				t.talk()
				get_viewport().set_input_as_handled()
				return

func _physics_process(_delta: float) -> void:
	painter.asleep = box.open
	if box.open:
		return
	for p in HandTracking.hands:
		var h: Dictionary = HandTracking.hands[p]
		if not h["visible"] or not h["down"] or h["busy"]:
			continue
		for t: Talker in get_tree().get_nodes_in_group("talkers"):
			var cam := get_viewport().get_camera_3d()
			var mid := t.global_position + Vector3.UP * 0.8
			if t.ready_to_talk() and not cam.is_position_behind(mid) and cam.unproject_position(mid).distance_to(h["pos"]) < 70.0 * get_viewport().get_visible_rect().size.y / 648.0:
				h["busy"] = true
				t.talk()
				return
