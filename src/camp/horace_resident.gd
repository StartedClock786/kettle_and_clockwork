class_name HoraceResident
extends CampResident
## Horace at camp after *Over Quota* (Slice 4 plan section 4.3): in a mud
## wallow by the fire. Whenever [member SaveData.poops_dropped] grows (a poop
## dropped in any region) he gives a faint "DING" and a smile.
##
## He keeps the count he last saw for the whole session
## ([member seen_poops], a static), so a poop dropped while the party is
## away DINGs once when they come back to camp; the first camp visit of a
## session only notes the count.

const DING: String = "DING"
const SMILE_TIME: float = 2.0

## The poop count Horace last saw this session (-1: not yet).
static var seen_poops: int = -1

var smile_left: float = 0.0
## How many DINGs on this visit (tests).
var dings: int = 0


func _init() -> void:
	resident_id = &"horace"
	line = ""
	body_color = Color(0.92, 0.66, 0.68)


func _ready() -> void:
	super._ready()
	var data: SaveData = save_data()
	if seen_poops < 0 and data != null:
		seen_poops = data.poops_dropped


func is_smiling() -> bool:
	return smile_left > 0.0


func _tick(delta: float) -> void:
	smile_left = maxf(smile_left - delta, 0.0)
	var data: SaveData = save_data()
	if data == null:
		return
	if data.poops_dropped > seen_poops:
		seen_poops = data.poops_dropped
		dings += 1
		smile_left = SMILE_TIME
		stamp(DING, global_position + Vector2(0, -48), WorldStamp.COLOR_GREEN)
		queue_redraw()


func _draw() -> void:
	if not present:
		return
	draw_colored_polygon(Talkable._ellipse(Vector2(0, 4), Vector2(30, 12)), Color(0.4, 0.28, 0.15))
	draw_circle(Vector2(0, -4), 12.0, body_color)
	draw_circle(Vector2(10, -6), 5.0, body_color.darkened(0.1))
	if is_smiling():
		draw_arc(Vector2(0, -2), 5.0, 0.2, PI - 0.2, 8, Color(0.3, 0.1, 0.1), 1.5)
