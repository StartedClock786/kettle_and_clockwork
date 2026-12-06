class_name BurrowCycle
extends RefCounted
## The Digger's rhythm (plan section 4.4): burrowed (moving underground,
## invulnerable and untargetable), then a telegraph once it is within reach of
## its target (the mound flashes red), then it surfaces with a pop-up strike
## and stays up, vulnerable, for a while, then burrows again. Time is injected
## through [method tick].
##
## The strike happens only on surfacing, so the Digger attacks at most once per
## surfacing. Timings follow MeleeCycle: the tick that starts a phase does not
## count toward it.

enum State { BURROWED, TELEGRAPH, SURFACED }

## The mound stopped and the telegraph began.
signal telegraph_started
## The Digger surfaced: the pop-up strike's hitbox should turn on.
signal surfaced
## The strike window ended: the hitbox should turn off.
signal strike_ended
## Back underground.
signal burrowed

const EPSILON: float = 0.000001

var state: State = State.BURROWED
var telegraph_time: float = 0.5
var surfaced_time: float = 2.5
## How long the pop-up strike's hitbox stays on after surfacing.
var strike_time: float = 0.12
## Strikes started since the last surfacing (0 or 1).
var strikes_this_surfacing: int = 0

var _timer: float = 0.0
var _strike_timer: float = 0.0


func _init(p_telegraph: float = 0.5, p_surfaced: float = 2.5, p_strike: float = 0.12) -> void:
	telegraph_time = p_telegraph
	surfaced_time = p_surfaced
	strike_time = p_strike


## [param in_reach] is true while the target is within the surface trigger
## distance. It only matters while burrowed: a telegraph always runs to the end.
func tick(delta: float, in_reach: bool) -> void:
	match state:
		State.BURROWED:
			if in_reach:
				state = State.TELEGRAPH
				_timer = telegraph_time
				telegraph_started.emit()
		State.TELEGRAPH:
			_timer -= delta
			if _timer <= EPSILON:
				state = State.SURFACED
				_timer = surfaced_time
				_strike_timer = strike_time
				strikes_this_surfacing = 1
				surfaced.emit()
		State.SURFACED:
			if _strike_timer > 0.0:
				_strike_timer -= delta
				if _strike_timer <= EPSILON:
					_strike_timer = 0.0
					strike_ended.emit()
			_timer -= delta
			if _timer <= EPSILON:
				_end_strike()
				state = State.BURROWED
				_timer = 0.0
				strikes_this_surfacing = 0
				burrowed.emit()


## True only while surfaced: the one state in which the Digger can be hit,
## targeted by aim-assist, or picked by a ricochet.
func is_exposed() -> bool:
	return state == State.SURFACED


## True while the Digger is not moving (telegraphing or surfaced).
func is_planted() -> bool:
	return state != State.BURROWED


## True while the pop-up strike's hitbox should be on.
func is_striking() -> bool:
	return state == State.SURFACED and _strike_timer > 0.0


## 0 at the start of the telegraph, 1 at its end. 0 outside a telegraph.
func telegraph_progress() -> float:
	if state != State.TELEGRAPH or telegraph_time <= 0.0:
		return 0.0
	return clampf(1.0 - _timer / telegraph_time, 0.0, 1.0)


## Seconds left in the current telegraph or surfacing. 0 while burrowed.
func remaining() -> float:
	return maxf(_timer, 0.0)


## Back underground at once, no signals (used on death and on reset).
func reset() -> void:
	state = State.BURROWED
	_timer = 0.0
	_strike_timer = 0.0
	strikes_this_surfacing = 0


func _end_strike() -> void:
	if _strike_timer > 0.0:
		_strike_timer = 0.0
		strike_ended.emit()
