class_name RiverFish
extends RefCounted
## The fish in the Wharf's rivers (29 Dec 2026): eels, roach in little groups
## and trout, up and down the shallow river, and a few in the deep east river.
## They travel along the river, under the Stair Bridge, from the shallow river
## into the east river and back, and leave with it over the edge of the map. They
## dart away from whoever wades close.
## A fish always swims where its nose points: it never slides backwards, and to
## go the other way it slows down and swims a bow.
##
## The eel lady catches these very fish: she calls one ([method call_fish]), it
## swims to her hands ([method lure]) and leaves the water when she has it
## ([method take]). For each one taken, another of its kind comes swimming from
## where no player can see it, so the river never runs empty. The same goes for
## one that has swum away out of everyone's sight.
##
## A hero's blow ([method strike]) kills a fish: it rolls onto its side, drifts
## with the river and fades; then another takes its place in the same way. The
## one that is on its way to the eel lady cannot be hit.
##
## Pure: time, heroes and waders are passed in, and its dice are its own, never
## the game's. [RiverArt] steps it, with or without pictures, and [RiverShoal]
## draws it.

class Fish:
	extends RefCounted
	var kind: StringName
	## Where it comes into the river again: x in the shallow river, y in the east
	## river. It is not bound to it.
	var home: float
	var home_lane: float = 0.0
	## A hero was near at the last tick.
	var awake: bool = false
	## In the deep east river, up and down along this x; 0 in the shallow one.
	var lane: float = 0.0
	var at: Vector2
	var angle: float = 0.0
	var speed: float = 0.0
	## How fast it is turning (radians a second).
	var spin: float = 0.0
	## How big it is for its kind: 1 is the size it is painted.
	var size: float = 1.0
	## Which way along the river it swims, and how far from its middle.
	var way: float = 1.0
	var side: float = 0.0
	## Seconds until it makes up its mind again, and of fright left.
	var mind: float = 0.0
	var fright: float = 0.0
	## Seconds after a fright in which it glides out and does not turn back yet.
	var wary: float = 0.0
	## Seconds since a blow hit it; below 0 while it lives.
	var struck: float = -1.0
	## Swims with this one, so far beside it.
	var leader: Fish = null
	var beside: Vector2
	## The eel lady's: it comes to her and fears nobody.
	var called: bool = false
	## For the tail: grows faster the faster it swims.
	var beat: float = 0.0

	func is_alive() -> bool:
		return struck < 0.0


