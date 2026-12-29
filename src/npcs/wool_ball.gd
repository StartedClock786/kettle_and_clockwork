class_name WoolBall
extends Node2D
## The ball of wool a [StreetCat] plays with. It really rolls: it turns as far
## as it moves, and its thread lies on the ground from where it belongs to where
## it is, and winds up again on the way back. Looks only.

const ART: StringName = &"wool_ball"
## Half its width, world px (BALL in cat_art.py, 4 picture px to an art px).
const RADIUS: float = 7.5
const SHADOW := Color(0, 0, 0, 0.28)
const THREAD := Color(0.62, 0.31, 0.31)
const THREAD_EDGE := Color(0.24, 0.09, 0.1)
## This much of the thread is always loose, and it lies in waves this high.
const LOOSE: float = 13.0
const WAVE: float = 2.2

## Where it belongs, and the way its cat knocks it from there: 1 or -1.
var home: Vector2
var look: float = 1.0
var picture: ActorSprite


func _ready() -> void:
	picture = ActorSprite.new()
	picture.name = "Picture"
	picture.position.y = -RADIUS
	picture.set_art(ART)
	picture.art_changed.connect(queue_redraw)
	add_child(picture)
	roll_to(home)


## Lies at [param at] now, turned as far as it has rolled from home.
func roll_to(at: Vector2) -> void:
	if global_position == at and picture.rotation == _turn(at):
		return
	global_position = at
	picture.rotation = _turn(at)
	queue_redraw()


func _turn(at: Vector2) -> float:
	return (at.x - home.x) / RADIUS


## The thread, from its loose end to the ball, seen from the ball.
func thread() -> PackedVector2Array:
	var end: float = home.x - global_position.x - look * (RADIUS + LOOSE)
	var out := PackedVector2Array()
	var steps: int = maxi(8, ceili(absf(end) / 3.0))
	for i: int in steps + 1:
		var x: float = lerpf(end, 0.0, float(i) / steps)
		# Pinned to the ground: the waves stay where they are while it rolls.
		var along: float = global_position.x + x - home.x
		var calm: float = clampf(absf(x) / 12.0, 0.0, 1.0)
		out.append(Vector2(x, -1.0 + WAVE * calm * sin(along * 0.27)))
	return out


func _draw() -> void:
	if picture == null or not picture.is_shown():
		return
	var line: PackedVector2Array = thread()
	draw_polyline(line, THREAD_EDGE, 2.4, true)
	draw_polyline(line, THREAD, 1.2, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(RADIUS, 2.6))
	draw_circle(Vector2.ZERO, 1.0, SHADOW)
	draw_set_transform(Vector2.ZERO)
