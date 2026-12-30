extends Node
## Makes every mesh inside `target` paintable, e.g. a whole imported building.
## Parts whose names start with one of `canvas_names` are the canvas the players colour;
## everything else (paving, steps, lawns, lamps) keeps its own colour and stays solid underfoot.
## Leave `canvas_names` empty to make every part a canvas.

const PAINTABLE := preload("res://hand_tracking/watercolour_paintable.gd")

@export var target: Node3D
@export var landmark_name := ""          ## what the game calls this, e.g. "the Portico"; defaults to the target's name
@export var canvas_names: PackedStringArray = []
@export var leave_out: PackedStringArray = []      ## parts of the model to drop, by the start of their name
@export var natural_materials: Array = ["Glass", "Iron", "Bark"]
@export var texels_per_metre := 48.0
@export var triplanar_by_material := {
	"Stone": 0.2, "StoneWing": 0.17, "Blocks": 0.4, "Paving": 0.34,
	"Grass": 0.07, "Leaves": 0.5, "Lead": 0.3, "Bark": 1.0, "Banner": 0.1, "Feather": 1.5,
	"StoneBlock": -1.0, "Grout": 0.3,
	"PigeonPainted": 0.0,
}
@export var finish_by_material := {
	"Stone": 1, "PorticoWall/Stone": 2, "StoneWing": 2, "Blocks": 3, "StoneBlock": 4, "Lead": 1, "Glass": 7, "Leaves": 6, "Grass": 6,
	"Grout": 0, "StepsCore/Grout": 5,
}
@export var texture_by_material := {"Leaves": "res://environment/paint/leaf_deep.png", "Grass": "res://environment/paint/ground_summer.jpg"}

func _ready() -> void:
	_apply.call_deferred()

func _apply() -> void:
	if target == null:
		return
	var count := 0
	var canvases := 0
	for n in target.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.get_script() != null:
			continue
		var part := _part_name(mi)
		var skip := false
		for c in leave_out:
			skip = skip or part.begins_with(c)
		if skip:
			mi.queue_free()
			continue
		var is_canvas := canvas_names.is_empty()
		for c in canvas_names:
			if part.begins_with(c):
				is_canvas = true
		mi.set_script(PAINTABLE)
		mi.set("texels_per_metre", texels_per_metre)
		mi.set("triplanar_by_material", triplanar_by_material)
		mi.set("canvas", is_canvas)
		mi.set("finish_by_material", finish_by_material)
		mi.set("texture_by_material", texture_by_material)
		mi.set("part", part)
		mi.set("natural_materials", natural_materials)
		mi.call("setup")
		mi.set_meta("landmark", landmark_name if landmark_name != "" else String(target.name))
		mi.set_meta("part", part)
		count += 1
		if is_canvas:
			canvases += 1
	print("Mind the Hue: %d parts ready, %d of them to paint" % [count, canvases])


## glTF import sometimes wraps a mesh in a node of the same name; use whichever name says what the part is
func _part_name(mi: MeshInstance3D) -> String:
	var n := String(mi.name)
	if n.begins_with("Mesh") or n.is_valid_int():
		var parent := mi.get_parent()
		if parent and parent != target:
			n = String(parent.name)
	return n
