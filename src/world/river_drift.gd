class_name RiverDrift
extends RefCounted
## The wood on the Wharf's rivers (28 Dec 2026): it comes out from under the
## great falls, drifts down the shallow river, under the Stair Bridge, turns
## south in the east river, passes the drawbridge and leaves over the edge of
## the map, where no camera sees it go. Then it starts again at the falls.
## A blow breaks it: the pieces drift on, each with the river, and leave the
## same way; only then does it come back whole.
##
## Pure: time is passed in, and it never touches the game's random numbers.
## [RiverArt] feeds it, [RiverWood] draws it. Looks only.

## One piece of driftwood or flotsam.
class Wood:
	extends RefCounted
	var kind: int
	var lane: int
	## How far along its lane it is, in px.
	var gone: float = 0.0
	var at: Vector2
	var angle: float = 0.0
	## Seconds since it broke; below 0 while it is whole.
	var broken: float = -1.0
	## Not on the water: it waits at the falls for room.
	var waiting: bool = false
	var number: int = 0

	func is_whole() -> bool:
		return not waiting and broken < 0.0


## World px, drawn. The shallow river has 35 to 43 px of open water at its
## narrowest, and the drawn wood is 0.72 of this high.
const SIZE := Vector2(72, 42)
## Half the length of the wood itself, for blows.
const HALF_LENGTH: float = 28.0
const HALF_WIDTH: float = 11.0
## Where it comes from (behind the falls) and where it is out of sight.
const SOURCE_Y: float = 6380.0
const END_Y: float = 8096.0 + 100.0
## Ways through the wide east river; the first lies near the quay.
const LANES: Array[float] = [10950.0, 11240.0, 11090.0, 11390.0]
const PACE: float = 30.0
const EAST_PACE: float = 20.0
## Broken, nothing floats farther than this ahead of or behind the middle.
const SPREAD: float = 58.0
## New wood keeps this far behind the last.
const GAP: float = 600.0
## It surfaces over this many px.
const SURFACE: float = 45.0

static var _found := PackedVector2Array()

var woods: Array[Wood] = []

var _lanes: Array[Curve2D] = []


func _init() -> void:
	var middle: PackedVector2Array = course()
	var turn: Vector2 = middle[middle.size() - 1]
	for x: float in LANES:
		var lane := Curve2D.new()
		lane.bake_interval = 16.0
		for p: Vector2 in middle:
			lane.add_point(p)
		for i: int in range(1, 9):
			var t: float = i / 8.0
			lane.add_point(turn.bezier_interpolate(Vector2(x, turn.y), Vector2(x, turn.y),
				Vector2(x, turn.y + 280.0), t))
		lane.add_point(Vector2(x, END_Y))
		_lanes.append(lane)


## Puts wood of [param kind] on the water nearest to [param place].
func add(place: Vector2, kind: int) -> Wood:
	var w := Wood.new()
	w.kind = kind
	w.number = woods.size()
	w.lane = w.number % LANES.size()
	for i: int in LANES.size():
		if place.x > RiverCourse.EAST.x and absf(LANES[i] - place.x) < absf(LANES[w.lane] - place.x):
			w.lane = i
	w.gone = _lanes[w.lane].get_closest_offset(place)
	woods.append(w)
	_place(w)
	return w


func step(delta: float) -> void:
	for w: Wood in woods:
		if w.waiting:
			if not woods.any(func(o: Wood) -> bool: return not o.waiting and o.gone < GAP):
				w.waiting = false
			continue
		w.gone += delta * lerpf(PACE, EAST_PACE, _east(w.at))
		if w.broken >= 0.0:
			w.broken += delta
		if w.gone >= _lanes[w.lane].get_baked_length():
			w.waiting = true
			w.broken = -1.0
			w.gone = 0.0
			w.lane = (w.lane + 1) % LANES.size()
		_place(w)


## A blow. False when there was nothing whole to break.
func break_up(w: Wood) -> bool:
	if not w.is_whole():
		return false
	w.broken = 0.0
	return true


## How much of it shows: it rises at the falls.
func shown(w: Wood) -> float:
	if w.waiting:
		return 0.0
	return clampf(w.gone / SURFACE, 0.0, 1.0)


## The water [param along] px ahead of [param w] (behind it below 0), and
## [param across] px to the right of the middle: where a piece of it floats.
func spot(w: Wood, along: float, across: float = 0.0) -> Vector2:
	var at: Vector2 = _middle_at(w.lane, w.gone + along)
	return at + Vector2.from_angle(way(w, along) + PI / 2.0) * across


## Which way the river runs there.
func way(w: Wood, along: float) -> float:
	var lane: Curve2D = _lanes[w.lane]
	var back: Vector2 = lane.sample_baked(maxf(w.gone + along - 24.0, 0.0))
	var ahead: Vector2 = lane.sample_baked(w.gone + along + 24.0)
	return (ahead - back).angle() if ahead != back else PI / 2.0


func _place(w: Wood) -> void:
	w.at = _middle_at(w.lane, w.gone)
	# Lengthwise in the narrow water, with a slow sway; freer in the east river.
	var free: float = _east(w.at)
	w.angle = way(w, 0.0) * (1.0 - 0.6 * free) \
		+ lerpf(0.05, 0.45, free) * sin(w.gone / lerpf(55.0, 90.0, free) + w.number * 1.7)


func _middle_at(lane_index: int, gone: float) -> Vector2:
	var lane: Curve2D = _lanes[lane_index]
	return (lane.sample_baked(maxf(gone - 24.0, 0.0)) + lane.sample_baked(maxf(gone, 0.0))
		+ lane.sample_baked(maxf(gone + 24.0, 0.0))) / 3.0


static func _east(at: Vector2) -> float:
	return smoothstep(RiverCourse.EAST.x - 70.0, RiverCourse.EAST.x + 110.0, at.x)


## The middle of the water from the falls to the mouth of the shallow river,
## worked out once. [RiverFish] swims along it too.
static func course() -> PackedVector2Array:
	if _found.is_empty():
		_found = _course()
	return _found


static func _course() -> PackedVector2Array:
	var out := PackedVector2Array()
	var y: float = SOURCE_Y
	while y < RiverCourse.BEND.y - 40.0:
		out.append(Vector2(RiverCourse.channel_x(y), y))
		y += 24.0
	var middles := PackedFloat32Array()
	var from: float = RiverCourse.BEND.x + 48.0
	var x: float = from
	while x < RiverCourse.EAST.x - 20.0:
		middles.append(_middle(x))
		x += 24.0
	for i: int in middles.size():
		var a: float = middles[maxi(i - 1, 0)]
		var b: float = middles[mini(i + 1, middles.size() - 1)]
		out.append(Vector2(from + 24.0 * i, (a + 2.0 * middles[i] + b) / 4.0))
	return out


## Halfway between the two banks at [param x].
static func _middle(x: float) -> float:
	var y: float = RiverCourse.river_y(x)
	var edges: Array[float] = [y, y]
	for side: int in 2:
		var dir: float = -1.0 if side == 0 else 1.0
		for i: int in 14:
			if RiverCourse.inside(Vector2(x, edges[side] + dir * 5.0)) < 6.0:
				break
			edges[side] += dir * 5.0
	return (edges[0] + edges[1]) / 2.0
