class_name FanUtil
extends RefCounted
## Directions for a fan of shots (the Gunslinger's Fan Volley).


## [param count] unit directions spread evenly across [param spread_deg],
## centred on [param dir], ordered from the most counter-clockwise (most
## negative angle) to the most clockwise. The outer shots sit on the edges,
## so 5 shots across 60 degrees are 15 degrees apart. One shot goes straight
## along [param dir]. A zero [param dir] counts as facing right.
static func directions(dir: Vector2, count: int, spread_deg: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	if count <= 0:
		return out
	var center: float = 0.0 if dir.is_zero_approx() else dir.angle()
	if count == 1:
		out.append(Vector2.from_angle(center))
		return out
	var spread: float = deg_to_rad(spread_deg)
	for i: int in count:
		var t: float = float(i) / float(count - 1)
		out.append(Vector2.from_angle(center - spread / 2.0 + spread * t))
	return out
