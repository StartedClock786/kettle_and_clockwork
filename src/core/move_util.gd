class_name MoveUtil
extends RefCounted
## Pure movement math.


## Velocity for a movement input. Any non-zero input is normalized first, so
## diagonals are never faster than straight lines. Zero input gives zero.
static func velocity(input: Vector2, speed: float) -> Vector2:
	if input.is_zero_approx():
		return Vector2.ZERO
	return input.normalized() * speed
