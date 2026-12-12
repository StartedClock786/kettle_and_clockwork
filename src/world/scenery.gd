class_name Scenery
extends Node2D
## Cosmetic greybox scenery drawn under everything (Slice 3 plan chunk 16):
## the Citadel's Grand Stair and landings, its river, canals and falls, the
## Tally's chains and the retaining walls' parallax bands. Plain coloured
## rects and lines from data; no collision, no logic.

## Filled rects and their colours (same length).
@export var rects: Array[Rect2] = []
@export var rect_colors: PackedColorArray = PackedColorArray()
## Polylines, their colours and widths (same length).
@export var lines: Array[PackedVector2Array] = []
@export var line_colors: PackedColorArray = PackedColorArray()
@export var line_widths: PackedFloat32Array = PackedFloat32Array()


func _ready() -> void:
	z_index = -1
	queue_redraw()


func _draw() -> void:
	for i: int in rects.size():
		draw_rect(rects[i], rect_colors[i] if i < rect_colors.size() else Color.WHITE)
	for i: int in lines.size():
		if lines[i].size() < 2:
			continue
		draw_polyline(lines[i], line_colors[i] if i < line_colors.size() else Color.WHITE,
			line_widths[i] if i < line_widths.size() else 4.0)