## Where they start: x, eels, roach, trout. The first is the eel lady's place.
const STRETCHES: Array[Vector4i] = [
	Vector4i(7030, 7, 6, 4), Vector4i(3560, 0, 0, 1), Vector4i(4060, 0, 3, 0),
	Vector4i(4640, 1, 0, 1), Vector4i(5260, 1, 3, 1), Vector4i(6260, 2, 3, 1),
	Vector4i(7900, 0, 3, 0), Vector4i(8600, 1, 0, 1), Vector4i(9300, 0, 3, 0),
	Vector4i(10000, 1, 0, 1),
]
## The same in the east river, by y: along [constant EAST_LANES] in turn.
const EAST_STRETCHES: Array[Vector4i] = [
	Vector4i(6700, 0, 0, 2), Vector4i(7180, 1, 3, 0), Vector4i(7600, 0, 0, 2), Vector4i(7950, 1, 0, 0),
]
const EAST_LANES: Array[float] = [10970.0, 11180.0, 11080.0]
## How far around it they are spread at the start, along the river.
const ROAM: float = 420.0
## How often one turns back when it makes up its mind: mostly it swims on.
const TURN_BACK: float = 0.12
## How often one swimming up the east river turns into the shallow one.
const TURN_IN: float = 0.5
## How far from the middle of the shallow river it swims: there are at least
## 35 px of open water.
const ASIDE: float = 13.0
const PACE: Dictionary[StringName, float] = {
	FishCatch.EEL: 20.0, FishCatch.ROACH: 27.0, FishCatch.TROUT: 32.0,
}
## The smallest and the biggest of each kind, 1 being as painted. Most are in
## between; a really big one is rare.
const SIZES: Dictionary[StringName, Vector2] = {
	FishCatch.EEL: Vector2(0.75, 1.2), FishCatch.ROACH: Vector2(0.8, 1.45),
	FishCatch.TROUT: Vector2(0.75, 1.3),
}
## In fright.
const DART: float = 170.0
const DART_TIME: float = 0.9
const FEAR: float = 62.0
## After a fright: the share of its speed it loses per second while it glides
## out, and how long it keeps away before it thinks of turning back.
const GLIDE: float = 1.5
const WARY_MIN: float = 2.5
const WARY_MAX: float = 5.5
## To the eel lady: between these, so that it is there when she wants it.
const LURED_MIN: float = 40.0
const LURED_MAX: float = 150.0
const THERE: float = 6.0
## Fish farther than this from every hero lie still, unseen.
const AWAKE: float = 950.0
## No player sees this far: half a screen is 480 px.
const UNSEEN: float = 760.0
## Hit: how long it drifts on its side, how fast, and how long of that it fades.
const DEAD_TIME: float = 4.0
const DEAD_FADE: float = 1.5
const DEAD_DRIFT: float = 16.0
## How far a blow at a fish frightens the others.
const STRUCK_FEAR: float = 110.0
## Turning, in radians a second: calm, on the way to the eel lady, in fright.
const TURN: float = 1.9
const TURN_LURED: float = 6.0
const TURN_FRIGHT: float = 18.0
## How briskly it turns: calm it eases out of the turn, in fright it whips round.
const EASE: float = 3.0
const EASE_FRIGHT: float = 12.0
## Turning round, it keeps this share of its pace.
const BOW: float = 0.4
## No fish's middle comes farther from the middle of the shallow river.
const EDGE: float = 24.0

## Where the shallow river runs into the east river, by y, and where the river
## is out of sight, over the edge of the map.
const MOUTH: float = 6760.0
const SOUTH_END: float = 8096.0 + 45.0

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
			f.home_lane = lane
			f.beat = dice.randf() * 4.0
			f.size = _roll_size(f.kind)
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
		if not f.is_alive():
			_drift(f, delta)
			if f.struck >= DEAD_TIME:
				take(f, heroes)
			continue
		if not _near(f.at, heroes, AWAKE):
			if f.awake and not f.called:
				_leave(f, heroes)
			f.awake = false
			continue
		f.awake = true
		if f.called:
			f.beat += delta * 3.0
			continue
		for w: Vector2 in waders:
			if f.at.distance_to(w) < FEAR:
				_frighten(f, w)
		_swim(f, delta)
		if f.lane != 0.0 and f.at.y >= _last(f):
			take(f, heroes)  # over the edge of the map


## Out of everyone's sight. Far from where it started, it comes in again there,
## or the water round a hero who stands still would run empty.
func _leave(f: Fish, heroes: Array[Vector2]) -> void:
	if f.lane != f.home_lane or absf(_s(f) - f.home) > ROAM:
		take(f, heroes)


