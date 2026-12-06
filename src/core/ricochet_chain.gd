class_name RicochetChain
extends RefCounted
## The state of one shot's ricochet chain (plan section 4.2). The first hit is
## the shot itself; every bounce after it deals [member damage_mult] times the
## previous hit's damage, up to [member max_bounces] bounces. An enemy is never
## hit twice by the same chain. Targets are chosen by [RicochetPlanner].

## Raw damage of the first hit.
var base_damage: float = 10.0
var max_bounces: int = 1
var damage_mult: float = 0.8
## Bounces done so far (the first hit is not a bounce).
var bounces: int = 0
## Ids of every enemy this chain has hit, in order.
var hit_ids: Array[int] = []


func _init(p_base_damage: float = 10.0, p_max_bounces: int = 1,
		p_damage_mult: float = 0.8) -> void:
	base_damage = p_base_damage
	max_bounces = maxi(p_max_bounces, 0)
	damage_mult = p_damage_mult


## Raw damage of the hit that comes next (the first hit while nothing has been
## hit, then each bounce).
func next_damage() -> float:
	if hit_ids.is_empty():
		return base_damage
	return base_damage * pow(damage_mult, bounces + 1)


## Records a hit on [param id]: the first hit, or a bounce after it.
## Returns the raw damage that hit deals.
func record_hit(id: int) -> float:
	var dealt: float = next_damage()
	if not hit_ids.is_empty():
		bounces += 1
	hit_ids.append(id)
	return dealt


## True while another bounce is allowed (something was hit and bounces remain).
func can_bounce() -> bool:
	return not hit_ids.is_empty() and bounces < max_bounces


## Where the next bounce goes from [param from], or null when the chain is over
## (no bounces left, or no valid enemy within [param bounce_range]).
func next_target(from: Vector2, candidates: Array[TargetInfo],
		bounce_range: float) -> TargetInfo:
	if not can_bounce():
		return null
	return RicochetPlanner.next_target(from, hit_ids, candidates, bounce_range)
