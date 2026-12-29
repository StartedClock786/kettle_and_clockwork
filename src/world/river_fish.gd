class_name RiverFish
extends RefCounted
## The fish in the Wharf's rivers (29 Dec 2026): eels, roach in little groups
## and trout, up and down the shallow river, and a few in the deep east river.
## Each keeps to its own stretch and darts away from whoever wades close.
##
## The eel lady catches these very fish: she calls one ([method call_fish]), it
## swims to her hands ([method lure]) and leaves the water when she has it
## ([method take]). For each one taken, another of its kind comes swimming from
## where no player can see it, so the river never runs empty.
##
## Pure: time, heroes and waders are passed in, and its dice are its own, never
## the game's. [RiverArt] steps it, with or without pictures, and [RiverShoal]
## draws it.

class Fish:
	extends RefCounted
	var kind: StringName
	## The middle of its stretch: x in the shallow river, y in the east river.
	var home: float
	## In the deep east river, up and down along this x; 0 in the shallow one.
	var lane: float = 0.0
	var at: Vector2
	var angle: float = 0.0
	var speed: float = 0.0
	## Which way along the river it swims, and how far from its middle.
	var way: float = 1.0
	var side: float = 0.0
	## Seconds until it makes up its mind again, and of fright left.
	var mind: float = 0.0
	var fright: float = 0.0
	## Swims with this one, so far beside it.
	var leader: Fish = null
	var beside: Vector2
	## The eel lady's: it comes to her and fears nobody.
	var called: bool = false
	## For the tail: grows faster the faster it swims.
	var beat: float = 0.0


## Where they live: x, eels, roach, trout. The first is the eel lady's place.
const STRETCHES: Array[Vector4i] = [
	Vector4i(7030, 6, 4, 3), Vector4i(3560, 0, 0, 1), Vector4i(4060, 0, 3, 0),
	Vector4i(4640, 1, 0, 1), Vector4i(5260, 0, 3, 0), Vector4i(6260, 1, 0, 1),
	Vector4i(7900, 0, 3, 0), Vector4i(8600, 1, 0, 1), Vector4i(9300, 0, 3, 0),
	Vector4i(10000, 1, 0, 1),
]
## The same in the east river, by y: along [constant EAST_LANES] in turn.
const EAST_STRETCHES: Array[Vector4i] = [
	Vector4i(6700, 0, 0, 2), Vector4i(7180, 1, 3, 0), Vector4i(7600, 0, 0, 2), Vector4i(7950, 1, 0, 0),
]
const EAST_LANES: Array[float] = [10970.0, 11180.0, 11080.0]
## How far from its home a fish roams, along the river.
const ROAM: float = 260.0
## How far from the middle of the shallow river it swims: there are at least
## 35 px of open water.
const ASIDE: float = 13.0
const PACE: Dictionary[StringName, float] = {
	FishCatch.EEL: 20.0, FishCatch.ROACH: 27.0, FishCatch.TROUT: 32.0,
}
## Back to its own stretch, and in fright.
const HOMEWARD: float = 60.0
const DART: float = 170.0
const DART_TIME: float = 0.9
const FEAR: float = 62.0
## To the eel lady: between these, so that it is there when she wants it.
const LURED_MIN: float = 40.0
const LURED_MAX: float = 150.0
const THERE: float = 6.0
## Fish farther than this from every hero lie still, unseen.
const AWAKE: float = 950.0
## No player sees this far: half a screen is 480 px.
const UNSEEN: float = 760.0
const TURN: float = 3.2

static var _middles := PackedFloat32Array()

var fish: Array[Fish] = []
var dice := RandomNumberGenerator.new()


func _init() -> void:
	dice.randomize()
	restock()


## A full river, everyone somewhere on his own stretch.
func restock() -> void:
	fish.clear()
	for s: Vector4i in STRETCHES:
		_settle(s, 0.0)
	for i: int in EAST_STRETCHES.size():
		_settle(EAST_STRETCHES[i], EAST_LANES[i % EAST_LANES.size()])


