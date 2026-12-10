extends GdUnitTestSuite
## Slice 3 chunk 6 (plan section 4.6): PatrolPath, the pure patrol route.


func _line() -> PatrolPath:
	return PatrolPath.new(PackedVector2Array([Vector2(0, 0), Vector2(100, 0), Vector2(100, 50)]))


func _square() -> PatrolPath:
	return PatrolPath.new(PackedVector2Array([Vector2(0, 0), Vector2(100, 0),
		Vector2(100, 100), Vector2(0, 100)]), true)


func test_length_of_an_open_path_is_the_sum_of_its_segments() -> void:
	assert_float(_line().length()).is_equal_approx(150.0, 0.001)


func test_a_loop_includes_its_closing_segment() -> void:
	assert_float(_square().length()).is_equal_approx(400.0, 0.001)


func test_two_points_never_loop() -> void:
	var p := PatrolPath.new(PackedVector2Array([Vector2.ZERO, Vector2(10, 0)]), true)
	assert_bool(p.loop).is_false()
	assert_float(p.length()).is_equal_approx(10.0, 0.001)


func test_point_at_walks_the_segments() -> void:
	var p: PatrolPath = _line()
	assert_vector(p.point_at(0.0)).is_equal(Vector2(0, 0))
	assert_vector(p.point_at(40.0)).is_equal_approx(Vector2(40, 0), Vector2(0.01, 0.01))
	assert_vector(p.point_at(125.0)).is_equal_approx(Vector2(100, 25), Vector2(0.01, 0.01))


func test_point_at_clamps_an_open_path_and_wraps_a_loop() -> void:
	assert_vector(_line().point_at(999.0)).is_equal_approx(Vector2(100, 50), Vector2(0.01, 0.01))
	assert_vector(_line().point_at(-5.0)).is_equal(Vector2(0, 0))
	assert_vector(_square().point_at(450.0)).is_equal_approx(Vector2(50, 0), Vector2(0.01, 0.01))
	assert_vector(_square().point_at(350.0)).is_equal_approx(Vector2(0, 50), Vector2(0.01, 0.01))


func test_project_finds_the_nearest_point() -> void:
	var p: PatrolPath = _line()
	assert_float(p.project(Vector2(30, 40))).is_equal_approx(30.0, 0.001)
	assert_float(p.project(Vector2(160, 20))).is_equal_approx(120.0, 0.001)
	assert_vector(p.nearest_point(Vector2(-50, -50))).is_equal(Vector2(0, 0))
	assert_vector(p.nearest_point(Vector2(130, 30))).is_equal_approx(Vector2(100, 30), Vector2(0.01, 0.01))


func test_project_on_a_loop_sees_the_closing_segment() -> void:
	assert_float(_square().project(Vector2(-10, 60))).is_equal_approx(340.0, 0.001)


func test_back_and_forth_turns_round_at_the_end() -> void:
	var p: PatrolPath = _line()
	var c := PatrolPath.Cursor.new(140.0)
	p.advance(c, 20.0)
	assert_float(c.s).is_equal_approx(140.0, 0.001)
	assert_int(c.dir).is_equal(-1)
	p.advance(c, 100.0)
	assert_float(c.s).is_equal_approx(40.0, 0.001)
	p.advance(c, 50.0)
	assert_float(c.s).is_equal_approx(10.0, 0.001)
	assert_int(c.dir).is_equal(1)


func test_a_step_longer_than_the_path_bounces_more_than_once() -> void:
	var p: PatrolPath = _line()
	var c := PatrolPath.Cursor.new(0.0)
	p.advance(c, 350.0)  # 150 out, 150 back, 50 out again
	assert_float(c.s).is_equal_approx(50.0, 0.001)
	assert_int(c.dir).is_equal(1)


func test_a_loop_goes_round_and_round() -> void:
	var p: PatrolPath = _square()
	var c := PatrolPath.Cursor.new(390.0)
	p.advance(c, 20.0)
	assert_float(c.s).is_equal_approx(10.0, 0.001)
	assert_int(c.dir).is_equal(1)


func test_a_single_point_path_stays_put() -> void:
	var p := PatrolPath.new(PackedVector2Array([Vector2(5, 5)]))
	var c := PatrolPath.Cursor.new(0.0)
	p.advance(c, 30.0)
	assert_float(c.s).is_equal(0.0)
	assert_vector(p.point_at(c.s)).is_equal(Vector2(5, 5))
	assert_vector(p.nearest_point(Vector2(100, 100))).is_equal(Vector2(5, 5))
