class_name GaolCellDecor
extends Node2D
## The Vampire's cell in the Water Gaol, kept impeccably (Vampire Rescue Quest
## doc 4.7): a folded cravat on a nail, a calendar with a few dozen days
## crossed off and then nothing, and a little shelf of empty teacups, all
## neatly lined up. Cosmetic. It stays after the rescue (section 5: the
## calendar stays on the wall); his table and teacup go with him
## ([CellVampire]).

const CROSSED_DAYS: int = 37


func _ready() -> void:
	z_index = -1
	queue_redraw()


func _draw() -> void:
	# Damp stone back wall.
	draw_rect(Rect2(-200, -40, 400, 90), Color(0.3, 0.32, 0.34))
	# The calendar: a few dozen days crossed off, then nothing.
	draw_rect(Rect2(-170, -30, 84, 64), Color(0.92, 0.9, 0.82))
	for i: int in 42:
		var at := Vector2(-166 + 12 * (i % 7), -18 + 8 * (i / 7))
		if i < CROSSED_DAYS:
			draw_line(at, at + Vector2(8, 6), Color(0.6, 0.1, 0.1), 1.0)
		else:
			draw_rect(Rect2(at, Vector2(8, 6)), Color(0.7, 0.68, 0.6), false, 1.0)
	# The cravat, folded on a nail.
	draw_circle(Vector2(-40, -26), 2.0, Color(0.4, 0.4, 0.42))
	draw_colored_polygon(PackedVector2Array([Vector2(-50, -24), Vector2(-30, -24),
		Vector2(-36, 4), Vector2(-44, 4)]), Color(0.96, 0.96, 0.96))
	# The shelf of empty teacups.
	draw_rect(Rect2(60, -6, 120, 6), Color(0.42, 0.3, 0.18))
	for i: int in 6:
		draw_rect(Rect2(66 + 19 * i, -16, 10, 10), Color(0.95, 0.95, 0.95))
