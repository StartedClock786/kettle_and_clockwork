extends GdUnitTestSuite

const ORIGIN := Vector2.ZERO


func _t(id: int, pos: Vector2, targetable: bool = true, alive: bool = true) -> TargetInfo:
	return TargetInfo.new(id, pos, targetable, alive)


func _list(items: Array) -> Array[TargetInfo]:
	var out: Array[TargetInfo] = []
	for item: TargetInfo in items:
		out.append(item)
	return out


# --- snap_8 ---

func test_snap_8_all_eight_directions() -> void:
	var d: float = sqrt(0.5)
	var cases: Array = [
		[Vector2(1, 0), Vector2(1, 0)], [Vector2(1, 1), Vector2(d, d)],
		[Vector2(0, 1), Vector2(0, 1)], [Vector2(-1, 1), Vector2(-d, d)],
		[Vector2(-1, 0), Vector2(-1, 0)], [Vector2(-1, -1), Vector2(-d, -d)],
		[Vector2(0, -1), Vector2(0, -1)], [Vector2(1, -1), Vector2(d, -d)],
	]
	for c: Array in cases:
		var got: Vector2 = AimUtil.snap_8(c[0] as Vector2)
		assert_bool(got.is_equal_approx(c[1] as Vector2)).override_failure_message(
			"snap_8(%s) = %s, expected %s" % [c[0], got, c[1]]).is_true()


func test_snap_8_off_axis_snaps_to_nearest() -> void:
	# 20 degrees is closer to 0 than to 45.
	assert_bool(AimUtil.snap_8(Vector2.from_angle(deg_to_rad(20.0))).is_equal_approx(Vector2(1, 0))).is_true()
	# 25 degrees is closer to 45.
	var d: float = sqrt(0.5)
	assert_bool(AimUtil.snap_8(Vector2.from_angle(deg_to_rad(25.0))).is_equal_approx(Vector2(d, d))).is_true()


func test_snap_8_just_either_side_of_edge() -> void:
	var d: float = sqrt(0.5)
	assert_bool(AimUtil.snap_8(Vector2.from_angle(deg_to_rad(22.4))).is_equal_approx(Vector2(1, 0))).is_true()
	assert_bool(AimUtil.snap_8(Vector2.from_angle(deg_to_rad(22.6))).is_equal_approx(Vector2(d, d))).is_true()
	assert_bool(AimUtil.snap_8(Vector2.from_angle(deg_to_rad(-22.4))).is_equal_approx(Vector2(1, 0))).is_true()
	assert_bool(AimUtil.snap_8(Vector2.from_angle(deg_to_rad(-22.6))).is_equal_approx(Vector2(d, -d))).is_true()


func test_snap_8_result_is_unit_length() -> void:
	for deg: int in range(0, 360, 7):
		var s: Vector2 = AimUtil.snap_8(Vector2.from_angle(deg_to_rad(float(deg))))
		assert_float(s.length()).is_equal_approx(1.0, 0.0001)


func test_snap_8_zero_stays_zero() -> void:
	assert_vector(AimUtil.snap_8(Vector2.ZERO)).is_equal(Vector2.ZERO)


func test_snap_8_has_no_float_noise_on_axes() -> void:
	assert_vector(AimUtil.snap_8(Vector2(0, 5))).is_equal(Vector2(0, 1))
	assert_vector(AimUtil.snap_8(Vector2(-5, 0))).is_equal(Vector2(-1, 0))


# --- assist ---

func test_assist_snaps_to_enemy_inside_cone() -> void:
	var enemy: Vector2 = Vector2.from_angle(deg_to_rad(20.0)) * 200.0
	var out: Vector2 = AimUtil.assist(ORIGIN, Vector2.RIGHT, _list([_t(1, enemy)]), 30.0, 320.0)
	assert_bool(out.is_equal_approx(enemy.normalized())).is_true()


