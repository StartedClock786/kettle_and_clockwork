class_name PropRules
extends RefCounted
## Quest props and quest enemies (Slice 4 plan section 2). Pure logic
## (src/core).
##
## **Guarded props:** a quest prop guarded by a cluster lies at the
## cluster's spot and can be picked up only while that cluster is cleared
## since the last rest (session state). If it is already cleared when the
## stage starts, the prop is free at once (nothing else to check).
##
## **Quest enemies:** enemies a quest spawns never count toward the region
## kill count, drop nothing, never become Tobin, and are gone after a rest
## unless their stage still runs.

## What happens when a player tries to pick a prop up.
enum Pick { HIDDEN, GUARDED, TAKEN }


## A prop shows while its item is not held and, for a prop tied to a quest
## stage, while that stage runs ([param stage] below 0: any stage of the
## active quest). [param quest_stage] is the quest's current stage (-1 not
## started), [param quest_done] whether it is done.
static func shows(item_held: bool, has_quest: bool, quest_stage: int, quest_done: bool,
		stage: int) -> bool:
	if item_held:
		return false
	if not has_quest:
		return true
	if quest_done or quest_stage < 0:
		return false
	return stage < 0 or quest_stage == stage


## Free unless guarded by a cluster that is not cleared since the last rest.
static func is_free(guard_cluster: StringName, guard_cleared: bool) -> bool:
	return guard_cluster == &"" or guard_cleared


## The outcome of an Interact on a prop.
static func pick(showing: bool, guard_cluster: StringName, guard_cleared: bool) -> Pick:
	if not showing:
		return Pick.HIDDEN
	return Pick.TAKEN if is_free(guard_cluster, guard_cleared) else Pick.GUARDED


## A quest enemy counts toward nothing (kill count, loot curve, Tobin).
static func counts(is_quest_enemy: bool, counts_for_loot: bool) -> bool:
	return counts_for_loot and not is_quest_enemy


## After a rest, a quest enemy stays only while its stage still runs:
## its quest active at [param enemy_stage] (below 0: any stage).
static func stays_after_rest(quest_active: bool, quest_stage: int, enemy_stage: int) -> bool:
	if not quest_active:
		return false
	return enemy_stage < 0 or quest_stage == enemy_stage
