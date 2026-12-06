class_name AimUtil
extends RefCounted
## Aim snapping and soft aim-assist.

## Angles within this many radians count as tied when comparing candidates.
const TIE_EPSILON: float = 0.0001


## Snaps a vector to one of 8 unit directions. Zero stays zero. Exact ties
## (22.5 degrees, and so on) round away from the nearest axis direction.
static func snap_8(v: Vector2) -> Vector2:
	if v.is_zero_approx():
		return Vector2.ZERO
	var step: float = PI / 4.0
	var snapped_angle: float = roundf(v.angle() / step) * step
	var out: Vector2 = Vector2.from_angle(snapped_angle)
	# Remove float noise such as 6e-17 so equality checks are clean.
	if absf(out.x) < 0.000001:
		out.x = 0.0
	if absf(out.y) < 0.000001:
		out.y = 0.0
	return out


## Rotates [param dir] toward the best candidate inside the cone, else returns
## [param dir] unchanged. Best = smallest angle from [param dir]; ties go to
## the nearest. Dead or untargetable candidates are ignored.
## [param cone_half_angle_deg] is the half-angle; [param max_range] is in px.
static func assist(origin: Vector2, dir: Vector2, candidates: Array[TargetInfo],
		cone_half_angle_deg: float, max_range: float) -> Vector2:
	if dir.is_zero_approx():
		return dir
	var cone: float = deg_to_rad(cone_half_angle_deg) + TIE_EPSILON
	var best_to: Vector2 = Vector2.ZERO
	var best_angle: float = INF
	var best_dist: float = INF
	for candidate: TargetInfo in candidates:
		if not candidate.is_valid_target():
			continue
		var to_target: Vector2 = candidate.position - origin
		var dist: float = to_target.length()
		if dist <= 0.0 or dist > max_range:
			continue
		var angle: float = absf(dir.angle_to(to_target))
		if angle > cone:
			continue
		var better: bool = angle < best_angle - TIE_EPSILON
		var tied: bool = absf(angle - best_angle) <= TIE_EPSILON
		if better or (tied and dist < best_dist):
			best_to = to_target
			best_angle = angle
			best_dist = dist
	if best_angle == INF:
		return dir
	return best_to.normalized()
