class_name PendingState
extends RefCounted
## *Death and Taxes*' "nobody dies" rule (Slice 4 plan section 4.8 quest 5;
## Side Quests doc, Side Quest 4). Inside the quest's zone (the Impound Vault
## Yard and the top of the Tradesmen's Stair) while stage 2 runs, an enemy
## at 0 HP does not die: it slumps "Pending" for
## [member QuestMinigameTuning.pending_time] seconds, untargetable but
## knockable, then stands again with
## [member QuestMinigameTuning.pending_stand_hp] of its max HP. It is
## finished for good when it is knocked within
## [member QuestMinigameTuning.coffin_cart_radius] of a coffin cart or over
## the yard's ledge (the Outer Ward's retaining wall). Everywhere else, and
## outside stage 2, enemies die normally. Bosses and mini-bosses never go
## pending.
##
## One instance is one enemy's slump; the static functions are the rule.
## Pure logic (src/core).

## Tick drift allowed when a slump ends (240 ticks of 1/60 s are 4.0 s).
const EPSILON: float = 0.0001

## Seconds of slump left; 0 when not pending.
var time_left: float = 0.0


## True while it is slumped.
func is_pending() -> bool:
	return time_left > 0.0


## Slumps for [param seconds] (at least one tick's worth, so a zero time
## still slumps once and stands on the next tick).
func start(seconds: float) -> void:
	time_left = maxf(seconds, EPSILON * 2.0)


## Ends the slump without standing (finished, or the rule stopped).
func cancel() -> void:
	time_left = 0.0


## One tick. Returns true on the tick it stands up again.
func tick(delta: float) -> bool:
	if not is_pending():
		return false
	time_left -= delta
	if time_left <= EPSILON:
		time_left = 0.0
		return true
	return false


## True when an enemy at 0 HP goes pending instead of dying: it stands
## [param inside] the zone, the quest's stage 2 [param stage_runs], and it
## is not [param exempt] (a boss or mini-boss).
static func applies(inside: bool, stage_runs: bool, exempt: bool) -> bool:
	return inside and stage_runs and not exempt


## The HP it stands up with: [param share] of [param max_hp], at least 1.
static func stand_hp(max_hp: float, share: float) -> float:
	return maxf(max_hp * clampf(share, 0.0, 1.0), 1.0)


## True when [param at] is within [param radius] of any of [param carts].
static func in_cart(at: Vector2, carts: Array[Vector2], radius: float) -> bool:
	for c: Vector2 in carts:
		if at.distance_to(c) <= radius + EPSILON:
			return true
	return false


## True when [param at] has gone over the ledge: at or past
## [param margin] px short of the line [param ledge_y] (the retaining wall
## stops a body about its radius short of the line, so a body pushed against
## it tumbles over; one knocked down the stair's gap crosses the line).
static func over_ledge(at: Vector2, ledge_y: float, margin: float) -> bool:
	return at.y >= ledge_y - maxf(margin, 0.0)


## True when a pending enemy at [param at] is finished for good: in a cart
## or over the ledge.
static func finishes(at: Vector2, carts: Array[Vector2], radius: float,
		ledge_y: float, margin: float) -> bool:
	return in_cart(at, carts, radius) or over_ledge(at, ledge_y, margin)
