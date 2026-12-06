extends GdUnitTestSuite
## Slice 2 chunk 0b: TargetPicker chooses who a punch hits.

const ARC: float = 90.0
const RADIUS: float = 56.0


func _t(id: int, deg: float, dist: float, targetable: bool = true, alive: bool = true) -> TargetInfo:
	return TargetInfo.new(id, Vector2.from_angle(deg_to_rad(deg)) * dist, targetable, alive)


func _ids(list: Array[TargetInfo]) -> Array[int]:
	var out: Array[int] = []
	for t: TargetInfo in list:
		out.append(t.id)
	return out


func _pick(cands: Array[TargetInfo], max_targets: int = 1, dir: Vector2 = Vector2.RIGHT) -> Array[int]:
	return _ids(TargetPicker.pick(Vector2.ZERO, dir, cands, ARC, RADIUS, max_targets))


func test_picks_the_smallest_angle_not_the_nearest() -> void:
	assert_array(_pick([_t(1, 30, 20), _t(2, 5, 50), _t(3, -20, 30)])).is_equal([2])


func test_equal_angles_pick_the_nearer() -> void:
	assert_array(_pick([_t(1, 20, 50), _t(2, -20, 40)])).is_equal([2])
	assert_array(_pick([_t(1, 0, 50), _t(2, 0, 30)])).is_equal([2])


func test_outside_the_arc_or_reach_is_never_picked() -> void:
	assert_array(_pick([_t(1, 46, 30)])).is_empty()
	assert_array(_pick([_t(1, 0, 57)])).is_empty()
	assert_array(_pick([_t(1, 180, 20)])).is_empty()


func test_arc_edges_count_as_inside() -> void:
	assert_array(_pick([_t(1, 45, 30)])).is_equal([1])
	assert_array(_pick([_t(1, 0, 56)])).is_equal([1])


func test_untargetable_and_dead_are_skipped() -> void:
	assert_array(_pick([_t(1, 0, 30, false), _t(2, 0, 35, true, false), _t(3, 30, 40)])).is_equal([3])


func test_max_targets_returns_them_in_pick_order() -> void:
	var cands: Array[TargetInfo] = [_t(1, 40, 30), _t(2, 0, 50), _t(3, -10, 30), _t(4, 10, 20)]
	assert_array(_pick(cands, 3)).is_equal([2, 4, 3])
	assert_array(_pick(cands, 10)).is_equal([2, 4, 3, 1])
	assert_array(_pick(cands, 0)).is_empty()


func test_follows_the_direction() -> void:
	assert_array(_pick([_t(1, 0, 30), _t(2, 90, 30)], 1, Vector2.DOWN)).is_equal([2])


func test_no_candidates() -> void:
	assert_array(_pick([] as Array[TargetInfo])).is_empty()
