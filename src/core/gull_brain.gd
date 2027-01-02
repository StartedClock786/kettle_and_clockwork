class_name GullBrain
extends RefCounted
## A seagull's mind (Missing Art doc, "Street animals"). Pure: time and where the
## others are is passed in, a place, a height and a pose come out. For looks only.
##
## It sits on one of its [Perch]es, looks about and screeches, and after a while
## flies over to another. Anyone who comes close sends it up at once: a hero or
## an awake enemy wherever it sits, a citizen or a cat only when it is on the
## ground. It does not come down where somebody is, as long as it has a place
## where nobody is. It never walks: no walk is painted.
##
## Its dice are its own: they never touch the game's random numbers.

enum State { SIT, FLY }

const SPEED: float = 190.0
## Off in a fright.
const FAST: float = 270.0
## It takes off and lands slower, over this many px.
const EASE_WAY: float = 90.0
const EASE_SHARE: float = 0.45
## How high it climbs over the line between two perches: a share of the way.
const CLIMB: float = 0.3
const CLIMB_MIN: float = 40.0
const CLIMB_MAX: float = 120.0
## How far its way bends to the side, at most: a share of the way.
const BEND: float = 0.22
## It flies off from a hero or an enemy this close, and from a citizen or a cat.
const SHY: float = 90.0
const SHY_WALKER: float = 44.0
## A perch is free when they are this much further off.
const ROOM: float = 1.4
## It keeps an eye on a hero this close.
const NOTICES: float = 190.0
const CRY: float = 0.5
const CRY_GAP: float = 0.22


class Perch:
	var at: Vector2
	## How high over [member at] it sits: 0 is on the ground.
	var height: float
	## 1 or -1: the way it looks when it has landed.
	var look: float

	func _init(p_at: Vector2, p_height: float = 0.0, p_look: float = 1.0) -> void:
		at = p_at
		height = p_height
		look = p_look


var perches: Array[Perch] = []
## The perch it sits on or flies to.
var target: int = 0
var state: State = State.SIT
## Its spot on the ground, and how high it is over it.
var pos: Vector2
var height: float = 0.0
## Its motion over the ground, px/s.
var velocity: Vector2
var look: float = 1.0
## 0 to 1: how far it has come on its way.
var way: float = 0.0
var dice := RandomNumberGenerator.new()

var _from: Vector2
var _from_height: float
var _over: Vector2
var _long: float = 1.0
var _climb: float = 0.0
var _speed: float = SPEED
var _stay: float = 0.0
## What it does while it sits: [pose, seconds], one after the other.
var _acts: Array[Array] = []
## A blow that frightened it: where, how far that reaches, and for how long.
var _blow: Vector2
var _blow_reach: float = 0.0
var _blow_time: float = 0.0


func _init(p_perches: Array[Perch] = []) -> void:
	dice.randomize()
	perches = p_perches
	if not perches.is_empty():
		_land()


## &"cry", &"fly" or empty: it just stands.
func pose() -> StringName:
	if state == State.FLY:
		return &"fly"
	return _acts[0][0] if not _acts.is_empty() else &""


func is_climbing() -> bool:
	return state == State.FLY and way < 0.35


func on_ground() -> bool:
	return state == State.SIT and height == 0.0


## A blow landed at [param at]: up, and for [param calm_time] seconds not back to
## anywhere within [param reach] of it.
func frighten(at: Vector2, reach: float, calm_time: float) -> void:
	_blow = at
	_blow_reach = reach
	_blow_time = calm_time


## One tick. [param shy_of] are the heroes and awake enemies, [param walkers] the
## citizens and cats.
func step(delta: float, shy_of: Array[Vector2] = [], walkers: Array[Vector2] = []) -> void:
	velocity = Vector2.ZERO
	if perches.size() < 2:
		return
	_blow_time = maxf(_blow_time - delta, 0.0)
	if state == State.SIT:
		_sit(delta, shy_of, walkers)
	else:
		_fly(delta, shy_of, walkers)


# --- sitting ---