## Calls the nearest free fish of [param kind] to [param to]; when there is none
## of that kind, the nearest of any. Null only in a river without fish.
func call_fish(kind: StringName, to: Vector2) -> Fish:
	var best: Fish = null
	for f: Fish in fish:
		if f.called or f.lane != 0.0 or not f.is_alive():
			continue
		if best == null or (f.kind == kind and best.kind != kind) or ((f.kind == kind) == (best.kind == kind) \
				and f.at.distance_squared_to(to) < best.at.distance_squared_to(to)):
			best = f
	if best != null:
		best.called = true
		best.fright = 0.0
		best.wary = 0.0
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
	var off: float = _steer(f, goal, TURN_LURED, delta)
	if far > 30.0:
		f.at += Vector2.from_angle(f.angle) * f.speed * maxf(cos(off), 0.15) * delta
	else:
		f.at = f.at.move_toward(to, f.speed * delta)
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
	f.struck = -1.0
	f.fright = 0.0
	f.wary = 0.0
	f.spin = 0.0
	f.size = _roll_size(f.kind)
	f.speed = PACE[f.kind]
	_decide(f)
	f.lane = f.home_lane
	f.at = _spot(f, _unseen(f, heroes))
	var far: float = f.home - _s(f)
	if absf(far) > 1.0:
		f.way = signf(far)
		f.mind = maxf(f.mind, absf(far) / PACE[f.kind])  # it does come in
	if _follows(f) or (f.leader != null and f.leader.is_alive() and not f.leader.called \
			and f.leader.lane == f.lane and not _near(_beside(f), heroes, UNSEEN)):
		f.at = _beside(f)  # the group comes in together
		f.way = f.leader.way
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
				# Not all from the same place.
				var on: float = s + dir * dice.randf_range(0.0, 150.0)
				var free: bool = on >= _first(f) and on <= _last(f) - 100.0 \
					and not _near(_spot(f, on), heroes, UNSEEN)
				return on if free else s
	return f.home


## The fish near [param at] dart away from it.
func scare(at: Vector2, radius: float) -> void:
	for f: Fish in fish:
		if not f.called and f.is_alive() and f.at.distance_to(at) < radius:
			_frighten(f, at)


## A blow hits [param f]; those around it flee. False when it cannot be hit.
func strike(f: Fish) -> bool:
	if f.called or not f.is_alive():
		return false
	f.struck = 0.0
	f.fright = 0.0
	f.wary = 0.0
	f.spin = 0.0
	scare(f.at, STRUCK_FEAR)
	return true


## Dead in the water: what is left of its speed runs out, and the river has it.
func _drift(f: Fish, delta: float) -> void:
	f.struck += delta
	f.speed *= exp(-4.0 * delta)
	var was: float = f.at.x
	f.at += (Vector2.from_angle(f.angle) * f.speed + _along(f, DEAD_DRIFT)) * delta
	if f.lane == 0.0:
		var mid: float = middle(f.at.x)
		f.at.y = clampf(f.at.y + mid - middle(was), mid - EDGE, mid + EDGE)


## How much of it shows: all of it, until it fades.
static func shown(f: Fish) -> float:
	return clampf((DEAD_TIME - f.struck) / DEAD_FADE, 0.0, 1.0)


func _frighten(f: Fish, from: Vector2) -> void:
	if f.fright <= 0.0:
		var away: float = (f.at - from).y if f.lane != 0.0 else (f.at - from).x
		f.way = 1.0 if away >= 0.0 else -1.0
	f.fright = DART_TIME
	f.wary = dice.randf_range(WARY_MIN, WARY_MAX)


func _swim(f: Fish, delta: float) -> void:
	var s: float = _s(f)
	var pace: float = PACE[f.kind]
	f.mind -= delta
	if f.fright > 0.0:
		f.fright -= delta
		pace = DART
	elif f.wary > 0.0:
		# The fright is over: on the same way, slower and slower.
		f.wary -= delta
		pace *= 0.6
	elif _follows(f):
		_keep_up(f, delta)
		return
	elif f.mind <= 0.0:
		_decide(f)
	if s <= _first(f):
		f.way = 1.0
	elif s >= _last(f) and f.lane == 0.0 and f.way > 0.0:
		_turn_south(f)
		s = _s(f)
	# Now and then it rests, its head against the current, as fish do.
	if f.fright <= 0.0 and f.wary <= 0.0 and f.way < 0.0 and f.mind < 3.0:
		pace *= 0.3
	_go(f, _spot(f, s + 40.0 * f.way), pace, delta)
	if f.lane != 0.0 and f.way < 0.0 and s > MOUTH and f.at.y <= MOUTH and dice.randf() < TURN_IN:
		f.lane = 0.0  # up the shallow river


