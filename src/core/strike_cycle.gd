class_name StrikeCycle
extends RefCounted
## A player attack's timing: a short wind-up, then an active window while the
## hitbox is on, then idle. The attack interval is a separate Cooldown owned by
## the hero (HeroSlot.attack_cd). Time is injected through [method tick]; the
## tick that starts an attack counts as its first wind-up tick.

enum State { IDLE, WINDUP, ACTIVE }

## The wind-up ended: turn the hitbox on.
signal strike_started
## The active window ended: turn the hitbox off.
signal strike_ended

const EPSILON: float = 0.000001

var state: State = State.IDLE
var windup_time: float = 0.1
var active_time: float = 0.12

var _timer: float = 0.0


func _init(p_windup: float = 0.1, p_active: float = 0.12) -> void:
	windup_time = p_windup
	active_time = p_active


func is_idle() -> bool:
	return state == State.IDLE


## Starts an attack. Returns false (and changes nothing) unless idle.
func start() -> bool:
	if state != State.IDLE:
		return false
	state = State.WINDUP
	_timer = windup_time
	return true


func tick(delta: float) -> void:
	match state:
		State.WINDUP:
			_timer -= delta
			if _timer <= EPSILON:
				state = State.ACTIVE
				_timer = active_time
				strike_started.emit()
		State.ACTIVE:
			_timer -= delta
			if _timer <= EPSILON:
				state = State.IDLE
				strike_ended.emit()


## Stops any attack at once. Emits [signal strike_ended] if the hitbox was on.
func cancel() -> void:
	var was_active: bool = state == State.ACTIVE
	state = State.IDLE
	_timer = 0.0
	if was_active:
		strike_ended.emit()
