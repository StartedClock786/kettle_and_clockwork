class_name MortimerResident
extends CampResident
## Mortimer at camp after *The Skeleton in the Closet* (Slice 4 plan section
## 4.3): he visits at dinner time (night) and says, once per visit,
## "Finally, someone answers the bell."


func _init() -> void:
	resident_id = &"mortimer"
	line = "Finally, someone answers the bell."
	body_color = Color(0.92, 0.9, 0.84)


func _draw() -> void:
	if not present:
		return
	# Placeholder: a skeleton in a cravat.
	draw_colored_polygon(Talkable._ellipse(Vector2(0, 2), Vector2(10, 4)), Color(0, 0, 0, 0.3))
	draw_rect(Rect2(-6, -22, 12, 22), body_color)
	draw_circle(Vector2(0, -30), 8.0, body_color)
	draw_rect(Rect2(-5, -22, 10, 4), Color(0.6, 0.1, 0.2))
