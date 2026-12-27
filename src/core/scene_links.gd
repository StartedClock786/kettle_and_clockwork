class_name SceneLinks
extends RefCounted
## Which scene leads to which on foot (Slice 5.5 plan section 3 rule 5): the
## Guide asks it for the next door when a goal is in another scene. Pure; a
## test compares it with the doors that really stand in every scene.
##
## Carriages are left out: the Guide's route is on foot (plan section 2 row 16).
## The way out of camp can lead elsewhere after a visit to the Lab or the Test
## Field; in the game proper it always leads to the Citadel.


## The scenes a door in [param scene] leads to.
static func from(scene: StringName) -> Array[StringName]:
	match scene:
		WorldMap.CAMP:
			return [WorldMap.CITADEL]
		WorldMap.TEST_FIELD:
			return [WorldMap.CAMP]
		WorldMap.LAB:
			return [WorldMap.CAMP, WorldMap.GREAT_TALLY_WORKS]
		WorldMap.GREAT_TALLY_WORKS:
			return [WorldMap.CITADEL, WorldMap.BELL_TRAIN]
		WorldMap.BELL_TRAIN:
			return [WorldMap.GREAT_TALLY_WORKS]
		WorldMap.CITADEL:
			var out: Array[StringName] = [WorldMap.CAMP, WorldMap.GREAT_TALLY_WORKS]
			for id: StringName in WorldMap.SCENES:
				if _is_house(id):
					out.append(id)
			return out
	return [WorldMap.CITADEL] if _is_house(scene) else []


## The scenes to walk through from [param start] to [param goal], the start
## left out and the goal last; the shortest way. Empty when they are the same
## scene or there is no way.
static func path(start: StringName, goal: StringName) -> Array[StringName]:
	var came_from: Dictionary = {start: &""}
	var open: Array[StringName] = [start]
	while not open.is_empty() and not came_from.has(goal):
		var at: StringName = open.pop_front()
		for next: StringName in from(at):
			if not came_from.has(next):
				came_from[next] = at
				open.append(next)
	var out: Array[StringName] = []
	if not came_from.has(goal):
		return out
	var step: StringName = goal
	while step != start:
		out.push_front(step)
		step = came_from[step]
	return out


## A building in the Citadel.
static func _is_house(scene: StringName) -> bool:
	return WorldMap.scene_path(scene).contains("/interiors/")