func _settle(s: Vector4i, lane: float) -> void:
	var kinds: Array[StringName] = [FishCatch.EEL, FishCatch.ROACH, FishCatch.TROUT]
	for k: int in kinds.size():
		var first: Fish = null
		for i: int in s[k + 1]:
			var f := Fish.new()
			f.kind = kinds[k]
			f.home = float(s.x)
			f.lane = lane
			f.beat = dice.randf() * 4.0
			_decide(f)
			if f.kind == FishCatch.ROACH and first != null:
				f.leader = first
				f.beside = Vector2(-20.0 * i, 9.0 if i % 2 == 0 else -9.0)
				f.at = _beside(f)
			else:
				first = f
				f.at = _spot(f, f.home + dice.randf_range(-0.9, 0.9) * ROAM)
			f.angle = _along(f, f.way).angle()
			fish.append(f)


## One tick for all but the called ones, which only the eel lady moves
## ([method lure]). [param heroes] are the players, [param waders] whoever
## stands in the water and frightens fish.
func step(delta: float, heroes: Array[Vector2], waders: Array[Vector2]) -> void:
	for f: Fish in fish:
		if not _near(f.at, heroes, AWAKE):
			continue
		if f.called:
			f.beat += delta * 3.0
			continue
		for w: Vector2 in waders:
			if f.at.distance_to(w) < FEAR:
				_frighten(f, w)
		_swim(f, delta)


## Calls the nearest free fish of [param kind] to [param to]; when there is none
## of that kind, the nearest of any. Null only in a river without fish.
func call_fish(kind: StringName, to: Vector2) -> Fish:
	var best: Fish = null
	for f: Fish in fish:
		if f.called or f.lane != 0.0:
			continue
		if best == null or (f.kind == kind and best.kind != kind) or ((f.kind == kind) == (best.kind == kind) \
				and f.at.distance_squared_to(to) < best.at.distance_squared_to(to)):
			best = f
	if best != null:
		best.called = true
		best.fright = 0.0
	return best


## A called fish swims to [param to], to be there in [param time] seconds if it
## can. True once it is there.
func lure(f: Fish, to: Vector2, time: float, delta: float) -> bool:
	var far: float = f.at.distance_to(to)
	if far <= THERE:
		f.speed = 0.0
		return true
	# Along the river first, then straight to her.
	var goal: Vector2 = to
	if absf(to.x - f.at.x) > 70.0:
		goal = _spot(f, f.at.x + 50.0 * signf(to.x - f.at.x))
	f.speed = move_toward(f.speed, clampf(far / maxf(time, 0.4), LURED_MIN, LURED_MAX), 260.0 * delta)
	var before: Vector2 = f.at
	f.at = f.at.move_toward(goal, f.speed * delta)
	_turn(f, f.at - before, delta * 1.6)
	f.beat += delta * _beats(f)
	return f.at.distance_to(to) <= THERE


## She let it go: off it darts.
func release(f: Fish, from: Vector2) -> void:
	f.called = false
	_frighten(f, from)


## Out of the water with [param f]. Another of its kind takes its place, from
## where none of the [param heroes] can see it.
func take(f: Fish, heroes: Array[Vector2]) -> void:
	f.called = false
	f.fright = 0.0
	f.speed = PACE[f.kind]
	_decide(f)
	f.at = _spot(f, _unseen(f, heroes))
	f.way = 1.0 if f.home > _s(f) else -1.0
	f.angle = _along(f, f.way).angle()


## The place nearest to its home, along the river, that no hero sees.
func _unseen(f: Fish, heroes: Array[Vector2]) -> float:
	var step_px: float = 40.0
	for i: int in 200:
		for dir: float in [1.0, -1.0]:
			var s: float = f.home + dir * step_px * i
			if s < _first(f) or s > _last(f):
				continue
			if not _near(_spot(f, s), heroes, UNSEEN):
				return s
	return f.home


## The fish near [param at] dart away from it.
func scare(at: Vector2, radius: float) -> void:
	for f: Fish in fish:
		if not f.called and f.at.distance_to(at) < radius:
			_frighten(f, at)


func _frighten(f: Fish, from: Vector2) -> void:
	if f.fright <= 0.0:
		var away: float = (f.at - from).y if f.lane != 0.0 else (f.at - from).x
		f.way = 1.0 if away >= 0.0 else -1.0
	f.fright = DART_TIME