func _sit(delta: float, shy_of: Array[Vector2], walkers: Array[Vector2]) -> void:
	if not _is_free(target, shy_of, walkers, 1.0):
		_take_off(_pick(shy_of, walkers), FAST)
		return
	_stay -= delta
	if _stay <= 0.0:
		_take_off(_pick(shy_of, walkers), SPEED)
		return
	var near: float = NOTICES
	for at: Vector2 in shy_of:
		if pos.distance_to(at) < near:
			near = pos.distance_to(at)
			if absf(at.x - pos.x) > 8.0:
				look = signf(at.x - pos.x)
	_acts[0][1] -= delta
	if _acts[0][1] <= 0.0:
		_acts.pop_front()
		if _acts.is_empty():
			_idle(near == NOTICES)


## What it does next: turn round, screech, or nothing.
func _idle(may_turn: bool) -> void:
	var what: float = dice.randf()
	if what < 0.35 and may_turn:
		look = -look
	elif what < 0.75:
		for i: int in dice.randi_range(2, 4):
			_acts.append([&"cry", CRY])
			_acts.append([&"", CRY_GAP])
	_acts.append([&"", dice.randf_range(1.5, 5.0)])


func _land() -> void:
	var p: Perch = perches[target]
	state = State.SIT
	pos = p.at
	height = p.height
	look = p.look
	_stay = dice.randf_range(10.0, 26.0)
	_acts = [[&"", dice.randf_range(0.8, 3.0)]]


# --- flying ---

func _take_off(to: int, speed: float) -> void:
	state = State.FLY
	target = to
	way = 0.0
	_speed = speed
	_from = pos
	_from_height = height
	var line: Vector2 = perches[to].at - pos
	_long = maxf(line.length(), 1.0)
	_climb = clampf(_long * CLIMB, CLIMB_MIN, CLIMB_MAX)
	_over = pos + line / 2.0 + line.orthogonal() * dice.randf_range(-BEND, BEND)


func _fly(delta: float, shy_of: Array[Vector2], walkers: Array[Vector2]) -> void:
	if not _is_free(target, shy_of, walkers, 1.0):
		var other: int = _pick(shy_of, walkers)
		if _is_free(other, shy_of, walkers, ROOM):
			_take_off(other, _speed)
	var ease_in: float = clampf(minf(way, 1.0 - way) * _long / EASE_WAY, 0.0, 1.0)
	way = minf(way + _speed * lerpf(EASE_SHARE, 1.0, ease_in) * delta / _long, 1.0)
	var before: Vector2 = pos
	var to: Perch = perches[target]
	pos = _from.lerp(_over, way).lerp(_over.lerp(to.at, way), way)
	height = lerpf(_from_height, to.height, smoothstep(0.0, 1.0, way)) + _climb * 4.0 * way * (1.0 - way)
	velocity = (pos - before) / delta if delta > 0.0 else Vector2.ZERO
	if absf(velocity.x) > 5.0:
		look = signf(velocity.x)
	if way >= 1.0:
		_land()


# --- where to ---

func _is_free(index: int, shy_of: Array[Vector2], walkers: Array[Vector2], room: float) -> bool:
	var p: Perch = perches[index]
	if _blow_time > 0.0 and p.at.distance_to(_blow) <= _blow_reach:
		return false
	if _nearest(p.at, shy_of) < SHY * room:
		return false
	return p.height > 0.0 or _nearest(p.at, walkers) >= SHY_WALKER * room


## Any other perch where nobody is; if there is none, the one furthest from
## everybody.
func _pick(shy_of: Array[Vector2], walkers: Array[Vector2]) -> int:
	var free: Array[int] = []
	var best: int = (target + 1) % perches.size()
	var best_d: float = -1.0
	for i: int in perches.size():
		if i == target:
			continue
		if _is_free(i, shy_of, walkers, ROOM):
			free.append(i)
		var d: float = _nearest(perches[i].at, shy_of)
		if d > best_d:
			best_d = d
			best = i
	return free[dice.randi_range(0, free.size() - 1)] if not free.is_empty() else best


static func _nearest(at: Vector2, points: Array[Vector2]) -> float:
	var out: float = INF
	for p: Vector2 in points:
		out = minf(out, at.distance_to(p))
	return out
