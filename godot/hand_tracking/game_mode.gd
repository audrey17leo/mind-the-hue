extends Node
## Two players, one mage. The pilot flies her (WASD) and turns the view (pinch and drag).
## The painter colours whatever she is close to. Tab, or the Swap button, trades roles,
## and you have to: a part only wakes up once you have BOTH painted it.

@export var painter: Node                ## part_painter.gd
@export var mage: Node3D
@export var landmark := "the Portico"

var hint := ""
var progress_text := ""


func _process(_delta: float) -> void:
	var p: int = HandTracking.painter_player
	var pilot := 3 - p
	var prog: Vector2i = painter.call("progress", landmark) if painter else Vector2i.ZERO
	if prog.y > 0 and prog.x == prog.y:
		progress_text = "%s is back in colour!" % _cap(landmark)
	else:
		progress_text = "%s  %d of %d parts awake. A part wakes once you've both painted it" % [_cap(landmark), prog.x, prog.y]

	var part = painter.get("hover_part") if painter else null
	if painter and painter.get("hover_reason") == "far":
		hint = "Too far to reach. Player %d, fly closer" % pilot
	elif part != null:
		hint = "Player %d, pinch to paint the %s in %s" % [p, _part_name(part), painter.get("current_colour_name")]
	else:
		hint = "Player %d flies with WASD and turns the view. Player %d paints. Tab to swap" % [pilot, p]


func _part_name(part: Node) -> String:
	return str(part.get_meta("part", "part")).capitalize().to_lower()


func _cap(s: String) -> String:
	return s.substr(0, 1).to_upper() + s.substr(1)
