extends GdUnitTestSuite
## Slice 5.5 chunk 0 (plan section 3 rule 5): [SceneLinks] against the doors,
## kettles and hatches that really stand in every scene. Loads every scene.
## Camp's own kettle pad gets its target when camp loads ([method CampDoor.aim]),
## so its scene file names none: it counts as the first way out of camp.


func test_the_links_are_the_doors_that_stand_in_every_scene() -> void:
	for id: StringName in WorldMap.SCENES:
		var real: Array[StringName] = []
		var state: SceneState = (load(WorldMap.scene_path(id)) as PackedScene).get_state()
		for n: int in state.get_node_count():
			if id == WorldMap.CAMP and state.get_node_name(n) == &"KettleDoor":
				real.append(WorldMap.camp_exits()[WorldMap.FIRST_CAMP_EXIT][0])
			for p: int in state.get_node_property_count(n):
				var to: StringName = &""
				match state.get_node_property_name(n, p):
					&"target_scene":
						to = state.get_node_property_value(n, p)
					&"door_id":
						to = WorldMap.CAMP
				if to != &"" and not real.has(to):
					real.append(to)
		assert_array(SceneLinks.from(id)).override_failure_message(
			"%s: doors to %s, links to %s" % [id, real, SceneLinks.from(id)]
			).contains_exactly_in_any_order(real)
