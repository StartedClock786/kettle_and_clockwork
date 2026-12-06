class_name RunnerBrain
extends RefCounted
## The Loot Runner's mind (the Panicked Tax Auditor, Slice 2 plan section
## 4.7). Pure: positions in, a velocity out.
##
## States:
## - [constant State.IDLE]: wanders slowly between points within
##   [member wander_radius] of [member home] until a player comes within
##   [member spot_radius] (inclusive) of him. Then he is spotted.
## - [constant State.FLEEING]: runs straight away from the nearest player at
##   [member flee_speed] for [member run_time] seconds ...
## - [constant State.STUMBLING]: ... then stops for [member stumble_time]
##   seconds (pants, fully hittable), then runs again, and so on.
## - [constant State.ESCAPED]: [member escape_time] seconds after he was first
##   spotted he vanishes (from fleeing or stumbling). Final.
## - [constant State.CAUGHT]: killed by a hero ([method catch]). Final.
##
## Once spotted he never goes back to idle. Walls are the caller's business
## (the body slides along them, so corners trap him).

enum State { IDLE, FLEEING, STUMBLING, ESCAPED, CAUGHT }

## Emitted once, when a player first comes within [member spot_radius].
signal spotted
## Emitted once, when the escape time runs out.
signal escaped
## Emitted on every state change.
signal state_changed(state: State)

## Tolerance for summed time steps (60 steps of 1/60 s may land a hair short).
const EPS: float = 1e-6
## Idle wander speed, px/s (a slow amble, not tunable in the plan).
const WANDER_SPEED: float = 40.0
## Idle pause at each wander point, s.
const WANDER_PAUSE: float = 0.8
## Spread of the wander points around home.
const GOLDEN_ANGLE: float = 2.399963
## Wander points sit at this fraction of [member wander_radius], so the
## straight walk between two of them stays inside the radius.
const WANDER_REACH: float = 0.75

var spot_radius: float = 220.0
var flee_speed: float = 175.0
var run_time: float = 2.2
var stumble_time: float = 0.9
var escape_time: float = 14.0
var wander_radius: float = 60.0

## His spawn point; idle wander stays around it.
var home: Vector2 = Vector2.ZERO
var state: State = State.IDLE
## Seconds since first spotted (counts while fleeing or stumbling).
var since_spotted: float = 0.0
## Seconds into the current run or stumble.
var phase_time: float = 0.0
## The last direction he fled in (kept when a player stands on him).
var flee_dir: Vector2 = Vector2.RIGHT

var _wander_index: int = 0
var _pause: float = 0.0


func _init(p_home: Vector2 = Vector2.ZERO) -> void:
	home = p_home


func is_idle() -> bool:
	return state == State.IDLE


## True while spotted and still in the field (fleeing or stumbling).
func is_active() -> bool:
	return state == State.FLEEING or state == State.STUMBLING


## True once he escaped or was caught.
func is_gone() -> bool:
	return state == State.ESCAPED or state == State.CAUGHT


func is_stumbling() -> bool:
	return state == State.STUMBLING


## A hero caught (killed) him. No effect once he is gone.
func catch() -> void:
	if is_gone():
		return
	_set_state(State.CAUGHT)


## The index of the position in [param players] nearest to [param from], or
## -1 when there are none.
static func nearest_index(from: Vector2, players: Array[Vector2]) -> int:
	var best: int = -1
	var best_d: float = INF
	for i: int in players.size():
		var d: float = from.distance_squared_to(players[i])
		if d < best_d:
			best_d = d
			best = i
	return best


## The unit direction straight away from the nearest player, or
## [param fallback] when there is none or one stands exactly on him.
static func away_from_nearest(from: Vector2, players: Array[Vector2],
		fallback: Vector2 = Vector2.RIGHT) -> Vector2:
	var i: int = nearest_index(from, players)
	if i < 0:
		return fallback
	var away: Vector2 = from - players[i]
	return away.normalized() if not away.is_zero_approx() else fallback


## True when a player is within [member spot_radius] (inclusive) of
## [param from].
func sees_player(from: Vector2, players: Array[Vector2]) -> bool:
	var i: int = nearest_index(from, players)
	return i >= 0 and from.distance_to(players[i]) <= spot_radius + EPS


## One tick. [param at] is his position, [param players] every player's.
## Returns his velocity (px/s) for this tick.
func tick(delta: float, at: Vector2, players: Array[Vector2]) -> Vector2:
	match state:
		State.IDLE:
			if sees_player(at, players):
				_set_state(State.FLEEING)
				since_spotted = 0.0
				phase_time = 0.0
				spotted.emit()
				return _flee(delta, at, players)
			return _wander(delta, at)
		State.FLEEING, State.STUMBLING:
			return _flee(delta, at, players)
		_:
			return Vector2.ZERO


func _flee(delta: float, at: Vector2, players: Array[Vector2]) -> Vector2:
	since_spotted += delta
	if since_spotted >= escape_time - EPS:
		_set_state(State.ESCAPED)
		escaped.emit()
		return Vector2.ZERO
	phase_time += delta
	if state == State.FLEEING and phase_time >= run_time - EPS:
		phase_time -= run_time
		_set_state(State.STUMBLING)
	elif state == State.STUMBLING and phase_time >= stumble_time - EPS:
		phase_time -= stumble_time
		_set_state(State.FLEEING)
	if state == State.STUMBLING:
		return Vector2.ZERO
	flee_dir = away_from_nearest(at, players, flee_dir)
	return flee_dir * flee_speed


## The current idle wander point.
func wander_point() -> Vector2:
	if _wander_index == 0:
		return home
	return home + Vector2.from_angle(GOLDEN_ANGLE * _wander_index) \
			* wander_radius * WANDER_REACH


func _wander(delta: float, at: Vector2) -> Vector2:
	if _pause > 0.0:
		_pause -= delta
		return Vector2.ZERO
	var to: Vector2 = wander_point() - at
	if to.length() <= WANDER_SPEED * delta + EPS:
		_wander_index += 1
		_pause = WANDER_PAUSE
		return to / delta if delta > 0.0 else Vector2.ZERO
	return to.normalized() * WANDER_SPEED


func _set_state(s: State) -> void:
	if s == state:
		return
	state = s
	state_changed.emit(s)
