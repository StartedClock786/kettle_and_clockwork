class_name WorldStamp
extends Node2D
## A rubber stamp that slams onto a spot in the world, stays a moment and
## goes: the first-poop "OVER QUOTA" (Slice 2 plan section 4.4), and the
## challenge "APPROVED" / "VOID" stamps of chunk 7.
##
## It starts at [constant SLAM_SCALE] times its size and slams down to full
## size over [constant SLAM_TIME], then holds until [member duration] is up
## and frees itself. Time is injected through [method step];
## [member auto_step] lets play feed it from [method Node._process].

## Emitted when the stamp's time is up, just before it frees itself.
signal finished(stamp: WorldStamp)

const SLAM_TIME: float = 0.15
const SLAM_SCALE: float = 2.2
const FONT_SIZE: int = 18
const PADDING := Vector2(8, 4)
const ROTATION_DEG: float = -8.0

const OVER_QUOTA: String = "OVER QUOTA"
const COLOR_RED := Color(0.85, 0.12, 0.1)
const COLOR_GREEN := Color(0.15, 0.6, 0.2)

var text: String = ""
var color: Color = COLOR_RED
## Seconds the stamp stays on screen, slam included.
var duration: float = 1.2
## Seconds since it slammed.
var age: float = 0.0
var done: bool = false
## False lets a test drive [method step] alone.
var auto_step: bool = true


## A stamp reading [param p_text] at [param at] (global). Add it to the tree
## afterwards.
static func create(p_text: String, at: Vector2, p_duration: float,
		p_color: Color = COLOR_RED) -> WorldStamp:
	var s := WorldStamp.new()
	s.text = p_text
	s.duration = p_duration
	s.color = p_color
	s.position = at
	s.name = "Stamp"
	return s


func _ready() -> void:
	add_to_group(&"world_stamps")
	z_index = 30
	z_as_relative = false
	rotation = deg_to_rad(ROTATION_DEG)
	_apply_scale()


## The stamp's size factor now: [constant SLAM_SCALE] at the start, 1.0 once
## it has landed.
func slam_scale() -> float:
	if age >= SLAM_TIME:
		return 1.0
	return lerpf(SLAM_SCALE, 1.0, age / SLAM_TIME)


func has_landed() -> bool:
	return age >= SLAM_TIME


func step(delta: float) -> void:
	if done:
		return
	age += delta
	if age >= duration - 1e-9:
		done = true
		finished.emit(self)
		if is_inside_tree():
			get_parent().remove_child(self)
		queue_free()
		return
	_apply_scale()


func _process(delta: float) -> void:
	if auto_step:
		step(delta)


func _apply_scale() -> void:
	scale = Vector2.ONE * slam_scale()


func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	var size: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE)
	var box := Rect2(-size * 0.5 - PADDING, size + PADDING * 2.0)
	draw_rect(box, color, false, 3.0)
	draw_rect(box.grow(-4.0), color, false, 1.0)
	draw_string(font, Vector2(-size.x * 0.5, font.get_ascent(FONT_SIZE) - size.y * 0.5), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, color)
