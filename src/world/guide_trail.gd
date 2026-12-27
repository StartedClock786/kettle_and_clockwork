class_name GuideTrail
extends Node2D
## The Guide's ribbon of pale kettle steam on the ground (Slice 5.5 plan section
## 4.3), or, close to the goal, a small puff rising there. It stays where it was
## drawn, fades and frees itself. No collision and no effect on play. It lies
## over the ground and under everyone (the region sorts by Y and this node
## stands at the top of it); a puff rises in front of them.
##
## Time is injected through [method step]; [member auto_step] lets play feed it.

## How long the steam takes to run out to the ribbon's end.
const RUN_TIME: float = 0.45
const FADE_TIME: float = 0.8
const WISP_GAP: float = 6.0
const WISP_SIZE: float = 9.0
const PUFF_RISE: float = 80.0
const PUFF_WISPS: int = 10
const STEAM := Color(0.93, 0.96, 1.0)

## The way it lies on, from the hero (world px); empty for a puff.
var points: PackedVector2Array = PackedVector2Array()
var puff_at: Vector2 = Vector2.ZERO
var duration: float = 4.0
var age: float = 0.0
var auto_step: bool = true

## The wisps' places along [member points], and the side each sways to.
var _wisps: PackedVector2Array = PackedVector2Array()
var _sides: PackedVector2Array = PackedVector2Array()


static func ribbon(way: PackedVector2Array, seconds: float) -> GuideTrail:
	var t := GuideTrail.new()
	t.points = way
	t.duration = seconds
	t._lay_wisps()
	return t


static func puff(at: Vector2, seconds: float) -> GuideTrail:
	var t := GuideTrail.new()
	t.puff_at = at
	t.z_index = 5  # it rises in front of whoever stands there
	t.duration = seconds
	return t


func _ready() -> void:
	add_to_group(&"guide_trails")


func is_puff() -> bool:
	return points.is_empty()


## Where the steam ends.
func end_point() -> Vector2:
	return puff_at if is_puff() else points[points.size() - 1]


func length() -> float:
	return GuideGrid.length_of(points)


## 1 in full, 0 gone.
func strength() -> float:
	return clampf((duration - age) / minf(FADE_TIME, maxf(duration, 0.01)), 0.0, 1.0)


func step(delta: float) -> void:
	age += delta
	if age >= duration - 1e-6:
		queue_free()
		return
	queue_redraw()


func _process(delta: float) -> void:
	if auto_step:
		step(delta)


func _lay_wisps() -> void:
	var next: float = WISP_GAP
	var done: float = 0.0
	for i: int in range(1, points.size()):
		var a: Vector2 = points[i - 1]
		var gap: float = a.distance_to(points[i])
		var side: Vector2 = a.direction_to(points[i]).orthogonal()
		while next <= done + gap:
			_wisps.append(a.move_toward(points[i], next - done))
			_sides.append(side)
			next += WISP_GAP
		done += gap


func _draw() -> void:
	if is_puff():
		_draw_puff()
		return
	var shown: float = clampf(age / RUN_TIME, 0.0, 1.0) * _wisps.size()
	for i: int in mini(ceili(shown), _wisps.size()):
		# Three soft layers that sway across the way and drift along it.
		var sway: float = sin(i * 0.33 - age * 3.0)
		var fade: float = strength() * lerpf(1.0, 0.45, float(i) / _wisps.size())
		var size: float = WISP_SIZE * (1.0 + 0.25 * sin(i * 0.8 + age * 2.0))
		draw_circle(_wisps[i] + _sides[i] * sway * 5.0, size * 1.5, Color(STEAM, 0.06 * fade))
		draw_circle(_wisps[i] + _sides[i] * sway * 4.0, size, Color(STEAM, 0.10 * fade))
		draw_circle(_wisps[i] - _sides[i] * sway * 3.0, size * 0.45, Color(STEAM, 0.26 * fade))


func _draw_puff() -> void:
	for i: int in PUFF_WISPS:
		var up: float = fposmod(age * 0.6 + float(i) / PUFF_WISPS, 1.0)
		var at: Vector2 = puff_at + Vector2(sin(i * 2.4 + age * 2.0) * (6.0 + 14.0 * up),
			-PUFF_RISE * up)
		draw_circle(at, WISP_SIZE * (0.7 + 1.1 * up), Color(STEAM, 0.4 * (1.0 - up) * strength()))
