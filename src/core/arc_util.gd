class_name ArcUtil
extends RefCounted
## Pure geometry for arc and cone attacks (the Brute's punch and shockwaves).

## Angle slack so a point exactly on the arc edge counts as inside.
const ANGLE_EPSILON: float = 0.00001
## Distance slack so a point exactly on the radius counts as inside.
const RANGE_EPSILON: float = 0.0001


## True when [param point] lies inside the arc that starts at [param origin],
## faces [param dir], is [param arc_deg] degrees wide in total (90 means 45 to
## each side) and reaches [param radius] px. The edges count as inside. An arc
## of 360 degrees or more is a full circle and ignores [param dir]. A point on
## the origin is always inside.
static func contains(origin: Vector2, dir: Vector2, point: Vector2,
		arc_deg: float, radius: float) -> bool:
	var to_point: Vector2 = point - origin
	var dist: float = to_point.length()
	if dist > radius + RANGE_EPSILON:
		return false
	if arc_deg >= 360.0 or dist <= RANGE_EPSILON:
		return true
	if dir.is_zero_approx():
		return false
	var half: float = deg_to_rad(arc_deg) / 2.0
	return absf(dir.angle_to(to_point)) <= half + ANGLE_EPSILON
