extends GdUnitTestSuite


func test_starts_facing_right() -> void:
	assert_vector(AimState.new().aim).is_equal(Vector2.RIGHT)


func test_falls_back_to_last_move_direction() -> void:
	var a := AimState.new()
	assert_vector(a.update(Vector2.LEFT, Vector2.ZERO)).is_equal(Vector2.LEFT)


func test_keeps_last_move_after_stopping() -> void:
	var a := AimState.new()
	a.update(Vector2.UP, Vector2.ZERO)
	assert_vector(a.update(Vector2.ZERO, Vector2.ZERO)).is_equal(Vector2.UP)
	assert_vector(a.update(Vector2.ZERO, Vector2.ZERO)).is_equal(Vector2.UP)


func test_aim_input_overrides_movement() -> void:
	var a := AimState.new()
	assert_vector(a.update(Vector2.LEFT, Vector2.DOWN)).is_equal(Vector2.DOWN)


func test_releasing_aim_returns_to_last_move() -> void:
	var a := AimState.new()
	a.update(Vector2.LEFT, Vector2.DOWN)
	assert_vector(a.update(Vector2.LEFT, Vector2.ZERO)).is_equal(Vector2.LEFT)


func test_aim_is_snapped_to_eight_directions() -> void:
	var a := AimState.new()
	var out: Vector2 = a.update(Vector2.ZERO, Vector2(1.0, 0.2))
	assert_vector(out).is_equal(Vector2.RIGHT)
	out = a.update(Vector2.ZERO, Vector2(1, 1))
	assert_bool(out.is_equal_approx(Vector2(sqrt(0.5), sqrt(0.5)))).is_true()


func test_diagonal_move_gives_unit_aim() -> void:
	var a := AimState.new()
	assert_float(a.update(Vector2(1, 1), Vector2.ZERO).length()).is_equal_approx(1.0, 0.0001)


func test_custom_initial_direction() -> void:
	assert_vector(AimState.new(Vector2.DOWN).aim).is_equal(Vector2.DOWN)
