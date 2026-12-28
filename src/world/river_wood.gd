class_name RiverWood
extends Node2D
## Draws one piece of floating wood of [RiverDrift]: the painted picture, and
## once it is broken its two halves and the splinters, which drift on with the
## river, and a burst of drops.

## Where the halves part, from top to bottom, in shares of the picture.
const CUT: Array[Vector2] = [Vector2(0.54, 0), Vector2(0.45, 0.25), Vector2(0.55, 0.4),
	Vector2(0.46, 0.55), Vector2(0.55, 0.7), Vector2(0.48, 1)]
const TINT := Color(0.86, 0.9, 0.9)
const BARK := Color(0.30, 0.20, 0.13)
const PALE := Color(0.47, 0.37, 0.26)
const SPLINTERS: int = 9
const DROPS: int = 14
const GRAVITY: float = 300.0

var wood: RiverDrift.Wood
var drift: RiverDrift
var sheet: Texture2D

var _was_broken: bool = false


func follow(bob: float) -> void:
	position = wood.at + Vector2(0.0, bob * sin(Time.get_ticks_msec() / 900.0 + wood.number))
	# Broken, each piece turns by itself.
	rotation = wood.angle if wood.broken < 0.0 else 0.0
	modulate.a = drift.shown(wood)
	visible = modulate.a > 0.0
	var is_broken: bool = wood.broken >= 0.0
	if is_broken or _was_broken:
		queue_redraw()
	_was_broken = is_broken


func _draw() -> void:
	if wood == null or drift == null or sheet == null:
		return
	if wood.broken < 0.0:
		draw_texture_rect_region(sheet, Rect2(-RiverDrift.SIZE / 2.0, RiverDrift.SIZE),
			Rect2(Vector2(RiverArt.THING_PX.x * wood.kind, 0), RiverArt.THING_PX), TINT)
		return
	var t: float = wood.broken
	# From where they lay, out into the river: fast at first, then slowly on.
	var apart: float = 1.0 - exp(-t * 2.6)
	for i: int in SPLINTERS:
		_draw_splinter(i, t)
	for side: int in 2:
		var dir: float = -1.0 if side == 0 else 1.0
		var middle := Vector2(dir * RiverDrift.SIZE.x / 4.0, 0)
		var along: float = dir * (27.0 + 15.0 * (1.0 - exp(-t / 14.0)))
		var there: Vector2 = drift.spot(wood, along) - wood.at
		var turned: float = drift.way(wood, along) + dir * 0.22 \
			+ 0.12 * sin(t * 0.5 + dir + wood.number)
		# From a lying angle to the river's, the short way round.
		draw_set_transform(middle.rotated(wood.angle).lerp(there, apart),
			lerp_angle(wood.angle, turned, apart))
		var points := PackedVector2Array()
		var uvs := PackedVector2Array()
		for share: Vector2 in _half(side):
			points.append((share - Vector2(0.5, 0.5)) * RiverDrift.SIZE - middle)
			uvs.append((share + Vector2(wood.kind, 0)) * RiverArt.THING_PX / sheet.get_size())
		draw_colored_polygon(points, TINT, uvs, sheet)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	for i: int in DROPS:
		var rise: float = 60.0 + 70.0 * _spread(i, 0.569840)
		if t > 2.0 * rise / GRAVITY:
			continue
		var out: Vector2 = Vector2.from_angle(TAU * _spread(i, 0.618034)) * Vector2(1.0, 0.6)
		draw_circle(out * (8.0 + (25.0 + 45.0 * _spread(i, 0.754878)) * t)
			- Vector2(0.0, rise * t - GRAVITY * t * t / 2.0),
			1.0 + 0.9 * _spread(i, 0.324718), Color(RiverSplash.FOAM, 0.8))


## One splinter: it flies up, lands in the river and floats along.
func _draw_splinter(i: int, t: float) -> void:
	var rise: float = 60.0 + 70.0 * _spread(i, 0.569840)
	var fly: float = minf(t, 2.0 * rise / GRAVITY)
	var part: float = fly * GRAVITY / (2.0 * rise)
	var along: float = RiverDrift.SPREAD * (2.0 * _spread(i, 0.618034) - 1.0)
	var there: Vector2 = drift.spot(wood, along, 9.0 * (2.0 * _spread(i, 0.754878) - 1.0)) - wood.at
	draw_set_transform(there * part - Vector2(0.0, rise * fly - GRAVITY * fly * fly / 2.0),
		TAU * _spread(i, 0.324718) + 9.0 * fly + 0.3 * sin(t * 0.6 + i))
	var long: float = 4.0 + 6.0 * _spread(i, 0.430160)
	draw_rect(Rect2(-long / 2.0, -1.6, long, 3.2), BARK)
	draw_rect(Rect2(-long / 2.0 + 0.7, -0.9, long - 1.4, 1.3), PALE)


static func _half(side: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Vector2 in CUT:
		out.append(p)
	var x: float = float(side)
	out.append(Vector2(x, 1))
	out.append(Vector2(x, 0))
	return out


## Evenly spread values in 0 to 1 without a random generator.
func _spread(i: int, stride: float) -> float:
	return fposmod((i + 1 + wood.number * 5) * stride, 1.0)
