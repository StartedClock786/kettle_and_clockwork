class_name AimState
extends RefCounted
## Tracks where a player is aiming. Aim keys win and are snapped to 8 ways.
## With no aim key held, aim falls back to the last direction moved.

## Last non-zero movement direction (unit length).
var last_move: Vector2 = Vector2.RIGHT
## Current aim direction (unit length).
var aim: Vector2 = Vector2.RIGHT


func _init(initial_dir: Vector2 = Vector2.RIGHT) -> void:
	if not initial_dir.is_zero_approx():
		last_move = initial_dir.normalized()
		aim = last_move


## Call once per tick with this tick's inputs. Returns the aim direction.
func update(move_input: Vector2, aim_input: Vector2) -> Vector2:
	if not move_input.is_zero_approx():
		last_move = move_input.normalized()
	if not aim_input.is_zero_approx():
		aim = AimUtil.snap_8(aim_input)
	else:
		aim = last_move
	return aim
