class_name SpeechBubble
extends Node2D
## A hero's line in a world-space speech bubble above the player (Slice 2
## plan section 4.4: the kill-90 bark and the poop quips). One per player
## rig; a new line replaces the one showing. Being in the world, it shows in
## every view that sees the player (2P-readiness).
##
## Time is injected through [method step]; [member auto_step] lets play feed
## it from [method Node._process].

const OFFSET := Vector2(0, -54)
const FONT_SIZE: int = 11
const MAX_WIDTH: float = 200.0
const PADDING := Vector2(6, 4)
const COLOR_BACK := Color(1, 1, 1, 0.92)
const COLOR_EDGE := Color(0.15, 0.15, 0.15)
const COLOR_TEXT := Color(0.1, 0.1, 0.1)

## The line showing ("" when hidden).
var text: String = ""
## Seconds left on screen; 0 = hidden.
var remaining: float = 0.0
## False lets a test drive [method step] alone.
var auto_step: bool = true


func _ready() -> void:
	name = "SpeechBubble"
	position = OFFSET
	z_index = 20
	z_as_relative = false
	hide()


## Shows [param line] for [param seconds], replacing any line showing.
func say(line: String, seconds: float) -> void:
	if line == "" or seconds <= 0.0:
		return
	text = line
	remaining = seconds
	show()
	queue_redraw()


func is_showing() -> bool:
	return remaining > 0.0


## Hides the bubble at once.
func clear() -> void:
	text = ""
	remaining = 0.0
	hide()


func step(delta: float) -> void:
	if remaining <= 0.0:
		return
	remaining = maxf(remaining - delta, 0.0)
	if remaining <= 0.0:
		clear()


func _process(delta: float) -> void:
	if auto_step:
		step(delta)


func _draw() -> void:
	if text == "":
		return
	var font: Font = ThemeDB.fallback_font
	var size: Vector2 = font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER,
		MAX_WIDTH, FONT_SIZE)
	var box := Rect2(Vector2(-size.x * 0.5, -size.y) - PADDING, size + PADDING * 2.0)
	draw_rect(box, COLOR_BACK)
	draw_rect(box, COLOR_EDGE, false, 1.0)
	# The tail points down at the hero.
	var tip := Vector2(0, box.end.y + 6)
	draw_colored_polygon(PackedVector2Array([Vector2(-5, box.end.y), Vector2(5, box.end.y), tip]),
		COLOR_BACK)
	draw_multiline_string(font, Vector2(-size.x * 0.5, -size.y + font.get_ascent(FONT_SIZE)),
		text, HORIZONTAL_ALIGNMENT_CENTER, size.x, FONT_SIZE, -1, COLOR_TEXT)
