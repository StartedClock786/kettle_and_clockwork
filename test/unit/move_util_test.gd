extends GdUnitTestSuite


func test_straight_movement_uses_full_speed() -> void:
	assert_vector(MoveUtil.velocity(Vector2.RIGHT, 150.0)).is_equal(Vector2(150, 0))
	assert_vector(MoveUtil.velocity(Vector2.UP, 150.0)).is_equal(Vector2(0, -150))


func test_diagonal_is_not_faster() -> void:
	var v: Vector2 = MoveUtil.velocity(Vector2(1, 1), 150.0)
	assert_float(v.length()).is_equal_approx(150.0, 0.001)


func test_all_eight_directions_have_the_same_speed() -> void:
	for dir: Vector2 in [Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(-1, 1),
			Vector2(-1, 0), Vector2(-1, -1), Vector2(0, -1), Vector2(1, -1)]:
		assert_float(MoveUtil.velocity(dir, 190.0).length()).is_equal_approx(190.0, 0.001)


func test_zero_input_is_zero_velocity() -> void:
	assert_vector(MoveUtil.velocity(Vector2.ZERO, 150.0)).is_equal(Vector2.ZERO)


func test_input_magnitude_is_ignored() -> void:
	assert_float(MoveUtil.velocity(Vector2(0.3, 0), 150.0).length()).is_equal_approx(150.0, 0.001)
	assert_float(MoveUtil.velocity(Vector2(5, 0), 150.0).length()).is_equal_approx(150.0, 0.001)
