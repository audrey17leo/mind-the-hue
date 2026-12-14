extends Node
## Makes every mesh inside `target` paintable, e.g. a whole imported building.
## The watercolour sheets are projected from three sides at a size picked by material name,
## so they sit straight and even on every wall, column and step.

const PAINTABLE := preload("res://hand_tracking/watercolour_paintable.gd")

@export var target: Node3D
@export var texels_per_metre := 48.0
@export var triplanar_by_material := {
	"Stone": 0.2, "StoneWing": 0.17, "Blocks": 0.4, "Paving": 0.34,
	"Grass": 0.2, "Leaves": 0.5, "Lead": 0.3, "Bark": 1.0, "Banner": 0.1, "Feather": 1.5,
	"StoneBlock": -1.0, "Grout": 0.3,
	"PigeonPainted": 0.0,
}

func _ready() -> void:
	_apply.call_deferred()

func _apply() -> void:
	if target == null:
		return
	var count := 0
	for n in target.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.get_script() != null:
			continue
		mi.set_script(PAINTABLE)
		mi.set("texels_per_metre", texels_per_metre)
		mi.set("triplanar_by_material", triplanar_by_material)
		mi.call("setup")
		count += 1
	print("Mind the Hue: %d paintable parts ready" % count)
