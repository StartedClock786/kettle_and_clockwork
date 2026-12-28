class_name BellHammerResident
extends CampResident
## The Engineer's bell hammer (Slice 4 plan section 4.3), after *Overtime*:
## on the (absent) Engineer's workbench spot; it taps "BONG" on each phase
## change. [CampResidents] calls [method on_phase_changed].

const BONG: String = "BONG"

## How many BONGs on this visit (tests).
var bongs: int = 0


func body_spot() -> Vector2:
	return PersonBody.NOWHERE


func _init() -> void:
	resident_id = &"bell_hammer"
	line = ""


func on_phase_changed(_phase: StringName) -> void:
	if not present:
		return
	bongs += 1
	stamp(BONG, global_position + Vector2(0, -40), WorldStamp.COLOR_GREEN)


func _draw() -> void:
	if not present:
		return
	# The workbench and the little hammer on it.
	draw_rect(Rect2(-30, -12, 60, 14), Color(0.45, 0.32, 0.2))
	draw_line(Vector2(-6, -12), Vector2(10, -26), Color(0.4, 0.3, 0.2), 3.0)
	draw_rect(Rect2(6, -32, 12, 8), Color(0.7, 0.6, 0.3))