## Out of the shallow river into the east river, and down it.
func _turn_south(f: Fish) -> void:
	f.lane = EAST_LANES[dice.randi() % EAST_LANES.size()]
	f.way = 1.0
	f.mind = maxf(f.mind, 10.0)


## True while it swims with its leader: both calm, and not too far apart.
static func _follows(f: Fish) -> bool:
	var l: Fish = f.leader
	return l != null and l.lane == f.lane and not l.called and l.is_alive() and l.fright <= 0.0 and l.wary <= 0.0 \
		and f.at.distance_to(l.at) < 200.0


## Beside its leader. It looks ahead of its place there and swims faster or
## slower to reach it, so it never turns round for a place it has overshot.
func _keep_up(f: Fish, delta: float) -> void:
	var l: Fish = f.leader
	f.way = l.way
	var place: Vector2 = _beside(f)
	var behind: float = (place - f.at).dot(_along(f, f.way))
	var pace: float = clampf(l.speed + behind * 0.7, PACE[f.kind] * 0.25, PACE[f.kind] * 1.9)
	_go(f, place + _along(f, f.way) * (40.0 + maxf(-behind, 0.0)), pace, delta)


## On towards [param goal], nose first. What goes round, goes slowly.
func _go(f: Fish, goal: Vector2, pace: float, delta: float) -> void:
	var scared: bool = f.fright > 0.0
	var off: float = _steer(f, goal, TURN_FRIGHT if scared else TURN, delta,
		EASE_FRIGHT if scared else EASE)
	var want: float = pace * maxf(cos(off), BOW)
	if want > f.speed:
		f.speed = move_toward(f.speed, want, (900.0 if scared else 30.0) * delta)
	else:
		f.speed = lerpf(want, f.speed, exp(-GLIDE * delta))
	var was: Vector2 = f.at
	f.at += Vector2.from_angle(f.angle) * f.speed * delta
	if f.lane == 0.0:
		var mid: float = middle(f.at.x)
		# Its nose at the bank, it nearly stands until it has turned.
		if absf(f.at.y - mid) > EDGE and (f.at.y - mid) * sin(f.angle) > 0.0:
			f.speed *= maxf(cos(f.angle) * cos(f.angle), 0.3)
		f.at.y = clampf(f.at.y, mid - EDGE, mid + EDGE)
		f.at = was + (f.at - was).limit_length(f.speed * delta)
	f.beat += delta * _beats(f)


## How fast the tail beats: also in a turn, and slower on a big fish.
static func _beats(f: Fish) -> float:
	return (2.5 + f.speed / 14.0 + absf(f.spin) * 0.6) / sqrt(f.size)


## Turns its nose towards [param goal], gently into the turn and out of it, at
## [param most] radians a second. Returns how far it still has to turn.
static func _steer(f: Fish, goal: Vector2, most: float, delta: float,
		ease_by: float = EASE) -> float:
	var off: float = angle_difference(f.angle, (goal - f.at).angle())
	# Straight behind it, left and right are the same: it stays with one.
	if absf(off) > 2.4:
		var turning: float = f.spin
		if absf(turning) < 0.1:
			turning = off if f.lane != 0.0 else (middle(f.at.x) - f.at.y) * cos(f.angle)
		if turning * off < 0.0:
			off += TAU * signf(turning)
	f.spin = move_toward(f.spin, clampf(off * ease_by, -most, most),
		most * (5.0 if ease_by == EASE else 12.0) * delta)
	f.angle = wrapf(f.angle + f.spin * delta, -PI, PI)
	return off


func _roll_size(kind: StringName) -> float:
	var roll: float = dice.randf()
	return lerpf(SIZES[kind].x, SIZES[kind].y, roll * sqrt(roll))


func _decide(f: Fish) -> void:
	f.mind = dice.randf_range(4.0, 11.0)
	f.side = dice.randf_range(-1.0, 1.0)
	if dice.randf() < TURN_BACK:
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
	return SOUTH_END if f.lane != 0.0 else RiverCourse.EAST.x + 14.0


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
