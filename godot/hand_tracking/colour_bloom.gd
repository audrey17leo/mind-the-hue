extends Node
## Colour coming back to grey London.
## Every brush dab feeds a bloom at that spot in the world. Keep painting there and the bloom spreads
## outward like wet watercolour, bringing back the real colour of everything it reaches: the ground,
## the steps, the columns, the pigeons. Each paintable shader reads the blooms and reveals its own colour.

const MAX_BLOOMS := 48                     ## must match watercolour_paint.gdshader

@export var grow_per_dab := 0.03            ## metres of reach each dab adds to its bloom
@export var max_radius := 8.0               ## the furthest one bloom can spread
@export var spread_speed := 0.7             ## metres per second the colour creeps outward
@export var merge_distance := 1.2           ## dabs this close to a bloom feed it instead of starting a new one

var _pos := PackedVector3Array()
var _radius := PackedFloat32Array()
var _target := PackedFloat32Array()
var _dirty := true


## Called by the painter for every dab that lands on something paintable.
func feed(world_pos: Vector3) -> void:
	var best := -1
	var best_d := INF
	for i in _pos.size():
		var d := _pos[i].distance_to(world_pos)
		if d < maxf(merge_distance, _radius[i] * 0.5) and d < best_d:
			best = i
			best_d = d
	if best == -1 and _pos.size() >= MAX_BLOOMS:
		for i in _pos.size():                  # full: feed the nearest one instead
			var d := _pos[i].distance_to(world_pos)
			if d < best_d:
				best = i
				best_d = d
	if best == -1:
		_pos.append(world_pos)
		_radius.append(0.0)
		_target.append(grow_per_dab)
	else:
		_target[best] = minf(max_radius, _target[best] + grow_per_dab)
	_dirty = true


func clear() -> void:
	_pos.clear()
	_radius.clear()
	_target.clear()
	_dirty = true


func _process(delta: float) -> void:
	for i in _radius.size():
		if _radius[i] < _target[i]:
			_radius[i] = minf(_target[i], _radius[i] + spread_speed * delta)
			_dirty = true
	if not _dirty:
		return
	_dirty = false
	var data := PackedVector4Array()
	data.resize(MAX_BLOOMS)
	for i in _pos.size():
		data[i] = Vector4(_pos[i].x, _pos[i].y, _pos[i].z, _radius[i])
	for node in get_tree().get_nodes_in_group("paintable"):
		var mi := node as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var sm := mi.get_surface_override_material(s) as ShaderMaterial
			if sm:
				sm.set_shader_parameter("blooms", data)
				sm.set_shader_parameter("bloom_count", _pos.size())