func test_assist_ignores_enemy_outside_cone() -> void:
	var enemy: Vector2 = Vector2.from_angle(deg_to_rad(40.0)) * 200.0
	var out: Vector2 = AimUtil.assist(ORIGIN, Vector2.RIGHT, _list([_t(1, enemy)]), 30.0, 320.0)
	assert_vector(out).is_equal(Vector2.RIGHT)


func test_assist_cone_boundary_is_inclusive() -> void:
	var enemy: Vector2 = Vector2.from_angle(deg_to_rad(30.0)) * 200.0
	var out: Vector2 = AimUtil.assist(ORIGIN, Vector2.RIGHT, _list([_t(1, enemy)]), 30.0, 320.0)
	assert_bool(out.is_equal_approx(enemy.normalized())).is_true()


func test_assist_respects_range() -> void:
	var near := _t(1, Vector2(320, 0))
	var far := _t(2, Vector2(321, 0))
	assert_bool(AimUtil.assist(ORIGIN, Vector2.UP, _list([near]), 90.0, 320.0).is_equal_approx(Vector2.RIGHT)).is_true()
	assert_vector(AimUtil.assist(ORIGIN, Vector2.RIGHT, _list([far]), 30.0, 320.0)).is_equal(Vector2.RIGHT)
	# Out of range target must not pull the aim even when it is the only one.
	var pulled: Vector2 = AimUtil.assist(ORIGIN, Vector2.UP, _list([far]), 90.0, 320.0)
	assert_vector(pulled).is_equal(Vector2.UP)


func test_assist_picks_smallest_angle() -> void:
	var wide: Vector2 = Vector2.from_angle(deg_to_rad(25.0)) * 100.0
	var narrow: Vector2 = Vector2.from_angle(deg_to_rad(-10.0)) * 250.0
	var out: Vector2 = AimUtil.assist(ORIGIN, Vector2.RIGHT, _list([_t(1, wide), _t(2, narrow)]), 30.0, 320.0)
	assert_bool(out.is_equal_approx(narrow.normalized())).is_true()


func test_assist_tie_goes_to_nearest() -> void:
	# Same angle either side of the aim direction, different distances.
	var far: Vector2 = Vector2.from_angle(deg_to_rad(15.0)) * 250.0
	var close: Vector2 = Vector2.from_angle(deg_to_rad(-15.0)) * 100.0
	var out: Vector2 = AimUtil.assist(ORIGIN, Vector2.RIGHT, _list([_t(1, far), _t(2, close)]), 30.0, 320.0)
	assert_bool(out.is_equal_approx(close.normalized())).is_true()


func test_assist_ignores_untargetable_and_dead() -> void:
	var burrowed := _t(1, Vector2(100, 0), false, true)
	var dead := _t(2, Vector2(100, 10), true, false)
	assert_vector(AimUtil.assist(ORIGIN, Vector2.RIGHT, _list([burrowed, dead]), 30.0, 320.0)).is_equal(Vector2.RIGHT)


func test_assist_falls_through_to_next_valid_candidate() -> void:
	var burrowed := _t(1, Vector2(100, 0), false)
	var valid := _t(2, Vector2(200, 20))
	var out: Vector2 = AimUtil.assist(ORIGIN, Vector2.RIGHT, _list([burrowed, valid]), 30.0, 320.0)
	assert_bool(out.is_equal_approx(Vector2(200, 20).normalized())).is_true()


func test_assist_no_candidates_returns_dir() -> void:
	assert_vector(AimUtil.assist(ORIGIN, Vector2.LEFT, _list([]), 30.0, 320.0)).is_equal(Vector2.LEFT)


func test_assist_uses_origin_offset() -> void:
	var origin := Vector2(500, 500)
	var out: Vector2 = AimUtil.assist(origin, Vector2.RIGHT, _list([_t(1, Vector2(700, 500))]), 30.0, 320.0)
	assert_bool(out.is_equal_approx(Vector2.RIGHT)).is_true()
