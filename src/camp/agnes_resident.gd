class_name AgnesResident
extends CampResident
## Agnes Tenon at camp after *Structurally Unsound* (Slice 4.5 plan section
## 4.4 and chunk 6): the Camp Builder. She works behind the door she brought
## ([AgnesDoor]), so the party has to knock. Idle gag: she straightens things
## that were already straight.

const STRAIGHTEN_EVERY: float = 6.0
const STRAIGHTEN_TIME: float = 1.0
## Where she stands, behind her door.
const BODY_AT := Vector2(28, -12)

var door: AgnesDoor
var _t: float = 0.0


func body_spot() -> Vector2:
	return BODY_AT


func _init() -> void:
	resident_id = StructurallyUnsound.AGNES


func _ready() -> void:
	super._ready()
	door = AgnesDoor.new()
	door.name = "AgnesDoor"
	add_child(door)


func _tick(delta: float) -> void:
	_t = fmod(_t + delta, STRAIGHTEN_EVERY)
	queue_redraw()


func _draw() -> void:
	# Behind the door: Agnes and a shelf she keeps levelling.
	var busy: bool = _t > STRAIGHTEN_EVERY - STRAIGHTEN_TIME
	Agnes.draw_figure(self, BODY_AT + Vector2(6.0 if busy else 0.0, 0))
	draw_rect(Rect2(44, -42, 40, 5), Color(0.55, 0.42, 0.27))
	draw_rect(Rect2(54, -50, 18, 7), Color(0.75, 0.3, 0.2))
