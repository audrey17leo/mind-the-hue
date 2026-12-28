extends Node3D
## Put this on any asset from res://environment/assets to give it its paint and make it solid.

@export var solid := true

func _ready() -> void:
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		PaintLibrary.dress(mi.mesh)
		if solid:
			mi.create_trimesh_collision()
