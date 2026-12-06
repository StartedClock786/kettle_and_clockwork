class_name DashState
extends RefCounted
## A fixed-distance dash with invulnerability and a cooldown. Time is injected
## through [method step]; nothing here reads real time.
##
## The cooldown starts when the dash starts, so a 1.2 s cooldown means 1.2 s
## from the first dash frame to the next allowed dash.

var distance: float = 90.0
var duration: float = 0.15
var cooldown: Cooldown

var _remaining: float = 0.0
var _dir: Vector2 = Vector2.ZERO


func _init(p_distance: float = 90.0, p_duration: float = 0.15, p_cooldown: float = 1.2) -> void:
	distance = p_distance
	duration = p_duration
	cooldown = Cooldown.new(p_cooldown)


func is_dashing() -> bool:
	return _remaining > 0.0


## Invulnerable for the whole dash.
func is_invulnerable() -> bool:
	return is_dashing()


func can_dash() -> bool:
	return cooldown.is_ready() and not is_dashing()


## Starts a dash in [param dir]. Returns false (and does nothing) when the
## cooldown is running, a dash is already active, or [param dir] is zero.
func try_start(dir: Vector2) -> bool:
	if dir.is_zero_approx() or not can_dash():
		return false
	_dir = dir.normalized()
	_remaining = maxf(duration, 0.0001)
	cooldown.start()
	return true


## Ticks the cooldown and advances the dash by [param delta]. Returns this
## step's dash displacement. Use this when nothing else ticks the cooldown.
func step(delta: float) -> Vector2:
	cooldown.tick(delta)
	return advance(delta)


## Advances only the dash motion (the cooldown is NOT ticked, because a party
## ticks every hero's cooldowns itself). Returns this step's displacement, zero
## when not dashing. Only the part of [param delta] still inside the dash
## window moves the player, so the total always equals [member distance].
func advance(delta: float) -> Vector2:
	if not is_dashing():
		return Vector2.ZERO
	var used: float = minf(delta, _remaining)
	_remaining -= used
	if _remaining < 0.000001:
		_remaining = 0.0
	return _dir * (distance / maxf(duration, 0.0001)) * used


## Ends an active dash immediately (for example when the hero is stowed). The
## cooldown keeps running.
func cancel() -> void:
	_remaining = 0.0


func direction() -> Vector2:
	return _dir
