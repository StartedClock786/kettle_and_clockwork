class_name RiverSplash
extends Node2D
## The water in front of one wading figure: it closes over the ankles, and
## drops fly up from the steps ([RiverWakes]). It stands just below the
## figure's feet, so Y-sorting puts it before that figure and behind whoever
## stands nearer.

const WATER := Color(0.165, 0.225, 0.21)
const FOAM := Color(0.66, 0.76, 0.73)
## Half the width of the water round the feet, for a slim and a broad figure.
const SLIM: float = 15.0
const BROAD: float = 27.0
const HALF_HEIGHT: float = 5.5
const POINTS: int = 18

var wader: RiverWakes.Wader

var half_width: float = SLIM

var _time: float = 0.0


func follow(w: RiverWakes.Wader, delta: float) -> void:
	wader = w
	_time += delta
	global_position = w.at + Vector2(0.0, 0.5)
	queue_redraw()


func _draw() -> void:
	if wader == null:
		return
	var stir: float = clampf(wader.speed / 200.0, 0.0, 1.0)
	# The water over the boots, thinner toward its rim.
	for layer: int in 3:
		var grow: float = 1.0 - 0.22 * layer
		draw_colored_polygon(_oval(grow), Color(WATER, 0.30))
	# The line of light where the water meets the legs, in front only.
	var line := PackedVector2Array()
	for i: int in range(1, POINTS):
		line.append(_rim(PI * i / POINTS, 0.95))
	draw_polyline(line, Color(FOAM, 0.30 + 0.35 * stir), 1.2, true)
	for d: RiverWakes.Drop in wader.drops:
		var at: Vector2 = d.at - global_position - Vector2(0.0, d.height)
		# A short streak along its flight.
		var tail: Vector2 = Vector2(d.drift.x, -d.rise + d.drift.y).limit_length(60.0) * 0.045
		draw_line(at - tail, at, Color(FOAM, 0.75), d.size, true)


func _rim(angle: float, grow: float) -> Vector2:
	var wave: float = 1.0 + 0.07 * sin(angle * 3.0 + _time * 4.0)
	return Vector2(cos(angle) * half_width, sin(angle) * HALF_HEIGHT - 1.0) * grow * wave


func _oval(grow: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in POINTS * 2:
		out.append(_rim(PI * i / POINTS, grow))
	return out
