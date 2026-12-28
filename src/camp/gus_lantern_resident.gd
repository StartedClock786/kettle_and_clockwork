class_name GusLanternResident
extends CampResident
## Gus's lantern (Slice 4 plan section 4.3), after *Light Tax*, at night: a
## flare-lit lantern hung on the Gunsmith's stall. Gus says, once per visit,
## "Still my pistol, though."


func body_spot() -> Vector2:
	return PersonBody.NOWHERE


func _init() -> void:
	resident_id = &"gus_lantern"
	line = "Still my pistol, though."
	line_radius = 140.0


func _draw() -> void:
	if not present:
		return
	draw_circle(Vector2.ZERO, 40.0, Color(1.0, 0.55, 0.2, 0.18))
	draw_rect(Rect2(-6, -10, 12, 16), Color(0.25, 0.22, 0.2))
	draw_rect(Rect2(-4, -7, 8, 10), Color(1.0, 0.6, 0.25))
