extends GdUnitTestSuite


func _list(items: Array) -> Array[TargetInfo]:
	var out: Array[TargetInfo] = []
	for item: TargetInfo in items:
		out.append(item)
	return out


func _ids(ids: Array) -> Array[int]:
	var out: Array[int] = []
	for i: int in ids:
		out.append(i)
	return out


func test_picks_the_nearest() -> void:
	var cands := _list([TargetInfo.new(1, Vector2(100, 0)), TargetInfo.new(2, Vector2(50, 0)), TargetInfo.new(3, Vector2(90, 0))])
	var t: TargetInfo = RicochetPlanner.next_target(Vector2.ZERO, _ids([]), cands, 140.0)
	assert_int(t.id).is_equal(2)


func test_skips_already_hit() -> void:
	var cands := _list([TargetInfo.new(1, Vector2(40, 0)), TargetInfo.new(2, Vector2(100, 0))])
	var t: TargetInfo = RicochetPlanner.next_target(Vector2.ZERO, _ids([1]), cands, 140.0)
	assert_int(t.id).is_equal(2)


func test_never_returns_the_enemy_just_hit() -> void:
	# The chain's hit list contains the enemy just hit, so it can never repeat.
	var cands := _list([TargetInfo.new(7, Vector2(1, 0))])
	assert_object(RicochetPlanner.next_target(Vector2.ZERO, _ids([7]), cands, 140.0)).is_null()


func test_returns_null_out_of_range() -> void:
	var cands := _list([TargetInfo.new(1, Vector2(141, 0))])
	assert_object(RicochetPlanner.next_target(Vector2.ZERO, _ids([]), cands, 140.0)).is_null()


func test_range_boundary_is_inclusive() -> void:
	var cands := _list([TargetInfo.new(1, Vector2(140, 0))])
	assert_object(RicochetPlanner.next_target(Vector2.ZERO, _ids([]), cands, 140.0)).is_not_null()


func test_skips_untargetable_and_dead() -> void:
	var cands := _list([
		TargetInfo.new(1, Vector2(10, 0), false, true),
		TargetInfo.new(2, Vector2(20, 0), true, false),
		TargetInfo.new(3, Vector2(100, 0)),
	])
	var t: TargetInfo = RicochetPlanner.next_target(Vector2.ZERO, _ids([]), cands, 140.0)
	assert_int(t.id).is_equal(3)


func test_empty_candidates_returns_null() -> void:
	assert_object(RicochetPlanner.next_target(Vector2.ZERO, _ids([]), _list([]), 140.0)).is_null()


func test_distance_is_measured_from_the_given_point() -> void:
	var cands := _list([TargetInfo.new(1, Vector2(500, 500))])
	assert_object(RicochetPlanner.next_target(Vector2(450, 500), _ids([]), cands, 140.0)).is_not_null()
	assert_object(RicochetPlanner.next_target(Vector2.ZERO, _ids([]), cands, 140.0)).is_null()


func test_chain_visits_each_enemy_once() -> void:
	# Walk a 3-bounce chain through a line of enemies: it must never revisit.
	var cands := _list([
		TargetInfo.new(1, Vector2(0, 0)), TargetInfo.new(2, Vector2(60, 0)),
		TargetInfo.new(3, Vector2(120, 0)), TargetInfo.new(4, Vector2(180, 0)),
	])
	var hit: Array[int] = [1]
	var from := Vector2.ZERO
	for expected: int in [2, 3, 4]:
		var t: TargetInfo = RicochetPlanner.next_target(from, hit, cands, 140.0)
		assert_int(t.id).is_equal(expected)
		hit.append(t.id)
		from = t.position
	assert_object(RicochetPlanner.next_target(from, hit, cands, 140.0)).is_null()
