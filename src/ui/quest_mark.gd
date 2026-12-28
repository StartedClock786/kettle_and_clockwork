class_name QuestMark
extends Node2D
## The brass "?" bobbing over someone who has a quest you can start now
## (Slice 5.5 plan section 2 row 17). In the world, never on the map: you
## still have to find them. [Talkable] shows and hides it
## ([method Talkable.update_quest_mark]); [method QuestRules.offers] decides.

## Its middle over the feet of a figure without art: above the prompt.
const HEIGHT: float = 58.0
## Its middle over the drawn head of a figure with art: above the prompt.
const HEAD_GAP: float = 36.0
const TEXT: String = "?"
const FONT_SIZE: int = 24
const COLOR := Color(0.96, 0.76, 0.28)
const COLOR_EDGE := Color(0.16, 0.1, 0.05)
const BOB: float = 2.5
const BOB_TIME: float = 1.6

## Its middle at rest, over the feet.
var height: float = HEIGHT
var _time: float = 0.0


func _ready() -> void:
	if name == "" or name.begins_with("@"):
		name = "QuestMark"
	position.y = -height
	z_index = 22
	z_as_relative = false
	hide()


func _process(delta: float) -> void:
	if not visible:
		return
	_time = fmod(_time + delta, BOB_TIME)
	position.y = -height + sin(_time / BOB_TIME * TAU) * BOB


func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	var wide: float = font.get_string_size(TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var at := Vector2(-wide * 0.5, FONT_SIZE * 0.36)
	draw_string_outline(font, at, TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, 8, COLOR_EDGE)
	draw_string(font, at, TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, COLOR)
