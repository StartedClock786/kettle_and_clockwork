class_name ShieldState
extends RefCounted
## A directional shield that can be intact or temporarily broken.

## Unit vector the shield faces.
var facing: Vector2 = Vector2.RIGHT
## Seconds of broken state left. 0 means intact.
var broken_remaining: float = 0.0
## Front arc is +/- this many degrees around [member facing].
var arc_half_angle_deg: float = 60.0
## Lowered on purpose (the Tax Collector's filing window, Slice 3 section
## 4.11): it absorbs nothing, but it is not broken and has no timer.
var lowered: bool = false

const ANGLE_EPSILON: float = 0.00001


func _init(p_facing: Vector2 = Vector2.RIGHT, p_arc_half_angle_deg: float = 60.0) -> void:
	facing = p_facing.normalized() if not p_facing.is_zero_approx() else Vector2.RIGHT
	arc_half_angle_deg = p_arc_half_angle_deg


func tick(delta: float) -> void:
	broken_remaining = maxf(broken_remaining - delta, 0.0)


## Turns [member facing] toward [param target_dir] by at most
## [param max_step_deg] degrees, taking the shorter way round. A zero
## direction leaves the facing alone. Never overshoots.
func turn_toward(target_dir: Vector2, max_step_deg: float) -> void:
	if target_dir.is_zero_approx() or max_step_deg <= 0.0:
		return
	var goal: Vector2 = target_dir.normalized()
	var diff: float = facing.angle_to(goal)
	var max_step: float = deg_to_rad(max_step_deg)
	if absf(diff) <= max_step + ANGLE_EPSILON:
		facing = goal
	else:
		facing = facing.rotated(signf(diff) * max_step).normalized()


func is_broken() -> bool:
	return broken_remaining > 0.0


## Intact and raised: neither broken nor [member lowered].
func is_up() -> bool:
	return not is_broken() and not lowered


## Breaks the shield for [param duration] seconds. (Named break_shield because
## "break" is a reserved word in GDScript.) Re-breaking restarts the timer.
func break_shield(duration: float) -> void:
	broken_remaining = maxf(duration, 0.0)


## True when a hit coming from [param hit_dir] lands on the intact front arc.
## [param hit_dir] points from the shield owner toward the attacker. The arc
## boundary (exactly the half-angle) counts as front. A broken or lowered
## shield never absorbs.
func absorbs(hit_dir: Vector2) -> bool:
	if not is_up() or hit_dir.is_zero_approx():
		return false
	var angle: float = absf(facing.angle_to(hit_dir))
	return angle <= deg_to_rad(arc_half_angle_deg) + ANGLE_EPSILON
