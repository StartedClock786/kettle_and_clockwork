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


func _init(p_region_id: StringName = &"") -> void:
	region_id = p_region_id


## Counts one kill and returns its kill number k.
func record_kill() -> int:
	kill_count += 1
	return kill_count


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
