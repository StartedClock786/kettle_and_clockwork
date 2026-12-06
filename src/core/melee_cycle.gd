class_name MeleeCycle
extends RefCounted
## A melee enemy's attack rhythm: chase, then a telegraphed wind-up, then a
## short strike window, with the attack interval counted from the start of one
## attack to the start of the next. Time is injected through [method tick].
##
## An attack commits once the wind-up starts: it still strikes if the target
## moves away, which is what makes it dodgeable.

enum State { CHASE, WINDUP, STRIKE }

## The wind-up (telegraph) began.
signal windup_started
## The wind-up ended and the hitbox should turn on.
signal strike_started
## The strike window ended and the hitbox should turn off.
signal strike_ended

const EPSILON: float = 0.000001

var state: State = State.CHASE
var windup_time: float = 0.4
var active_time: float = 0.12
var interval: Cooldown

var _timer: float = 0.0


func _init(p_windup: float = 0.4, p_active: float = 0.12, p_interval: float = 1.2) -> void:
	windup_time = p_windup
	active_time = p_active
	interval = Cooldown.new(p_interval)


## [param can_attack] is true while the target is close enough to start an attack.
func tick(delta: float, can_attack: bool) -> void:
	interval.tick(delta)
	match state:
		State.CHASE:
			if can_attack and interval.is_ready():
				state = State.WINDUP
				_timer = windup_time
				interval.start()
				windup_started.emit()
		State.WINDUP:
			_timer -= delta
			if _timer <= EPSILON:
				state = State.STRIKE
				_timer = active_time
				strike_started.emit()
		State.STRIKE:
			_timer -= delta
			if _timer <= EPSILON:
				state = State.CHASE
				strike_ended.emit()


## True while winding up or striking: the enemy stands still.
func is_planted() -> bool:
	return state != State.CHASE


## 0 at the start of the wind-up, 1 at the end. 0 outside a wind-up.
func windup_progress() -> float:
	if state != State.WINDUP or windup_time <= 0.0:
		return 0.0
	return clampf(1.0 - _timer / windup_time, 0.0, 1.0)


## Back to chasing with the interval ready (used on death and on reset).
func reset() -> void:
	state = State.CHASE
	_timer = 0.0
	interval.reset()
