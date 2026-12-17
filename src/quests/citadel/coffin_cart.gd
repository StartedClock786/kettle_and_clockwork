class_name CoffinCart
extends Node2D
## A coffin cart in the Impound Vault Yard (Slice 4 plan section 4.8 quest
## 5, *Death and Taxes*): a child of the yard's [PendingZone]. A pending
## enemy knocked within [member QuestMinigameTuning.coffin_cart_radius] of
## it is finished for good. Scenery otherwise (no collision, so a knocked
## body rolls in).


func _ready() -> void:
	z_index = -1
	add_to_group(&"coffin_carts")
	queue_redraw()


func _draw() -> void:
	# Placeholder: a flat cart with an open coffin on it and two wheels.
	var wood := Color(0.36, 0.24, 0.14)
	draw_rect(Rect2(-26, -8, 52, 14), wood)
	draw_colored_polygon(PackedVector2Array([Vector2(-20, -14), Vector2(18, -14),
		Vector2(22, -8), Vector2(18, -2), Vector2(-20, -2), Vector2(-24, -8)]),
		Color(0.22, 0.14, 0.08))
	draw_circle(Vector2(-16, 8), 5.0, Color(0.2, 0.2, 0.2))
	draw_circle(Vector2(16, 8), 5.0, Color(0.2, 0.2, 0.2))
	draw_string(ThemeDB.fallback_font, Vector2(-26, -18), "IN TRAY",
		HORIZONTAL_ALIGNMENT_CENTER, 52, 8, Color(0.95, 0.9, 0.75))
