class_name PatrolPath
extends RefCounted
## A patrol route (Slice 3 section 4.6): a polyline in world space that a
## patrol group walks, either as a loop (the last point joins the first) or
## back and forth (it turns round at each end). Pure: positions along the
## path are arc lengths ("s", in px from the first point), and each walker
## keeps its own [PatrolPath.Cursor].


## Where one walker is on the path: its arc length and, on a back-and-forth
## path, its direction (+1 forward, -1 back).
class Cursor:
	extends RefCounted
	var s: float = 0.0
	var dir: int = 1

	func _init(p_s: float = 0.0, p_dir: int = 1) -> void:
		s = p_s
		dir = 1 if p_dir >= 0 else -1


var points: PackedVector2Array = PackedVector2Array()
var loop: bool = false
## Arc length at the start of each segment; the segment count is
## points.size() - 1, plus one closing segment on a loop.
var _starts: PackedFloat32Array = PackedFloat32Array()
var _length: float = 0.0


func _init(p_points: PackedVector2Array = PackedVector2Array(), p_loop: bool = false) -> void:
	points = p_points
	loop = p_loop and p_points.size() > 2
	_starts.clear()
	_length = 0.0
	for i: int in _segment_count():
		_starts.append(_length)
		_length += _seg_a(i).distance_to(_seg_b(i))


## Total length in px (a loop includes its closing segment).
func length() -> float:
	return _length


## The point at arc length [param s]: wrapped on a loop, clamped otherwise.
func point_at(s: float) -> Vector2:
	if points.is_empty():
		return Vector2.ZERO
	if _length <= 0.0:
		return points[0]
	var t: float = fposmod(s, _length) if loop else clampf(s, 0.0, _length)
	for i: int in range(_segment_count() - 1, -1, -1):
		if t >= _starts[i]:
			var a: Vector2 = _seg_a(i)
			var b: Vector2 = _seg_b(i)
			var seg: float = a.distance_to(b)
			return a if seg <= 0.0 else a.lerp(b, clampf((t - _starts[i]) / seg, 0.0, 1.0))
	return points[0]


## Arc length of the point on the path nearest to [param pos].
func project(pos: Vector2) -> float:
	if points.size() < 2:
		return 0.0
	var best_s: float = 0.0
	var best_d2: float = INF
	for i: int in _segment_count():
		var a: Vector2 = _seg_a(i)
		var b: Vector2 = _seg_b(i)
		var ab: Vector2 = b - a
		var len2: float = ab.length_squared()
		var t: float = 0.0 if len2 <= 0.0 else clampf((pos - a).dot(ab) / len2, 0.0, 1.0)
		var q: Vector2 = a + ab * t
		var d2: float = q.distance_squared_to(pos)
		if d2 < best_d2:
			best_d2 = d2
			best_s = _starts[i] + sqrt(len2) * t
	return best_s


## The point on the path nearest to [param pos] (a patrol member's home
## for the leash rule).
func nearest_point(pos: Vector2) -> Vector2:
	return point_at(project(pos))


## Moves [param cursor] [param distance] px along the path: round and round
## on a loop, turning at the ends of a back-and-forth path.
func advance(cursor: Cursor, distance: float) -> void:
	if _length <= 0.0:
		cursor.s = 0.0
		return
	if loop:
		cursor.s = fposmod(cursor.s + distance, _length)
		return
	var s: float = cursor.s + float(cursor.dir) * distance
	# A step longer than the whole path bounces as often as it needs to.
	while s > _length or s < 0.0:
		if s > _length:
			s = 2.0 * _length - s
			cursor.dir = -1
		else:
			s = -s
			cursor.dir = 1
	cursor.s = s


func _segment_count() -> int:
	if points.size() < 2:
		return 0
	return points.size() if loop else points.size() - 1


func _seg_a(i: int) -> Vector2:
	return points[i]


func _seg_b(i: int) -> Vector2:
	return points[(i + 1) % points.size()]
