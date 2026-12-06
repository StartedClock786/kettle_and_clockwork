class_name ShieldCover
extends RefCounted
## Shield cover against the Brute's shockwaves (plan section 4.4, chunk 9b):
## an intact shield whose front arc faces the Brute shelters the enemies
## standing behind it.
##
## A shield at [param shield_pos] covers a target when all of these hold:
## - the shield is intact;
## - the Brute ([param origin]) is inside the shield's front arc;
## - the shield is closer to the Brute than the target, and in front of the
##   Brute along the line to the target (not behind his back);
## - the shield's centre is within [param half_width] px of the straight line
##   from the Brute to the target's centre (the boundary counts as covered).

const EPSILON: float = 0.0001


## True when the shield covers the target. [param front_arc_deg] is the
## shield's front-arc half-angle (60 means +/- 60 degrees), as in
## [ShieldState].
static func blocks(origin: Vector2, target_pos: Vector2, shield_pos: Vector2,
		shield_facing: Vector2, front_arc_deg: float, half_width: float,
		intact: bool = true) -> bool:
	if not intact or shield_facing.is_zero_approx():
		return false
	var to_brute: Vector2 = origin - shield_pos
	if to_brute.is_zero_approx():
		return false
	if absf(shield_facing.angle_to(to_brute)) > deg_to_rad(front_arc_deg) + EPSILON:
		return false
	var line: Vector2 = target_pos - origin
	var line_len: float = line.length()
	if line_len <= EPSILON:
		return false
	if origin.distance_to(shield_pos) >= origin.distance_to(target_pos):
		return false
	var dir: Vector2 = line / line_len
	var along: float = (shield_pos - origin).dot(dir)
	if along <= 0.0:
		return false
	var off_line: float = absf((shield_pos - origin).cross(dir))
	return off_line <= half_width + EPSILON


## True when any shield in [param shields] covers the target with id
## [param target_id] at [param target_pos]. A target never covers itself.
static func covered(origin: Vector2, target_pos: Vector2, target_id: int,
		shields: Array[ShieldInfo], half_width: float) -> bool:
	for s: ShieldInfo in shields:
		if s == null or s.id == target_id:
			continue
		if blocks(origin, target_pos, s.position, s.facing, s.arc_half_angle_deg,
				half_width, s.intact):
			return true
	return false
