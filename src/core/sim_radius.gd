class_name SimRadius
extends RefCounted
## Off-screen sleep (Slice 3 section 2): enemies (and, from chunk 9,
## citizens) farther than [member GlobalTuning.sim_radius] (1600 px) from
## every player do not process. Pure.


## True when [param pos] should process: some player is within
## [param radius] (inclusive). With no players at all nothing sleeps (a
## scene with no rigs, such as an editor preview or a unit scene, keeps its
## Slice 1 and 2 behaviour).
static func awake(pos: Vector2, players: Array[Vector2], radius: float) -> bool:
	if players.is_empty():
		return true
	var r2: float = radius * radius
	for p: Vector2 in players:
		if pos.distance_squared_to(p) <= r2:
			return true
	return false
