class_name TonicBelt
extends RefCounted
## The carried tonics. Slice 4.5 plan sections 2 and 4.6: a small save-wide
## stack, drunk one at a time with a short gap between drinks. A drink that
## would do nothing is refused and keeps the tonic. Pure rules; the count
## lives in the save and is passed in.

## The most tonics carried.
var cap: int = 3
## Seconds between two drinks of one player.
var gap: float = 1.0
## The share of max HP a drink heals.
var heal: float = 0.35
## Seconds until this player may drink again.
var wait: float = 0.0


func step(delta: float) -> void:
	wait = maxf(wait - maxf(delta, 0.0), 0.0)


## True if a hero at [param hp] of [param max_hp] can drink one of
## [param count] tonics now: one is carried, the gap is over, and the hero is
## standing and hurt.
func can_drink(count: int, hp: float, max_hp: float) -> bool:
	return count > 0 and wait <= 0.0 and hp > 0.0 and hp < max_hp


## Drinks one: starts the gap and returns the HP it restores (before the
## clamp to max HP), or 0 when it is refused.
func drink(count: int, hp: float, max_hp: float) -> float:
	if not can_drink(count, hp, max_hp):
		return 0.0
	wait = gap
	return max_hp * heal


## True if one more can be bought on top of [param count].
func has_room(count: int) -> bool:
	return count < cap
