class_name Health
extends RefCounted
## Hit points clamped to [0, max_hp].

var max_hp: float = 1.0
var current: float = 1.0


func _init(p_max_hp: float = 1.0) -> void:
	max_hp = maxf(p_max_hp, 0.0)
	current = max_hp


## Applies damage. Returns the HP actually removed (never more than current).
## Negative amounts are ignored.
func damage(amount: float) -> float:
	var applied: float = minf(maxf(amount, 0.0), current)
	current -= applied
	return applied


## Restores HP. Returns the HP actually restored (never past max_hp).
## Negative amounts are ignored.
func heal(amount: float) -> float:
	var applied: float = minf(maxf(amount, 0.0), max_hp - current)
	current += applied
	return applied


func heal_full() -> void:
	current = max_hp


func is_dead() -> bool:
	return current <= 0.0


## Current HP as a 0..1 fraction of max.
func fraction() -> float:
	if max_hp <= 0.0:
		return 0.0
	return clampf(current / max_hp, 0.0, 1.0)
