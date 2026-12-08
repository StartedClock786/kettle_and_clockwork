extends GdUnitTestSuite
## Slice 3 chunk 2: LifeSteal (the bite heals 50% of the damage dealt, never
## above max HP) and TargetPicker.nearest (whom the bite lands on).


func _t(id: int, deg: float, dist: float, targetable: bool = true, alive: bool = true) -> TargetInfo:
	return TargetInfo.new(id, Vector2.from_angle(deg_to_rad(deg)) * dist, targetable, alive)


func _nearest(cands: Array[TargetInfo], dir: Vector2 = Vector2.RIGHT) -> int:
	var info: TargetInfo = TargetPicker.nearest(Vector2.ZERO, dir, cands, 56.0)
	return info.id if info != null else -1


func test_heals_half_the_damage_dealt() -> void:
	assert_float(LifeSteal.amount(16.0, 0.5)).is_equal(8.0)
	assert_float(LifeSteal.amount(18.4, 0.5)).is_equal_approx(9.2, 0.0001)


func test_multiplier_scales_and_zero_stops_it() -> void:
	assert_float(LifeSteal.amount(16.0, 0.5, 0.0)).is_equal(0.0)
	assert_float(LifeSteal.amount(16.0, 0.5, 2.0)).is_equal(16.0)


func test_negative_inputs_heal_nothing() -> void:
	assert_float(LifeSteal.amount(-5.0, 0.5)).is_equal(0.0)
	assert_float(LifeSteal.amount(5.0, -0.5)).is_equal(0.0)


func test_apply_heals_up_to_max_only() -> void:
	var hp := Health.new(100.0)
	hp.current = 95.0
	assert_float(LifeSteal.apply(hp, 16.0, 0.5)).is_equal(5.0)
	assert_float(hp.current).is_equal(100.0)
	assert_float(LifeSteal.apply(hp, 16.0, 0.5)).is_equal(0.0)


func test_apply_has_no_cap_across_bites() -> void:
	var hp := Health.new(100.0)
	hp.current = 10.0
	for i: int in 5:
		LifeSteal.apply(hp, 16.0, 0.5)
	assert_float(hp.current).is_equal(50.0)


func test_apply_does_not_revive() -> void:
	var hp := Health.new(100.0)
	hp.current = 0.0
	assert_float(LifeSteal.apply(hp, 16.0, 0.5)).is_equal(0.0)
	assert_bool(hp.is_dead()).is_true()


func test_nearest_picks_the_closest_in_any_direction() -> void:
	assert_int(_nearest([_t(1, 0, 50), _t(2, 180, 20), _t(3, 90, 30)])).is_equal(2)


func test_nearest_range_is_inclusive() -> void:
	assert_int(_nearest([_t(1, 0, 56)])).is_equal(1)
	assert_int(_nearest([_t(1, 0, 57)])).is_equal(-1)


func test_nearest_skips_untargetable_and_dead() -> void:
	assert_int(_nearest([_t(1, 0, 10, false), _t(2, 0, 20, true, false), _t(3, 0, 40)])).is_equal(3)
	assert_int(_nearest([_t(1, 0, 10, false)])).is_equal(-1)


func test_nearest_ties_go_to_the_smallest_angle_to_the_aim() -> void:
	assert_int(_nearest([_t(1, 90, 30), _t(2, 10, 30)])).is_equal(2)
	assert_int(_nearest([_t(1, 90, 30), _t(2, 10, 30)], Vector2.DOWN)).is_equal(1)


func test_nearest_with_nothing_is_null() -> void:
	assert_int(_nearest([])).is_equal(-1)
