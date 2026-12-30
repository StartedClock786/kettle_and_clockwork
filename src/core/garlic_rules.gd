class_name GarlicRules
extends RefCounted
## Garlic, the enemy attribute that counters the Vampire (Slice 3 plan
## section 4.5). Pure: one instance per player rig holds that rig's garlic
## state; the static helpers decide the rules.
##
## - Ring (garlic chasers and Heavies): a 72 px floor ring around the
##   carrier. While the Vampire stands inside any ring her life-steal is
##   multiplied by [member GarlicTuning.ring_lifesteal_mult] (0).
## - Bullets (garlic Shooters): a hit blocks her bleed from being applied for
##   [member GarlicTuning.bullet_bleed_block_time] (3 s). Stacks already on
##   enemies keep ticking.
## - Censer (Garlic-Censer Monks): a 96 px cloud. Inside it she takes
##   [member GarlicTuning.censer_damage_taken_mult] (x1.2) damage; several
##   clouds do not stack.
##
## Every effect applies to the Vampire only. A ring or cloud exists only
## while its carrier is alive; nothing lingers.

## What garlic an enemy carries ([member Enemy.garlic]).
enum Kind { NONE, RING, BULLETS, CENSER }

## The hero garlic affects.
const AFFECTED_HERO: StringName = &"vampire"

## Effect names, for the icons over the Vampire and the F2 overlay.
const EFFECT_RING: StringName = &"ring"
const EFFECT_BULLETS: StringName = &"bullets"
const EFFECT_CENSER: StringName = &"censer"

## True when the rig stood inside at least one ring at the last [method update].
var in_ring: bool = false
## True when the rig stood inside at least one censer cloud at the last
## [method update].
var in_cloud: bool = false
## Seconds left during which the Vampire's bleed cannot be applied.
var bleed_block_remaining: float = 0.0


## True when garlic affects the hero [param hero_id].
static func affects(hero_id: StringName) -> bool:
	return hero_id == AFFECTED_HERO


## True when [param pos] lies inside (or on the edge of) a circle of
## [param radius] around any of [param centers].
static func inside_any(pos: Vector2, centers: Array[Vector2], radius: float) -> bool:
	var r2: float = radius * radius
	for c: Vector2 in centers:
		if pos.distance_squared_to(c) <= r2:
			return true
	return false


## Re-reads where the rig stands: [param rings] and [param clouds] are the
## centers of every live ring and censer cloud.
func update(pos: Vector2, rings: Array[Vector2], clouds: Array[Vector2],
		tuning: GarlicTuning) -> void:
	in_ring = inside_any(pos, rings, tuning.ring_radius)
	in_cloud = inside_any(pos, clouds, tuning.censer_radius)


## Advances the bleed block.
func tick(delta: float) -> void:
	bleed_block_remaining = maxf(bleed_block_remaining - delta, 0.0)


## A garlic bullet hit the hero [param hero_id]: the Vampire's bleed is
## blocked for the full block time (a new hit restarts it). Nothing for any
## other hero.
func bullet_hit(hero_id: StringName, tuning: GarlicTuning) -> void:
	if affects(hero_id):
		bleed_block_remaining = maxf(tuning.bullet_bleed_block_time, 0.0)


## Life-steal multiplier for [param hero_id] now.
func lifesteal_mult(hero_id: StringName, tuning: GarlicTuning) -> float:
	if affects(hero_id) and in_ring:
		return tuning.ring_lifesteal_mult
	return 1.0


## Damage taken multiplier for [param hero_id] now (one cloud or several:
## the same).
func damage_taken_mult(hero_id: StringName, tuning: GarlicTuning) -> float:
	if affects(hero_id) and in_cloud:
		return tuning.censer_damage_taken_mult
	return 1.0


## True while [param hero_id]'s bleed may not be applied.
func bleed_blocked(hero_id: StringName) -> bool:
	return affects(hero_id) and bleed_block_remaining > 0.0


## The effects active on [param hero_id] now, in icon order (empty for any
## hero but the Vampire).
func effects(hero_id: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	if not affects(hero_id):
		return out
	if in_ring:
		out.append(EFFECT_RING)
	if bleed_block_remaining > 0.0:
		out.append(EFFECT_BULLETS)
	if in_cloud:
		out.append(EFFECT_CENSER)
	return out


## Clears everything (rest, wipe).
func reset() -> void:
	in_ring = false
	in_cloud = false
	bleed_block_remaining = 0.0