func _swim(f: Fish, delta: float) -> void:
	var s: float = _s(f)
	var pace: float = PACE[f.kind]
	f.mind -= delta
	if f.fright > 0.0:
		f.fright -= delta
		pace = DART
	elif f.leader != null and not f.leader.called and f.leader.fright <= 0.0 \
			and f.at.distance_to(f.leader.at) < 150.0:
		var goal: Vector2 = _beside(f)
		var far: float = f.at.distance_to(goal)
		f.way = f.leader.way
		_go(f, goal, minf(far * 1.2, pace * 1.9), delta)
		return
	elif absf(s - f.home) > ROAM:
		f.way = signf(f.home - s)
		pace = maxf(pace, HOMEWARD if absf(s - f.home) > ROAM * 1.3 else pace)
	elif f.mind <= 0.0:
		_decide(f)
	if s <= _first(f):
		f.way = 1.0
	elif s >= _last(f):
		f.way = -1.0
	# Now and then it rests, its head against the current, as fish do.
	if f.fright <= 0.0 and f.way < 0.0 and f.mind < 3.0:
		pace *= 0.3
	_go(f, _spot(f, s + 34.0 * f.way), pace, delta)


func _go(f: Fish, goal: Vector2, pace: float, delta: float) -> void:
	f.speed = move_toward(f.speed, pace, (900.0 if f.fright > 0.0 else 60.0) * delta)
	var before: Vector2 = f.at
	f.at = f.at.move_toward(goal, f.speed * delta)
	_turn(f, f.at - before, delta * (3.0 if f.fright > 0.0 else 1.0))
	f.beat += delta * _beats(f)


static func _beats(f: Fish) -> float:
	return 2.5 + f.speed / 14.0


static func _turn(f: Fish, moved: Vector2, delta: float) -> void:
	if moved.length_squared() > 0.0001:
		f.angle = rotate_toward(f.angle, moved.angle(), TURN * delta)


func _decide(f: Fish) -> void:
	f.mind = dice.randf_range(4.0, 11.0)
	f.side = dice.randf_range(-1.0, 1.0)
	if dice.randf() < 0.45:
		f.way = -f.way


static func _near(at: Vector2, heroes: Array[Vector2], radius: float) -> bool:
	for h: Vector2 in heroes:
		if at.distance_squared_to(h) < radius * radius:
			return true
	return false


# --- where the water is ---

## How far along its river a fish is.
static func _s(f: Fish) -> float:
	return f.at.y if f.lane != 0.0 else f.at.x


static func _along(f: Fish, dir: float) -> Vector2:
	return Vector2(0.0, dir) if f.lane != 0.0 else Vector2(dir, 0.0)


static func _first(f: Fish) -> float:
	return 6420.0 if f.lane != 0.0 else RiverCourse.BEND.x + 140.0


static func _last(f: Fish) -> float:
	return 8060.0 if f.lane != 0.0 else RiverCourse.EAST.x - 120.0


## In the water, [param s] along the river of [param f], on its side of it.
static func _spot(f: Fish, s: float) -> Vector2:
	var to: float = clampf(s, _first(f), _last(f))
	if f.lane != 0.0:
		return Vector2(f.lane + 45.0 * f.side + 12.0 * sin(to / 60.0), to)
	return Vector2(to, middle(to) + ASIDE * f.side)


static func _beside(f: Fish) -> Vector2:
	var l: Fish = f.leader
	var s: float = _s(l) + f.beside.x * l.way
	if f.lane != 0.0:
		return Vector2(l.at.x + f.beside.y, s)
	var to: float = clampf(s, _first(f), _last(f))
	var mid: float = middle(to)
	return Vector2(to, clampf(mid + ASIDE * l.side + f.beside.y, mid - ASIDE, mid + ASIDE))


## The middle of the shallow river's water at [param x].
static func middle(x: float) -> float:
	var course: PackedVector2Array = RiverDrift.course()
	if _middles.is_empty():
		for p: Vector2 in course:
			if p.x >= RiverCourse.BEND.x + 47.0:
				_middles.append(p.y)
	var i: float = clampf((x - RiverCourse.BEND.x - 48.0) / 24.0, 0.0, _middles.size() - 1.001)
	return lerpf(_middles[int(i)], _middles[int(i) + 1], i - int(i))
