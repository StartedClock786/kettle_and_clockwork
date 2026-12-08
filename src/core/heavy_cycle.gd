class_name HeavyCycle
extends RefCounted
## The Heavy's attack rhythm (Slice 3 section 4.4), pure: chase, a long
## telegraphed wind-up, a short slam window, and the stagger.
##
## The interval is counted from the start of one wind-up to the start of the
## next, like [MeleeCycle]. An attack commits once the wind-up starts, so a
## player who steps out of the circle in time is not hit.
##
## [method stagger] (the Brute's charged Shockwave) puts it in STAGGER for
## the given time: a wind-up in progress is cancelled (no slam), a slam window
## in progress is closed, and it stands still until the stagger ends. The
## interval keeps counting through a stagger; a new stagger refreshes the
## time left. Time is injected through [method tick].

enum State { CHASE, WINDUP, SLAM, STAGGER }

## The wind-up (telegraph) began.
signal windup_started
## The wind-up ended: the slam hitbox turns on.
signal slam_started
## The slam window ended (or was cut by a stagger): the hitbox turns off.
signal slam_ended
## A stagger began (also when one is refreshed). [param interrupted] is true
## when it cancelled a wind-up.
signal stagger_started(interrupted: bool)
## The stagger ended; it chases again.
signal stagger_ended

const EPSILON: float = 0.000001

var state: State = State.CHASE
var windup_time: float = 0.9
var active_time: float = 0.12
var stagger_time: float = 1.2
var interval: Cooldown = Cooldown.new(2.5)

var _timer: float = 0.0


## Copies the live values from [param stats] (call every tick, so tuning
## edits apply at once; a wind-up or stagger in progress keeps its time).
func configure(stats: EnemyStats) -> void:
	windup_time = stats.windup
	active_time = stats.attack_active
	stagger_time = stats.stagger_time
	interval.duration = stats.attack_interval


## [param can_attack] is true while the target is close enough to start a
## slam.
func tick(delta: float, can_attack: bool) -> void:
	interval.tick(delta)
	match state:
		State.CHASE:
			if can_attack and interval.is_ready():
				state = State.WINDUP
				_timer = windup_time
				interval.start()
				windup_started.emit()
				if _timer <= EPSILON:
					_start_slam()
		State.WINDUP:
			_timer -= delta
			if _timer <= EPSILON:
				_start_slam()
		State.SLAM:
			_timer -= delta
			if _timer <= EPSILON:
				state = State.CHASE
				_timer = 0.0
				slam_ended.emit()
		State.STAGGER:
			_timer -= delta
			if _timer <= EPSILON:
				state = State.CHASE
				_timer = 0.0
				stagger_ended.emit()


## Staggers for [param duration] seconds (default [member stagger_time]).
## Returns true when it cancelled a wind-up. Nothing for a duration of 0.
func stagger(duration: float = -1.0) -> bool:
	var time: float = stagger_time if duration < 0.0 else duration
	if time <= EPSILON:
		return false
	var interrupted: bool = state == State.WINDUP
	if state == State.SLAM:
		slam_ended.emit()
	state = State.STAGGER
	_timer = time
	stagger_started.emit(interrupted)
	return interrupted


## True while winding up, slamming or staggered: it stands still.
func is_planted() -> bool:
	return state != State.CHASE


func is_staggered() -> bool:
	return state == State.STAGGER


## 0 at the start of the wind-up, 1 at its end; 0 outside a wind-up.
func windup_progress() -> float:
	if state != State.WINDUP or windup_time <= 0.0:
		return 0.0
	return clampf(1.0 - _timer / windup_time, 0.0, 1.0)


## Seconds of stagger left (0 when not staggered).
func stagger_remaining() -> float:
	return _timer if state == State.STAGGER else 0.0


## Back to chasing with the interval ready (on death, reset or leash).
func reset() -> void:
	state = State.CHASE
	_timer = 0.0
	interval.reset()


func _start_slam() -> void:
	state = State.SLAM
	_timer = active_time
	slam_started.emit()
