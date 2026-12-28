extends Node3D
## Paints the island: one ground wash for all the land, inky water for the sea and the Thames.

func _ready() -> void:
	var tex := func(path: String) -> Texture2D: return load("res://environment/" + path)
	var ground := ShaderMaterial.new()
	ground.shader = preload("res://environment/ground.gdshader")
	ground.set_shader_parameter("seasons", tex.call("textures/map_seasons.png"))
	ground.set_shader_parameter("paths", tex.call("textures/map_paths.png"))
	ground.set_shader_parameter("brush", tex.call("brush.png"))
	for s in ["winter", "summer", "spring", "autumn", "path"]:
		ground.set_shader_parameter(s, tex.call("paint/ground_%s.png" % s))
	ground.set_shader_parameter("stone", tex.call("paint/stone.png"))
	var water := ShaderMaterial.new()
	water.shader = preload("res://environment/water.gdshader")
	water.set_shader_parameter("paint", tex.call("paint/water.png"))
	water.set_shader_parameter("brush", tex.call("brush.png"))
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.name.begins_with("Paths") or mi.name.begins_with("HubPlaza"):
			mi.visible = false                    # the ground wash paints these now
		elif mi.name.begins_with("Sea"):
			mi.material_override = water
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			mi.material_override = ground
