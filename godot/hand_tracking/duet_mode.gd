extends Node
## Decides which landmark you're at, what to tell the players, and what waking a section does to the city.

@export var painter: Node
@export var mage: Node3D
const LANDMARKS := {"the Portico": [Vector3(-85.5, 0, -27), 0, 62.0]}      ## name -> [where, district, how near counts as being there]
var places := LANDMARKS.duplicate()
var hint := ""
var progress_text := ""
var _life: ColourLife

func _ready() -> void:
	_life = get_tree().get_first_node_in_group("colour_life")
	painter.section_woke.connect(_on_woke)
	painter.brushed.connect(_on_brushed)
	var file := FileAccess.get_file_as_string("res://environment/wells.json")
	for w: Dictionary in JSON.parse_string(file):
		var at := Vector3(w["p"][0], w["p"][1], w["p"][2])
		places["the %s well" % str(w["name"]).trim_prefix("the ")] = [at, int(w["region"]), 13.0, float(w["flood"])]

func _process(_delta: float) -> void:
	var here := ""
	var best := 1e9
	for n in places:
		var d: float = mage.global_position.distance_to(places[n][0])
		if d < places[n][2] and d < best:
			best = d
			here = n
	progress_text = ""
	hint = ""
	if here == "":
		return
	var done: Vector2i = painter.progress(here)
	if done.y == 0:
		return
	if done.x == done.y:
		progress_text = "%s is awake" % _cap(here)
		return
	progress_text = "%s, %d of %d awake" % [_cap(here), done.x, done.y] if done.y > 1 else _cap(here)
	hint = "Pinch and drag to paint it. It takes both of your colours to wake it"

## Every stroke lets a little colour back into the grass around it.
func _on_brushed(landmark: String, at: Vector3, share: float) -> void:
	if _life and places.has(landmark):
		var big: bool = landmark == "the Portico"
		_life.flood(Vector3(at.x, 0, at.z), lerpf(7.0, 24.0, share) if big else lerpf(4.0, 9.0, share), 0 if big else places[landmark][1], 2.5)

func _on_woke(landmark: String, awake: int, total: int, at: Vector3) -> void:
	if _life == null or not places.has(landmark):
		return
	var p: Array = places[landmark]
	if landmark == "the Portico":                     # each section pushes the colour further out
		_life.flood(Vector3(p[0].x, 0, p[0].z), lerpf(26.0, 150.0, float(awake) / total), 0, 5.0)
	else:
		_life.flood(at, p[3], p[1], 7.0)
	var share := 0.0
	for n in places:
		var d: Vector2i = painter.progress(n)
		share += float(d.x) / maxf(1.0, d.y)
	_life.set_whole(share / places.size())

func _cap(s: String) -> String:
	return s.substr(0, 1).to_upper() + s.substr(1)
