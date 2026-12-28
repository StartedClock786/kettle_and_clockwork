class_name AmeInternResident
extends CampResident
## AME-1 as the Reaper's intern (Slice 4 plan section 4.3), after *Death and
## Taxes* with the intern choice, by day: once per camp visit it follows the
## Reaper's box (a coffin-shaped file box on runners) across camp, then both
## go off-screen for the rest of the visit.

## Where the box starts and ends, from this node.
@export var from_offset: Vector2 = Vector2(-700, 0)
@export var to_offset: Vector2 = Vector2(700, 0)
@export var walk_speed: float = 70.0
## AME-1 trails the box by this much.
@export var trail: float = 48.0

## The box's position, from this node.
var box_pos: Vector2
## True once the walk is over for this visit.
var gone: bool = false


func body_spot() -> Vector2:
	return PersonBody.NOWHERE


func _init() -> void:
	resident_id = &"ame1_intern"
	line = ""
	body_color = Color(0.3, 0.3, 0.34)


func _ready() -> void:
	box_pos = from_offset
	super._ready()


func ame_pos() -> Vector2:
	return box_pos - Vector2(trail, 0)


func _tick(delta: float) -> void:
	if gone:
		return
	box_pos = box_pos.move_toward(to_offset, walk_speed * delta)
	if box_pos.is_equal_approx(to_offset):
		gone = true
	queue_redraw()


func _draw() -> void:
	if not present or gone:
		return
	draw_rect(Rect2(box_pos + Vector2(-16, -14), Vector2(32, 18)), Color(0.25, 0.18, 0.12))
	draw_line(box_pos + Vector2(-18, 6), box_pos + Vector2(18, 6), Color(0.6, 0.6, 0.6), 2.0)
	var a: Vector2 = ame_pos()
	draw_rect(Rect2(a + Vector2(-10, -30), Vector2(20, 30)), body_color)
	draw_circle(a + Vector2(0, -36), 7.0, Color(0.75, 0.7, 0.4))
	draw_line(a + Vector2(10, -30), a + Vector2(24, -46), Color(0.7, 0.7, 0.75), 2.0)
