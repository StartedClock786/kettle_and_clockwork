class_name RegionState
extends RefCounted
## Saved per-region progress. Slice 2 plan sections 4.2 and 4.8.
## Only New Game resets it; rests, wipes and reloads never touch the counts.

var region_id: StringName = &""
## Lifetime kills of counted enemies in this region (first kill makes it 1).
var kill_count: int = 0
## Luck-smoothing tally: Shards dropped by kills only (challenge Shards
## do not count).
var shards_dropped: int = 0
var bark_fired: bool = false
var runner_caught: bool = false
var clusters_first_cleared: Array[StringName] = []
var challenges_completed: Array[StringName] = []
## Slice 4 (Kill #34): the kill number of the first Zealot Militia kill at or
## past 34 in this region ("Tobin"), and the hero credited with it. 0 and
## empty until then.
var tobin_kill: int = 0
var tobin_hero: StringName = &""


func _init(p_region_id: StringName = &"") -> void:
	region_id = p_region_id


## Counts one kill and returns its kill number k.
func record_kill() -> int:
	kill_count += 1
	return kill_count


## Debug (F1 panel's Set kill count, plan section 4.9): jumps the kill count
## to [param k] (at least 0) and sets the Shard tally to the rounded
## expected value for it under [param curve], so luck smoothing does not fire
## a burst of forced drops. The bark counts as fired exactly when [param k]
## has reached [param bark_kill] (0 = barks off), so a jump past it never
## barks late and a jump back below it lets it fire again.
func set_kill_count(k: int, curve: LootCurve, bark_kill: int) -> void:
	kill_count = maxi(k, 0)
	shards_dropped = roundi(curve.expected_shards(kill_count))
	bark_fired = bark_kill > 0 and kill_count >= bark_kill


## Counts one Shard dropped by a kill.
func record_shard_drop() -> void:
	shards_dropped += 1


## Marks a cluster cleared. Returns true only the first time ever, which is
## when the base material is paid.
func mark_cluster_cleared(cluster_id: StringName) -> bool:
	if clusters_first_cleared.has(cluster_id):
		return false
	clusters_first_cleared.append(cluster_id)
	return true


func is_cluster_first_cleared(cluster_id: StringName) -> bool:
	return clusters_first_cleared.has(cluster_id)


## Marks a challenge completed. Returns true only the first time, which is
## when it pays out.
func complete_challenge(challenge_id: StringName) -> bool:
	if challenges_completed.has(challenge_id):
		return false
	challenges_completed.append(challenge_id)
	return true


func is_challenge_completed(challenge_id: StringName) -> bool:
	return challenges_completed.has(challenge_id)
