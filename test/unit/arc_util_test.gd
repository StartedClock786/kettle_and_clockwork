extends GdUnitTestSuite
## Chunk 5: ArcUtil, the geometry behind the punch and shockwave arcs.

const O: Vector2 = Vector2(100, 50)


func _at(deg: float, dist: float) -> Vector2:
	return O + Vector2.from_angle(deg_to_rad(deg)) * dist


func test_straight_ahead_inside_the_radius_is_inside() -> void:
	assert_bool(ArcUtil.contains(O, Vector2.RIGHT, _at(0, 40), 90, 56)).is_true()


func test_inside_near_both_edges_of_a_90_degree_arc() -> void:
	assert_bool(ArcUtil.contains(O, Vector2.RIGHT, _at(44, 50), 90, 56)).is_true()
	assert_bool(ArcUtil.contains(O, Vector2.RIGHT, _at(-44, 50), 90, 56)).is_true()


func test_exactly_on_the_arc_edge_counts_as_inside() -> void:
	assert_bool(ArcUtil.contains(O, Vector2.RIGHT, _at(45, 50), 90, 56)).is_true()
	assert_bool(ArcUtil.contains(O, Vector2.RIGHT, _at(-45, 50), 90, 56)).is_true()


func test_just_outside_the_arc_angle_is_outside() -> void:
	assert_bool(ArcUtil.contains(O, Vector2.RIGHT, _at(46, 30), 90, 56)).is_false()
	assert_bool(ArcUtil.contains(O, Vector2.RIGHT, _at(-46, 30), 90, 56)).is_false()


func test_exactly_on_the_radius_counts_as_inside() -> void:
	assert_bool(ArcUtil.contains(O, Vector2.RIGHT, _at(0, 56), 90, 56)).is_true()


func test_just_beyond_the_radius_is_outside() -> void:
	assert_bool(ArcUtil.contains(O, Vector2.RIGHT, _at(0, 56.5), 90, 56)).is_false()


func test_behind_is_outside() -> void:
	assert_bool(ArcUtil.contains(O, Vector2.RIGHT, _at(180, 20), 90, 56)).is_false()


func test_the_arc_follows_its_direction() -> void:
	var up_left: Vector2 = Vector2(-1, -1).normalized()
	assert_bool(ArcUtil.contains(O, up_left, O + up_left * 40.0, 90, 56)).is_true()
	assert_bool(ArcUtil.contains(O, up_left, _at(0, 40), 90, 56)).is_false()


func test_a_120_degree_cone_is_60_to_each_side() -> void:
	assert_bool(ArcUtil.contains(O, Vector2.DOWN, _at(90 + 60, 70), 120, 80)).is_true()
	assert_bool(ArcUtil.contains(O, Vector2.DOWN, _at(90 + 61, 70), 120, 80)).is_false()


func test_a_full_ring_ignores_direction() -> void:
	for deg: float in [0.0, 90.0, 180.0, 270.0, 33.0]:
		assert_bool(ArcUtil.contains(O, Vector2.RIGHT, _at(deg, 129), 360, 130)).is_true()
	assert_bool(ArcUtil.contains(O, Vector2.ZERO, _at(200, 100), 360, 130)).is_true()
	assert_bool(ArcUtil.contains(O, Vector2.RIGHT, _at(180, 131), 360, 130)).is_false()


func test_a_point_on_the_origin_is_inside() -> void:
	assert_bool(ArcUtil.contains(O, Vector2.RIGHT, O, 90, 56)).is_true()


func test_a_partial_arc_with_no_direction_contains_nothing_off_origin() -> void:
	assert_bool(ArcUtil.contains(O, Vector2.ZERO, _at(0, 10), 90, 56)).is_false()
