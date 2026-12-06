class_name ProjectileFlight
extends RefCounted
## Straight-line flight with a range limit. Time is injected through
## [method advance]. The last step is clamped so a projectile never travels
## past its range (plan section 4.2: the Gunslinger's shot range is 360 px).

const EPSILON: float = 0.000001

var direction: Vector2 = Vector2.RIGHT
var speed: float = 420.0
var max_range: float = 360.0
## Distance covered so far, in px.
var travelled: float = 0.0


func _init(p_direction: Vector2 = Vector2.RIGHT, p_speed: float = 420.0,
		p_max_range: float = 360.0) -> void:
	direction = p_direction.normalized() if not p_direction.is_zero_approx() else Vector2.RIGHT
	speed = p_speed
	max_range = p_max_range


## Moves on by [param delta] seconds and returns this step's motion. Returns
## zero once the range is used up.
func advance(delta: float) -> Vector2:
	var remaining: float = max_range - travelled
	if remaining <= EPSILON or delta <= 0.0:
		return Vector2.ZERO
	var step: float = minf(speed * delta, remaining)
	travelled += step
	if max_range - travelled <= EPSILON:
		travelled = max_range
	return direction * step


func is_spent() -> bool:
	return travelled >= max_range - EPSILON
