class_name RicochetPlanner
extends RefCounted
## Chooses where a ricochet bounce goes next.


## Returns the nearest valid candidate within [param bounce_range] of
## [param from], or null. Valid = alive, targetable and not in
## [param hit_ids] (ids already hit by this chain, including the one just hit).
static func next_target(from: Vector2, hit_ids: Array[int],
		candidates: Array[TargetInfo], bounce_range: float) -> TargetInfo:
	var best: TargetInfo = null
	var best_dist: float = INF
	for candidate: TargetInfo in candidates:
		if not candidate.is_valid_target() or hit_ids.has(candidate.id):
			continue
		var dist: float = from.distance_to(candidate.position)
		if dist > bounce_range:
			continue
		if dist < best_dist:
			best = candidate
			best_dist = dist
	return best
