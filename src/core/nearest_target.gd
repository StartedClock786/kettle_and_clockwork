class_name NearestTarget
extends RefCounted
## Picks the closest position. Used so enemies chase the nearest player and
## never assume there is exactly one.


## Index of the position nearest to [param from], or -1 when there are none.
## Ties go to the lowest index.
static func index_of(from: Vector2, positions: Array[Vector2]) -> int:
	var best: int = -1
	var best_dist: float = INF
	for i: int in positions.size():
		var dist: float = from.distance_squared_to(positions[i])
		if dist < best_dist:
			best = i
			best_dist = dist
	return best
