class_name CampLevels
extends RefCounted
## The shared Campfire level. Slice 4.5 plan section 4.4: one level for every
## Campfire. Level 2, Banked Embers: standing near a discovered Campfire
## heals a share of max HP, once per Campfire until the next rest. Level 3,
## Something Warm: a rest tops an empty tonic belt up to one. Pure rules.

const FIRST: int = 1
const LAST: int = 3


static func clamped(level: int) -> int:
	return clampi(level, FIRST, LAST)


## The price of the next Campfire level, or 0 at the last.
static func next_price(level: int, level_2_price: int, level_3_price: int) -> int:
	match clamped(level):
		1:
			return level_2_price
		2:
			return level_3_price
	return 0


static func has_embers(level: int) -> bool:
	return level >= 2


static func has_free_tonic(level: int) -> bool:
	return level >= 3


## HP Banked Embers give a hero with [param max_hp] over [param delta]
## seconds, when they have given [param given] already: [param fraction] of
## max HP in all, spread over [param seconds] (0 = at once).
static func embers_heal(max_hp: float, given: float, delta: float, fraction: float,
		seconds: float) -> float:
	var total: float = max_hp * fraction
	var left: float = maxf(total - given, 0.0)
	if seconds <= 0.0:
		return left
	return minf(left, total * maxf(delta, 0.0) / seconds)


## Tonics carried after a rest at Campfire level [param level].
static func tonics_after_rest(level: int, tonics: int) -> int:
	return maxi(tonics, 1) if has_free_tonic(level) else tonics
