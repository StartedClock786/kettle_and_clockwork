extends GdUnitTestSuite
## Slice 4 chunk 11 (plan section 4.8 quest 6, chunk 11 tests): [TourRoute],
## pure. The walk: along the waypoints at the given speed, carrying the
## leftover of a tick past a corner, stopping at the end; waiting (not
## moving) while the nearest player is beyond the wait distance, exactly at
## it still walking, and resuming as soon as a player is back. The stops:
## the current stop is the number of plaques chalked; an exhibit can be
## inspected once, at the current stop, while the tour runs; a plaque is
## shut elsewhere, needs its exhibit first, then chalks; a plaque shows its
## chalk once passed.

const SPEED: float = 120.0
const WAIT: float = 400.0
const DT: float = 1.0 / 60.0


func _route() -> TourRoute:
	return TourRoute.new(PackedVector2Array([Vector2(0, 0), Vector2(100, 0), Vector2(100, 100)]))


func test_a_new_leg_stands_at_its_first_point() -> void:
	var r: TourRoute = _route()
	assert_vector(r.position).is_equal(Vector2.ZERO)
	assert_bool(r.arrived()).is_false()
	assert_vector(r.end()).is_equal(Vector2(100, 100))
	# A one-point leg has arrived already.
	assert_bool(TourRoute.new(PackedVector2Array([Vector2(5, 5)])).arrived()).is_true()


func test_it_walks_at_its_speed_and_turns_corners_without_losing_time() -> void:
	var r: TourRoute = _route()
	r.step(0.5, 0.0, SPEED, WAIT)
	assert_vector(r.position).is_equal_approx(Vector2(60, 0), Vector2(0.001, 0.001))
	# 1.0 s more: 40 px to the corner, then 80 px down.
	r.step(1.0, 0.0, SPEED, WAIT)
	assert_vector(r.position).is_equal_approx(Vector2(100, 80), Vector2(0.001, 0.001))
	assert_bool(r.arrived()).is_false()
	r.step(1.0, 0.0, SPEED, WAIT)
	assert_vector(r.position).is_equal(Vector2(100, 100))
	assert_bool(r.arrived()).is_true()
	# At the end it stays.
	r.step(1.0, 0.0, SPEED, WAIT)
	assert_vector(r.position).is_equal(Vector2(100, 100))


func test_it_waits_while_the_nearest_player_is_beyond_400_and_resumes() -> void:
	var r: TourRoute = _route()
	r.step(0.25, 50.0, SPEED, WAIT)
	var at: Vector2 = r.position
	assert_bool(r.waiting).is_false()
	for i: int in 120:
		r.step(DT, 400.5, SPEED, WAIT)
	assert_bool(r.waiting).is_true()
	assert_vector(r.position).is_equal(at)
	# Exactly at the distance she still walks; back in range, she resumes.
	r.step(DT, 400.0, SPEED, WAIT)
	assert_bool(r.waiting).is_false()
	assert_float(r.position.distance_to(at)).is_equal_approx(SPEED * DT, 0.001)
	r.step(0.5, 10.0, SPEED, WAIT)
	assert_float(r.position.x).is_equal_approx(at.x + SPEED * (DT + 0.5), 0.001)


func test_with_nobody_at_all_she_waits() -> void:
	var r: TourRoute = _route()
	r.step(1.0, INF, SPEED, WAIT)
	assert_bool(r.waiting).is_true()
	assert_vector(r.position).is_equal(Vector2.ZERO)


func test_the_speed_and_distance_are_arguments() -> void:
	var r: TourRoute = _route()
	r.step(1.0, 700.0, 50.0, 800.0)
	assert_vector(r.position).is_equal_approx(Vector2(50, 0), Vector2(0.001, 0.001))
	r.step(1.0, 801.0, 50.0, 800.0)
	assert_vector(r.position).is_equal_approx(Vector2(50, 0), Vector2(0.001, 0.001))


func test_the_current_stop_is_the_number_of_plaques_chalked() -> void:
	for n: int in 4:
		assert_int(TourRoute.current_stop(n)).is_equal(n)
	assert_int(TourRoute.current_stop(4)).is_equal(-1)
	assert_int(TourRoute.current_stop(9)).is_equal(-1)


func test_an_exhibit_opens_once_at_the_current_stop_while_the_tour_runs() -> void:
	# Stop 1 (one plaque chalked, one exhibit seen): its exhibit opens.
	assert_bool(TourRoute.can_inspect(1, 1, 1, true)).is_true()
	# Not twice, not elsewhere, not while the tour does not run.
	assert_bool(TourRoute.can_inspect(1, 2, 1, true)).is_false()
	assert_bool(TourRoute.can_inspect(0, 1, 1, true)).is_false()
	assert_bool(TourRoute.can_inspect(2, 1, 1, true)).is_false()
	assert_bool(TourRoute.can_inspect(1, 1, 1, false)).is_false()
	assert_bool(TourRoute.can_inspect(-1, 0, 0, true)).is_false()


func test_a_plaque_needs_its_exhibit_first_then_chalks() -> void:
	for stop: int in 4:
		assert_int(TourRoute.plaque(stop, stop, stop, true)).is_equal(TourRoute.Plaque.NEED_EXHIBIT)
		assert_int(TourRoute.plaque(stop, stop + 1, stop, true)).is_equal(TourRoute.Plaque.CHALK)
		# Another stop's plaque, or the tour not running: shut.
		assert_int(TourRoute.plaque(stop, stop + 1, stop, false)).is_equal(TourRoute.Plaque.SHUT)
		for other: int in 4:
			if other != stop:
				assert_int(TourRoute.plaque(other, stop + 1, stop, true)).is_equal(TourRoute.Plaque.SHUT)
	# Every plaque chalked: all shut.
	assert_int(TourRoute.plaque(3, 4, 4, true)).is_equal(TourRoute.Plaque.SHUT)


func test_a_plaque_shows_its_chalk_once_passed() -> void:
	assert_bool(TourRoute.is_chalked(0, 0)).is_false()
	assert_bool(TourRoute.is_chalked(0, 1)).is_true()
	assert_bool(TourRoute.is_chalked(1, 1)).is_false()
	assert_bool(TourRoute.is_chalked(3, 4)).is_true()
	assert_bool(TourRoute.is_chalked(-1, 4)).is_false()
