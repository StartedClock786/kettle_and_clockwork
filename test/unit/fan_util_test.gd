extends GdUnitTestSuite
## Chunk 6: the Fan Volley's directions.


func _deg(v: Vector2) -> float:
	return rad_to_deg(v.angle())


func test_five_shots_across_60_degrees_are_15_apart() -> void:
	var dirs: Array[Vector2] = FanUtil.directions(Vector2.RIGHT, 5, 60.0)
	assert_int(dirs.size()).is_equal(5)
	var expected: Array[float] = [-30.0, -15.0, 0.0, 15.0, 30.0]
	for i: int in 5:
		assert_float(_deg(dirs[i])).is_equal_approx(expected[i], 0.0001)
		assert_float(dirs[i].length()).is_equal_approx(1.0, 0.0001)


func test_fan_is_centred_on_the_aim() -> void:
	var dirs: Array[Vector2] = FanUtil.directions(Vector2.DOWN, 5, 60.0)
	assert_float(_deg(dirs[0])).is_equal_approx(60.0, 0.0001)
	assert_float(_deg(dirs[2])).is_equal_approx(90.0, 0.0001)
	assert_float(_deg(dirs[4])).is_equal_approx(120.0, 0.0001)


func test_one_shot_goes_straight() -> void:
	var dirs: Array[Vector2] = FanUtil.directions(Vector2.UP, 1, 60.0)
	assert_vector(dirs[0]).is_equal_approx(Vector2.UP, Vector2(0.0001, 0.0001))


func test_no_shots() -> void:
	assert_array(FanUtil.directions(Vector2.RIGHT, 0, 60.0)).is_empty()


func test_zero_aim_faces_right() -> void:
	var dirs: Array[Vector2] = FanUtil.directions(Vector2.ZERO, 3, 60.0)
	assert_float(_deg(dirs[1])).is_equal_approx(0.0, 0.0001)
