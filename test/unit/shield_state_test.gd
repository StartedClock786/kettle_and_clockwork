extends GdUnitTestSuite

# The shield faces right; hit_dir points from the shield owner toward the attacker.


func _hit_at(deg: float) -> Vector2:
	return Vector2.from_angle(deg_to_rad(deg))


func test_front_hit_is_absorbed() -> void:
	assert_bool(ShieldState.new(Vector2.RIGHT).absorbs(_hit_at(0.0))).is_true()


func test_back_hit_is_not_absorbed() -> void:
	assert_bool(ShieldState.new(Vector2.RIGHT).absorbs(_hit_at(180.0))).is_false()


func test_side_hit_is_not_absorbed() -> void:
	var s := ShieldState.new(Vector2.RIGHT)
	assert_bool(s.absorbs(_hit_at(90.0))).is_false()
	assert_bool(s.absorbs(_hit_at(-90.0))).is_false()


func test_arc_boundary_exactly_60_degrees_is_front() -> void:
	var s := ShieldState.new(Vector2.RIGHT)
	assert_bool(s.absorbs(_hit_at(60.0))).is_true()
	assert_bool(s.absorbs(_hit_at(-60.0))).is_true()


func test_just_outside_the_arc_is_not_front() -> void:
	var s := ShieldState.new(Vector2.RIGHT)
	assert_bool(s.absorbs(_hit_at(61.0))).is_false()
	assert_bool(s.absorbs(_hit_at(-61.0))).is_false()


func test_just_inside_the_arc_is_front() -> void:
	var s := ShieldState.new(Vector2.RIGHT)
	assert_bool(s.absorbs(_hit_at(59.0))).is_true()
	assert_bool(s.absorbs(_hit_at(-59.0))).is_true()


func test_facing_is_respected() -> void:
	var s := ShieldState.new(Vector2.UP)
	assert_bool(s.absorbs(Vector2.UP)).is_true()
	assert_bool(s.absorbs(Vector2.RIGHT)).is_false()


func test_facing_is_normalized() -> void:
	var s := ShieldState.new(Vector2(0, 10))
	assert_float(s.facing.length()).is_equal_approx(1.0, 0.0001)


func test_broken_shield_absorbs_nothing() -> void:
	var s := ShieldState.new(Vector2.RIGHT)
	s.break_shield(6.0)
	assert_bool(s.is_broken()).is_true()
	assert_bool(s.absorbs(_hit_at(0.0))).is_false()


func test_break_timer_expires_after_duration() -> void:
	var s := ShieldState.new(Vector2.RIGHT)
	s.break_shield(6.0)
	s.tick(5.9)
	assert_bool(s.is_broken()).is_true()
	s.tick(0.1)
	assert_bool(s.is_broken()).is_false()
	assert_bool(s.absorbs(_hit_at(0.0))).is_true()


func test_timer_never_goes_negative() -> void:
	var s := ShieldState.new(Vector2.RIGHT)
	s.break_shield(1.0)
	s.tick(10.0)
	assert_float(s.broken_remaining).is_equal(0.0)


func test_rebreaking_restarts_the_timer() -> void:
	var s := ShieldState.new(Vector2.RIGHT)
	s.break_shield(6.0)
	s.tick(4.0)
	s.break_shield(6.0)
	assert_float(s.broken_remaining).is_equal(6.0)


func test_custom_arc_half_angle() -> void:
	var s := ShieldState.new(Vector2.RIGHT, 30.0)
	assert_bool(s.absorbs(_hit_at(29.0))).is_true()
	assert_bool(s.absorbs(_hit_at(31.0))).is_false()


# --- turning (chunk 7) ---

func test_turn_toward_moves_at_most_the_step() -> void:
	var s := ShieldState.new(Vector2.RIGHT)
	s.turn_toward(Vector2.UP, 45.0)
	assert_float(rad_to_deg(s.facing.angle())).is_equal_approx(-45.0, 0.001)


func test_turn_toward_never_overshoots() -> void:
	var s := ShieldState.new(Vector2.RIGHT)
	s.turn_toward(_hit_at(30.0), 90.0)
	assert_float(rad_to_deg(s.facing.angle())).is_equal_approx(30.0, 0.001)


func test_turn_toward_takes_the_shorter_way() -> void:
	var s := ShieldState.new(_hit_at(170.0))
	s.turn_toward(_hit_at(-170.0), 5.0)
	assert_float(rad_to_deg(s.facing.angle())).is_equal_approx(175.0, 0.001)


func test_turn_at_180_per_second_takes_one_second_to_face_backward() -> void:
	var s := ShieldState.new(Vector2.RIGHT)
	for i: int in 30:
		s.turn_toward(_hit_at(179.0), 180.0 / 60.0)
	assert_float(rad_to_deg(s.facing.angle())).is_equal_approx(90.0, 0.01)
	for i: int in 30:
		s.turn_toward(_hit_at(179.0), 180.0 / 60.0)
	assert_float(rad_to_deg(s.facing.angle())).is_equal_approx(179.0, 0.01)


func test_turn_toward_zero_direction_keeps_facing() -> void:
	var s := ShieldState.new(Vector2.RIGHT)
	s.turn_toward(Vector2.ZERO, 90.0)
	assert_vector(s.facing).is_equal(Vector2.RIGHT)


func test_turn_keeps_unit_length() -> void:
	var s := ShieldState.new(Vector2.RIGHT)
	for i: int in 7:
		s.turn_toward(Vector2.DOWN, 13.0)
	assert_float(s.facing.length()).is_equal_approx(1.0, 0.00001)


func test_turning_does_not_touch_the_break_timer() -> void:
	var s := ShieldState.new(Vector2.RIGHT)
	s.break_shield(6.0)
	s.turn_toward(Vector2.UP, 90.0)
	assert_float(s.broken_remaining).is_equal(6.0)
