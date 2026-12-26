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


## Changes max HP (Slice 4.5 plan section 4.6). A rise gives a standing hero
## that much HP at once and leaves a downed one down; a drop only takes what
## no longer fits. Nothing happens when it stays the same.
func set_max(new_max: float) -> void:
	var target: float = maxf(new_max, 0.0)
	if target == max_hp:
		return
	var gained: float = target - max_hp
	var standing: bool = not is_dead()
	max_hp = target
	if gained > 0.0 and standing:
		current += gained
	current = minf(current, max_hp)


func heal_full() -> void:
	current = max_hp


func is_dead() -> bool:
	return current <= 0.0


## Current HP as a 0..1 fraction of max.
func fraction() -> float:
	if max_hp <= 0.0:
		return 0.0
	return clampf(current / max_hp, 0.0, 1.0)
