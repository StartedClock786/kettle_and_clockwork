class_name ShooterBrain
extends RefCounted
## The Shooter's behaviour (Slice 3 section 4.3), pure: keeps the nearest
## player between [member keep_min] and [member keep_max] px (steps back when
## closer, closes in when farther, strafes slowly in between), and shoots.
##
## A shot: the Shooter stops and glows for [member glow_time]; the aim point
## is the player's position at the start of the glow; at the end of the glow
## it fires exactly one bullet at that point. Shots are
## [member interval] seconds apart, counted from shot to shot: the interval
## restarts when a glow starts, and every glow lasts the same, so a Shooter
## that keeps its target in range fires every [member interval] s. A glow starts
## only while the player is within [member keep_max] (in its band or closer).
##
## Time and positions are injected through [method tick]; nothing here reads
## real time or the scene tree. The strafe direction flips after every shot,
## so the drift is deterministic.

enum State { MOVE, GLOW }

## The glow (telegraph) began; [param aim_point] is where the shot will go.
signal glow_started(aim_point: Vector2)
## The glow ended: fire one bullet at [param aim_point].
signal fired(aim_point: Vector2)

const EPSILON: float = 0.000001

var state: State = State.MOVE
var keep_min: float = 160.0
var keep_max: float = 240.0
var move_speed: float = 60.0
var strafe_speed: float = 30.0
var glow_time: float = 0.5
## Shot-to-shot interval; ready at the start.
var interval: Cooldown = Cooldown.new(2.2)
## Where the current or last glow aims.
var aim_point: Vector2 = Vector2.ZERO
## +1 or -1: which side the strafe drifts to (perpendicular to the player).
var strafe_sign: float = 1.0

var _glow_remaining: float = 0.0


## Copies the live values from [param stats] (call every tick, so tuning
## edits apply at once).
func configure(stats: EnemyStats) -> void:
	keep_min = stats.keep_min
	keep_max = stats.keep_max
	move_speed = stats.move_speed
	strafe_speed = stats.strafe_speed
	glow_time = stats.windup
	interval.duration = stats.attack_interval


## One tick. [param from] is the Shooter's position; [param target] the
## nearest player's position, used only when [param has_target]. Returns this
## tick's velocity in px/s (zero while glowing or without a target).
func tick(delta: float, from: Vector2, target: Vector2, has_target: bool) -> Vector2:
	interval.tick(delta)
	if state == State.GLOW:
		_glow_remaining -= delta
		if _glow_remaining <= EPSILON:
			state = State.MOVE
			_glow_remaining = 0.0
			strafe_sign = -strafe_sign
			fired.emit(aim_point)
		return Vector2.ZERO
	if not has_target:
		return Vector2.ZERO
	var to_target: Vector2 = target - from
	var dist: float = to_target.length()
	if interval.is_ready() and dist <= keep_max + EPSILON:
		state = State.GLOW
		_glow_remaining = maxf(glow_time, 0.0)
		interval.start()
		aim_point = target
		glow_started.emit(aim_point)
		if _glow_remaining <= EPSILON:
			# A zero glow fires on the same tick.
			return tick(0.0, from, target, has_target)
		return Vector2.ZERO
	return desired_velocity(to_target)


## The velocity that keeps the band: away when closer than [member keep_min],
## toward when farther than [member keep_max], a sideways strafe in between.
func desired_velocity(to_target: Vector2) -> Vector2:
	if to_target.is_zero_approx():
		return Vector2.ZERO
	var dist: float = to_target.length()
	var dir: Vector2 = to_target / dist
	if dist < keep_min - EPSILON:
		return -dir * move_speed
	if dist > keep_max + EPSILON:
		return dir * move_speed
	return dir.orthogonal() * strafe_sign * strafe_speed


func is_glowing() -> bool:
	return state == State.GLOW


## 0 at the start of the glow, 1 at its end; 0 outside a glow.
func glow_progress() -> float:
	if state != State.GLOW or glow_time <= 0.0:
		return 0.0
	return clampf(1.0 - _glow_remaining / glow_time, 0.0, 1.0)


## Back to moving with the interval ready (on death, reset or leash).
func reset() -> void:
	state = State.MOVE
	_glow_remaining = 0.0
	interval.reset()
