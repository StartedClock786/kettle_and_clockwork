class_name TargetPicker
extends RefCounted
## Who a punch actually hits (Slice 2 plan section 4.10). Pure.
##
## The arc ([ArcUtil.contains], centres, edges inside) decides who can be hit;
## this picks who is: the valid targets inside the arc, ordered by the
## smallest angle to [param dir] (ties: the nearest), the first
## [param max_targets] of them. The same order aim-assist uses.

## Angles within this many radians count as tied.
const TIE_EPSILON: float = 0.0001


static func pick(origin: Vector2, dir: Vector2, candidates: Array[TargetInfo],
		arc_deg: float, radius: float, max_targets: int) -> Array[TargetInfo]:
	var inside: Array[Dictionary] = []
	for c: TargetInfo in candidates:
		if c == null or not c.is_valid_target():
			continue
		if not ArcUtil.contains(origin, dir, c.position, arc_deg, radius):
			continue
		var to_c: Vector2 = c.position - origin
		var angle: float = 0.0 if to_c.is_zero_approx() or dir.is_zero_approx() \
				else absf(dir.angle_to(to_c))
		inside.append({"info": c, "angle": angle, "dist": to_c.length()})
	inside.sort_custom(_before)
	var out: Array[TargetInfo] = []
	for entry: Dictionary in inside:
		if out.size() >= max_targets:
			break
		out.append(entry.info)
	return out


static func _before(a: Dictionary, b: Dictionary) -> bool:
	if absf(a.angle - b.angle) > TIE_EPSILON:
		return a.angle < b.angle
	return a.dist < b.dist
