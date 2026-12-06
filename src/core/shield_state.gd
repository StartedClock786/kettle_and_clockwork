class_name ShieldState
extends RefCounted
## A directional shield that can be intact or temporarily broken.

## Unit vector the shield faces.
var facing: Vector2 = Vector2.RIGHT
## Seconds of broken state left. 0 means intact.
var broken_remaining: float = 0.0
## Front arc is +/- this many degrees around [member facing].
var arc_half_angle_deg: float = 60.0

const ANGLE_EPSILON: float = 0.00001


func _init(p_facing: Vector2 = Vector2.RIGHT, p_arc_half_angle_deg: float = 60.0) -> void:
	facing = p_facing.normalized() if not p_facing.is_zero_approx() else Vector2.RIGHT
	arc_half_angle_deg = p_arc_half_angle_deg


func tick(delta: float) -> void:
	broken_remaining = maxf(broken_remaining - delta, 0.0)


func is_broken() -> bool:
	return broken_remaining > 0.0


## Breaks the shield for [param duration] seconds. (Named break_shield because
## "break" is a reserved word in GDScript.) Re-breaking restarts the timer.
func break_shield(duration: float) -> void:
	broken_remaining = maxf(duration, 0.0)


## True when a hit coming from [param hit_dir] lands on the intact front arc.
## [param hit_dir] points from the shield owner toward the attacker. The arc
## boundary (exactly the half-angle) counts as front. A broken shield never
## absorbs.
func absorbs(hit_dir: Vector2) -> bool:
	if is_broken() or hit_dir.is_zero_approx():
		return false
	var angle: float = absf(facing.angle_to(hit_dir))
	return angle <= deg_to_rad(arc_half_angle_deg) + ANGLE_EPSILON
