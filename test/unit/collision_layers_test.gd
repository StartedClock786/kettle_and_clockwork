extends GdUnitTestSuite
## The layer names in Project Settings must match the CollisionLayers bits.


func _layer_name(n: int) -> String:
	return str(ProjectSettings.get_setting("layer_names/2d_physics/layer_%d" % n, ""))


func test_project_layer_names_match_the_plan() -> void:
	var expected: Array[String] = ["world", "players", "enemies", "player_attacks",
		"enemy_attacks", "pickups", "triggers", "npcs"]
	for i: int in expected.size():
		assert_str(_layer_name(i + 1)).is_equal(expected[i])


func test_constants_are_the_matching_bits() -> void:
	assert_int(CollisionLayers.WORLD).is_equal(1 << 0)
	assert_int(CollisionLayers.PLAYERS).is_equal(1 << 1)
	assert_int(CollisionLayers.ENEMIES).is_equal(1 << 2)
	assert_int(CollisionLayers.PLAYER_ATTACKS).is_equal(1 << 3)
	assert_int(CollisionLayers.ENEMY_ATTACKS).is_equal(1 << 4)
	assert_int(CollisionLayers.PICKUPS).is_equal(1 << 5)
	assert_int(CollisionLayers.TRIGGERS).is_equal(1 << 6)
	assert_int(CollisionLayers.NPCS).is_equal(1 << 7)
