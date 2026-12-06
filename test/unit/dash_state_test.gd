extends GdUnitTestSuite

const DT: float = 1.0 / 60.0


func _run_to_end(d: DashState, delta: float) -> Vector2:
	var total := Vector2.ZERO
	var guard: int = 0
	while d.is_dashing() and guard < 1000:
		total += d.step(delta)
		guard += 1
	return total


func test_dash_travels_ninety_pixels_at_sixty_ticks() -> void:
	var d := DashState.new(90.0, 0.15, 1.2)
	assert_bool(d.try_start(Vector2.RIGHT)).is_true()
	assert_float(_run_to_end(d, DT).x).is_equal_approx(90.0, 2.0)


func test_dash_distance_is_independent_of_tick_rate() -> void:
	for delta: float in [1.0 / 30.0, 1.0 / 60.0, 1.0 / 144.0, 0.05, 0.1, 0.4]:
		var d := DashState.new(90.0, 0.15, 1.2)
		d.try_start(Vector2.RIGHT)
		assert_float(_run_to_end(d, delta).x).override_failure_message(
			"delta %s" % delta).is_equal_approx(90.0, 2.0)


func test_dash_goes_in_the_requested_direction() -> void:
	var d := DashState.new(90.0, 0.15, 1.2)
	d.try_start(Vector2(1, 1))
	var total: Vector2 = _run_to_end(d, DT)
	assert_float(total.length()).is_equal_approx(90.0, 2.0)
	assert_float(total.x).is_equal_approx(total.y, 0.01)


func test_invulnerable_for_exactly_the_dash_window() -> void:
	var d := DashState.new(90.0, 0.15, 1.2)
	assert_bool(d.is_invulnerable()).is_false()
	d.try_start(Vector2.RIGHT)
	assert_bool(d.is_invulnerable()).is_true()
	for i: int in 8:
		d.step(DT)
	assert_bool(d.is_invulnerable()).is_true()
	d.step(DT)  # ninth tick = 0.15 s
	assert_bool(d.is_invulnerable()).is_false()


func test_no_motion_when_not_dashing() -> void:
	var d := DashState.new(90.0, 0.15, 1.2)
	assert_vector(d.step(DT)).is_equal(Vector2.ZERO)


func test_cooldown_blocks_a_second_dash() -> void:
	var d := DashState.new(90.0, 0.15, 1.2)
	d.try_start(Vector2.RIGHT)
	_run_to_end(d, DT)
	assert_bool(d.can_dash()).is_false()
	assert_bool(d.try_start(Vector2.RIGHT)).is_false()
	assert_bool(d.is_dashing()).is_false()


func test_cooldown_counts_from_dash_start_and_then_allows_dash() -> void:
	var d := DashState.new(90.0, 0.15, 1.2)
	d.try_start(Vector2.RIGHT)
	# 1.2 s is exactly 72 ticks at 60 Hz, counted from the first dash tick.
	for i: int in 71:
		d.step(DT)
	assert_bool(d.can_dash()).is_false()
	for i: int in 2:
		d.step(DT)
	assert_bool(d.can_dash()).is_true()
	assert_bool(d.try_start(Vector2.LEFT)).is_true()


func test_cannot_start_while_already_dashing() -> void:
	var d := DashState.new(90.0, 0.15, 0.0)
	d.try_start(Vector2.RIGHT)
	d.step(DT)
	assert_bool(d.try_start(Vector2.LEFT)).is_false()
	assert_vector(d.direction()).is_equal(Vector2.RIGHT)


func test_zero_direction_is_rejected_and_costs_nothing() -> void:
	var d := DashState.new(90.0, 0.15, 1.2)
	assert_bool(d.try_start(Vector2.ZERO)).is_false()
	assert_bool(d.can_dash()).is_true()


func test_advance_does_not_tick_the_cooldown() -> void:
	var d := DashState.new(90.0, 0.15, 1.2)
	d.try_start(Vector2.RIGHT)
	var before: float = d.cooldown.remaining
	d.advance(DT)
	assert_float(d.cooldown.remaining).is_equal(before)


func test_step_is_cooldown_tick_plus_advance() -> void:
	var a := DashState.new(90.0, 0.15, 1.2)
	var b := DashState.new(90.0, 0.15, 1.2)
	a.try_start(Vector2.RIGHT)
	b.try_start(Vector2.RIGHT)
	var moved_a: Vector2 = a.step(DT)
	b.cooldown.tick(DT)
	var moved_b: Vector2 = b.advance(DT)
	assert_vector(moved_a).is_equal(moved_b)
	assert_float(a.cooldown.remaining).is_equal(b.cooldown.remaining)


func test_cancel_ends_the_dash_but_not_the_cooldown() -> void:
	var d := DashState.new(90.0, 0.15, 1.2)
	d.try_start(Vector2.RIGHT)
	d.step(DT)
	d.cancel()
	assert_bool(d.is_dashing()).is_false()
	assert_bool(d.is_invulnerable()).is_false()
	assert_vector(d.advance(DT)).is_equal(Vector2.ZERO)
	assert_bool(d.can_dash()).is_false()
