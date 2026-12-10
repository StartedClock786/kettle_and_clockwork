class_name TalkBubble
extends Node2D
## The small "…" bubble over a speaker's head while their line shows in the
## dialogue box (Slice 3 plan section 4.7), so you can see who is talking.
## In the world, so every view that sees the speaker shows it.

const OFFSET := Vector2(0, -46)
const TEXT: String = "…"
const SIZE := Vector2(26, 16)
const COLOR_BACK := Color(1, 1, 1, 0.95)
const COLOR_EDGE := Color(0.15, 0.15, 0.15)
const COLOR_TEXT := Color(0.1, 0.1, 0.1)


func _ready() -> void:
	if name == "" or name.begins_with("@"):
		name = "TalkBubble"
	position = OFFSET
	z_index = 21
	z_as_relative = false
	hide()


func is_showing() -> bool:
	return visible


func _draw() -> void:
	var box := Rect2(-SIZE * 0.5, SIZE)
	draw_rect(box, COLOR_BACK)
	draw_rect(box, COLOR_EDGE, false, 1.0)
	draw_colored_polygon(PackedVector2Array([Vector2(-4, box.end.y), Vector2(4, box.end.y),
		Vector2(0, box.end.y + 5)]), COLOR_BACK)
	var font: Font = ThemeDB.fallback_font
	draw_string(font, Vector2(-SIZE.x * 0.5, 4), TEXT, HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, 14,
		COLOR_TEXT)
