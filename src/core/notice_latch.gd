class_name NoticeLatch
extends RefCounted
## When an Audit Notice shows (Slice 2 plan section 4.5). Pure.
##
## The notice shows when a player comes within [member show_radius] (320 px,
## inclusive) of the nearest living member of the cluster. It then stays
## latched: it shows again only after every player has been more than
## [member rearm_radius] (400 px) from every living member, and someone
## comes back. One latch per challenge, shared by all players, so with two
## players the notice shows once (Design Decision Log, Thread 1 note:
## "show the notice once rather than duplicating it per viewport").
##
## Distances are per player to the nearest living member
## ([method EncounterCluster.distance_to_nearest_member]; INF when none).

var show_radius: float = 320.0
var rearm_radius: float = 400.0
## True after the notice showed, until everyone has been beyond
## [member rearm_radius].
var latched: bool = false


func _init(p_show_radius: float = 320.0, p_rearm_radius: float = 400.0) -> void:
	show_radius = p_show_radius
	rearm_radius = p_rearm_radius


## Feeds one check: [param distances] holds each player's distance to the
## nearest living member, in player order. Returns the index (into
## [param distances]) of the player who triggers the notice now, or -1.
## [param allowed] false (challenge running, over or completed) never shows
## but still lets the latch re-open.
func update(distances: Array[float], allowed: bool = true) -> int:
	if latched:
		var all_far: bool = true
		for d: float in distances:
			if d <= rearm_radius:
				all_far = false
				break
		if all_far:
			latched = false
	if latched or not allowed:
		return -1
	var best: int = -1
	var best_d: float = INF
	for i: int in distances.size():
		if distances[i] <= show_radius and distances[i] < best_d:
			best = i
			best_d = distances[i]
	if best >= 0:
		latched = true
	return best


func reset() -> void:
	latched = false
