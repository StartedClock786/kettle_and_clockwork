class_name LifeSteal
extends RefCounted
## The Vampire's bite heal (Slice 3 plan section 4.2). Pure.
##
## Only the bite steals life. It heals [code]fraction[/code] of the damage the
## bite dealt (after matchups and any shield), with no cap per fight or per
## time, but never above the hero's max HP. [code]mult[/code] scales it (1 by
## default; chunk 5's garlic ring sets it to 0).


## HP a bite that dealt [param damage_dealt] heals, before the max-HP clamp.
static func amount(damage_dealt: float, fraction: float, mult: float = 1.0) -> float:
	return maxf(damage_dealt, 0.0) * maxf(fraction, 0.0) * maxf(mult, 0.0)


## Heals [param health] for a bite that dealt [param damage_dealt]. Returns
## the HP actually restored (never past max HP, nothing for a downed hero).
static func apply(health: Health, damage_dealt: float, fraction: float,
		mult: float = 1.0) -> float:
	if health == null or health.is_dead():
		return 0.0
	return health.heal(amount(damage_dealt, fraction, mult))
