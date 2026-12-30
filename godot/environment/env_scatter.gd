extends Node3D
## Puts the environment on the island: every tree, plant and prop listed in scatter.json.
## Each kind of asset becomes one MultiMesh, so thousands of pieces cost about as much as a few dozen.
## An asset whose .glb is missing is skipped with a warning, so the world still runs while assets are being made.

@export_file("*.json") var plan := "res://environment/scatter.json"
@export_dir var asset_dir := "res://environment/assets"
@export var square := 45.0                  ## metres; each square of the map is drawn or skipped as one
@export var no_shadow: PackedStringArray = ["petals", "leaves"]

const MIDDLE := ["bush", "shrub", "fan", "mound", "rock", "boulder", "bench", "reeds"]
const SMALL := ["grass", "tuft", "bloom", "flowers", "tulips", "petals", "leaves", "mushrooms"]


func _ready() -> void:
	var text := FileAccess.get_file_as_string(plan)
	if text == "":
		push_warning("Mind the Hue: no scatter plan at %s" % plan)
		return
	var data = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		push_warning("Mind the Hue: could not read %s" % plan)
		return
	var groups := {}
	for item in data["items"]:
		var key: String = item["a"]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(item)
	var placed := 0
	for key in groups:
		placed += _place(key, groups[key])
	print("Mind the Hue: placed %d environment pieces" % placed)


func _place(asset: String, items: Array) -> int:
	var looks: Array[Mesh] = []                      # the asset, plus its _b and _c versions if there are any
	for path in ["%s/%s.glb" % [asset_dir, asset], "%s/%s_b.glb" % [asset_dir, asset], "%s/%s_c.glb" % [asset_dir, asset]]:
		var mesh := _mesh_from(path)
		if mesh:
			looks.append(mesh)
	if looks.is_empty():
		push_warning("Mind the Hue: missing asset %s" % asset)
		return 0
	# split into squares of the map, so anything off screen is skipped
	var squares := {}
	for i in items.size():
		var p: Array = items[i]["p"]
		var key := Vector3i(floori(p[0] / square), floori(p[2] / square), i % looks.size())
		if not squares.has(key):
			squares[key] = []
		squares[key].append(items[i])
	var kind := asset.get_slice("_", asset.get_slice_count("_") - 1)
	var casts := not no_shadow.has(kind)
	for key: Vector3i in squares:
		var list: Array = squares[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = looks[key.z]
		mm.instance_count = list.size()
		var middle := Vector3((key.x + 0.5) * square, 0, (key.y + 0.5) * square)
		for i in list.size():
			var it: Dictionary = list[i]
			var p: Array = it["p"]
			var s := float(it.get("s", 1.0))
			var turn := Basis(Vector3.UP, float(it.get("r", 0.0))).scaled(Vector3(s, s, s))
			mm.set_instance_transform(i, Transform3D(turn, Vector3(p[0], p[1], p[2]) - middle))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.position = middle
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casts else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var see := 62.0 if SMALL.has(kind) else 88.0 if MIDDLE.has(kind) else 135.0      # things fade in as you walk up to them
		mmi.set_instance_shader_parameter("sight", see)
		mmi.visibility_range_end = see + square * 0.75
		add_child(mmi)
	return items.size()


func _mesh_from(path: String) -> Mesh:
	if not ResourceLoader.exists(path):
		return null
	var root := (load(path) as PackedScene).instantiate()
	var found := root.find_children("*", "MeshInstance3D", true, false)
	var mesh: Mesh = (found[0] as MeshInstance3D).mesh if not found.is_empty() else null
	root.free()
	if mesh:
		PaintLibrary.dress(mesh)
	return mesh
