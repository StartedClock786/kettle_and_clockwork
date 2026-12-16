class_name IvyResident
extends CampResident
## Ivy at camp after *Collateral* (Slice 4 plan section 4.3): by the fire
## with her ledger ("Owed: nothing."). Now and then, while a player is close,
## she stamps that hero's boots PAID and laughs. She turns down bread (her
## line when the party has the bread gag; the line is hers alone for now).

const STAMP_TEXT: String = "PAID"
const LAUGH: String = "Ha! Paid in full."
## Seconds between her stamps while a player is close.
@export var stamp_interval: float = 20.0
@export var stamp_radius: float = 160.0

var _since_stamp: float = 0.0
## The last PAID stamp (tests).
var last_stamp: WorldStamp = null


func _init() -> void:
	resident_id = &"ivy"
	line = "Owed: nothing."
	body_color = Color(0.55, 0.42, 0.6)


func _tick(delta: float) -> void:
	var p: Player = nearest_player(stamp_radius)
	if p == null:
		return
	_since_stamp += delta
	if _since_stamp >= stamp_interval:
		_since_stamp = 0.0
		last_stamp = stamp(STAMP_TEXT, p.global_position + Vector2(0, 8))
		say(LAUGH)


func _draw() -> void:
	super._draw()
	if present:
		# Her ledger.
		draw_rect(Rect2(10, -14, 12, 10), Color(0.45, 0.2, 0.15))
