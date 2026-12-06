class_name Cooldown
extends RefCounted
## A simple cooldown timer driven by [method tick]. Never reads real time.

const READY_EPSILON: float = 0.000001

var duration: float = 0.0
var remaining: float = 0.0


func _init(p_duration: float = 0.0) -> void:
	duration = p_duration


## Starts (or restarts) the cooldown at the full [member duration].
func start() -> void:
	remaining = maxf(duration, 0.0)


func tick(delta: float) -> void:
	remaining = maxf(remaining - delta, 0.0)
	# Snap float dust to zero, so N ticks of 1/N seconds never leave a cooldown
	# one tick late.
	if remaining < READY_EPSILON:
		remaining = 0.0


func is_ready() -> bool:
	return remaining <= 0.0


## Fraction of the cooldown still remaining: 1.0 right after [method start],
## 0.0 when ready. A zero-length cooldown is always 0.0.
func fraction() -> float:
	if duration <= 0.0:
		return 0.0
	return clampf(remaining / duration, 0.0, 1.0)


## Makes the cooldown ready immediately.
func reset() -> void:
	remaining = 0.0
