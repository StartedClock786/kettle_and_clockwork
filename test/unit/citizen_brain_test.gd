extends GdUnitTestSuite
## Slice 3 chunk 9 (plan section 4.9), pure part: [CitizenBrain] wanders
## between waypoints inside its district at 50 px/s with deterministic 1 to
## 3 s pauses, scatters at 140 px/s from an awake enemy or a landed attack
## within 200 px, walks on after 3 s of calm, and allows one ambient line per
## 20 s.

const DT: float = 1.0 / 60.0
const AREA := Rect2(0, 0, 600, 400)


func _brain(points: Array[Vector2], seed: int = 0, area: Rect2 = AREA) -> CitizenBrain:
	var b := CitizenBrain.new(area, points, seed)
	b.configure(load("res://src/data/citizen_tuning.tres") as CitizenTuning)
	return b


## Ticks [param b] from [param pos] [param n] times; returns the end position.
func _run(b: CitizenBrain, pos: Vector2, n: int, enemies: Array[Vector2] = []) -> Vector2:
	for i: int in n:
		pos += b.step(pos, DT, enemies)
	return pos


func test_defaults_match_the_plan() -> void:
	var t: CitizenTuning = load("res://src/data/citizen_tuning.tres") as CitizenTuning
	assert_float(t.wander_speed).is_equal(50.0)
	assert_float(t.pause_min).is_equal(1.0)
	assert_float(t.pause_max).is_equal(3.0)
	assert_float(t.scatter_radius).is_equal(200.0)
	assert_float(t.scatter_speed).is_equal(140.0)
	assert_float(t.calm_time).is_equal(3.0)
	assert_float(t.ambient_radius).is_equal(60.0)
	assert_float(t.ambient_interval).is_equal(20.0)


func test_walks_to_its_waypoint_at_50_px_per_second() -> void:
	var b := _brain([Vector2(300, 100)])
	var pos: Vector2 = _run(b, Vector2(100, 100), 60)
	assert_float(pos.x).is_equal_approx(150.0, 0.01)
	assert_float(pos.y).is_equal_approx(100.0, 0.01)


func test_pauses_at_a_waypoint_then_walks_to_the_next_and_loops() -> void:
	var b := _brain([Vector2(100, 100), Vector2(150, 100)])
	var pos := Vector2(100, 100)
	pos = _run(b, pos, 1)
	assert_int(b.state).is_equal(CitizenBrain.State.PAUSE)
	var pause: float = b.pause_left
	# Stands still for the whole pause.
	pos = _run(b, pos, int(pause / DT) - 1)
	assert_vector(pos).is_equal(Vector2(100, 100))
	pos = _run(b, pos, 2)
	assert_int(b.state).is_equal(CitizenBrain.State.WALK)
	assert_int(b.target_index).is_equal(1)
	pos = _run(b, pos, 70)
	assert_float(pos.x).is_equal_approx(150.0, 0.01)
	# Back to the first waypoint after the second (looping).
	pos = _run(b, pos, int(3.1 / DT))
	assert_int(b.target_index).is_equal(0)


func test_pauses_are_spread_between_1_and_3_seconds_without_rng() -> void:
	var b := _brain([Vector2.ZERO])
	var seen: Dictionary = {}
	for n: int in 20:
		var p: float = b.pause_for(n)
		assert_float(p).is_between(1.0, 3.0)
		seen[snappedf(p, 0.01)] = true
	assert_int(seen.size()).is_greater(10)
	# The same citizen gives the same sequence; another seed a different one.
	assert_float(_brain([Vector2.ZERO]).pause_for(3)).is_equal(b.pause_for(3))
	assert_float(_brain([Vector2.ZERO], 1).pause_for(3)).is_not_equal(b.pause_for(3))


func test_waypoints_outside_the_district_are_kept_inside_it() -> void:
	var b := _brain([Vector2(-100, 50), Vector2(900, 900)])
	assert_vector(b.waypoints[0]).is_equal(Vector2(0, 50))
	assert_vector(b.waypoints[1]).is_equal(Vector2(600, 400))


func test_a_long_wander_never_leaves_the_district() -> void:
	var b := _brain([Vector2(50, 50), Vector2(550, 60), Vector2(300, 380), Vector2(590, 390)], 7)
	var pos := Vector2(300, 200)
	for i: int in 60 * 120:
		pos += b.step(pos, DT)
		assert_bool(AREA.grow(0.001).has_point(pos)).is_true()


func test_an_awake_enemy_within_200_px_makes_it_run_away_at_140() -> void:
	var b := _brain([Vector2(500, 100)])
	var motion: Vector2 = b.step(Vector2(300, 200), DT, [Vector2(150, 200)])
	assert_bool(b.is_scattering()).is_true()
	assert_float(motion.x).is_equal_approx(140.0 * DT, 0.001)
	assert_float(motion.y).is_equal_approx(0.0, 0.001)


func test_an_enemy_just_beyond_200_px_is_ignored() -> void:
	var b := _brain([Vector2(500, 200)])
	b.step(Vector2(300, 200), DT, [Vector2(99, 200)])
	assert_bool(b.is_scattering()).is_false()
	b.step(Vector2(300, 200), DT, [Vector2(100, 200)])
	assert_bool(b.is_scattering()).is_true()


func test_a_landed_attack_within_200_px_makes_it_run() -> void:
	var b := _brain([Vector2(500, 100)])
	assert_bool(b.hear_hit(Vector2(300, 200), Vector2(300, 401))).is_false()
	assert_bool(b.is_scattering()).is_false()
	assert_bool(b.hear_hit(Vector2(300, 200), Vector2(300, 50))).is_true()
	var motion: Vector2 = b.step(Vector2(300, 200), DT)
	assert_float(motion.y).is_equal_approx(140.0 * DT, 0.001)


func test_it_stops_running_once_out_of_range_of_the_threat() -> void:
	var b := _brain([Vector2(500, 100)], 0, Rect2(-1000, -1000, 3000, 3000))
	b.hear_hit(Vector2(0, 0), Vector2(-100, 0))
	var pos: Vector2 = _run(b, Vector2.ZERO, 60)
	assert_float(pos.x).is_equal_approx(100.0, 0.01)
	assert_bool(b.is_scattering()).is_true()


func test_back_to_wandering_after_3_seconds_of_calm() -> void:
	var b := _brain([Vector2(500, 100)], 0, Rect2(-1000, -1000, 3000, 3000))
	b.hear_hit(Vector2.ZERO, Vector2(-50, 0))
	var pos: Vector2 = _run(b, Vector2.ZERO, int(2.9 / DT))
	assert_bool(b.is_scattering()).is_true()
	pos = _run(b, pos, int(0.2 / DT))
	assert_bool(b.is_scattering()).is_false()
	assert_int(b.state).is_equal(CitizenBrain.State.WALK)


func test_calm_only_counts_while_no_enemy_is_near() -> void:
	var b := _brain([Vector2(500, 100)], 0, AREA)
	var pos := Vector2(5, 5)  # cornered: it cannot get away
	var enemy: Array[Vector2] = [Vector2(50, 50)]
	pos = _run(b, pos, int(5.0 / DT), enemy)
	assert_bool(b.is_scattering()).is_true()
	assert_float(b.calm_left).is_equal(3.0)
	pos = _run(b, pos, int(3.1 / DT))
	assert_bool(b.is_scattering()).is_false()


func test_running_is_kept_inside_the_district() -> void:
	var b := _brain([Vector2(300, 200)])
	var pos: Vector2 = _run(b, Vector2(20, 200), 120, [Vector2(120, 200)])
	assert_float(pos.x).is_equal(0.0)
	assert_bool(AREA.has_point(pos)).is_true()


func test_one_ambient_line_per_20_seconds_in_order() -> void:
	var b := _brain([Vector2(100, 100)])
	assert_int(b.try_line(70.0, 60.0, 2)).is_equal(-1)
	assert_int(b.try_line(60.0, 60.0, 2)).is_equal(0)
	assert_int(b.try_line(10.0, 60.0, 2)).is_equal(-1)
	_run(b, Vector2(100, 100), int(19.9 / DT))
	assert_int(b.try_line(10.0, 60.0, 2)).is_equal(-1)
	_run(b, Vector2(100, 100), int(0.2 / DT))
	assert_int(b.try_line(10.0, 60.0, 2)).is_equal(1)
	_run(b, Vector2(100, 100), int(20.1 / DT))
	assert_int(b.try_line(10.0, 60.0, 2)).is_equal(0)


func test_no_ambient_line_while_scattering_or_without_lines() -> void:
	var b := _brain([Vector2(100, 100)])
	assert_int(b.try_line(10.0, 60.0, 0)).is_equal(-1)
	b.alarm(Vector2(90, 100))
	assert_int(b.try_line(10.0, 60.0, 2)).is_equal(-1)


func test_configure_reads_live_values() -> void:
	var t := CitizenTuning.new()
	t.wander_speed = 100.0
	var b := CitizenBrain.new(AREA, [Vector2(500, 100)])
	b.configure(t)
	var motion: Vector2 = b.step(Vector2(100, 100), 1.0)
	assert_float(motion.x).is_equal_approx(100.0, 0.001)


# --- the daily round (user, 28 Dec 2026) ---

func _round(points: Array[Vector2], pauses: Array[float], shelters: Array[bool] = []) -> CitizenBrain:
	var b := CitizenBrain.new(Rect2(), points)
	b.pauses = pauses
	b.shelters = shelters
	return b


func test_it_walks_round_a_corner_without_standing_still() -> void:
	var b: CitizenBrain = _round([Vector2(100, 0), Vector2(100, 100), Vector2.ZERO], [0.0, 2.0, 2.0])
	var pos := Vector2.ZERO
	for i: int in 239:
		var motion: Vector2 = b.step(pos, 1.0 / 60.0)
		# Never a tick without a step; across the corner it is a little shorter.
		assert_float(motion.length()).is_between(0.5, 50.0 / 60.0 + 0.001)
		pos += motion
	assert_float(pos.x).is_equal_approx(100.0, 0.01)
	assert_float(pos.y).is_greater(98.0)


func test_it_stays_at_a_stop_for_as_long_as_the_stop_says() -> void:
	var b: CitizenBrain = _round([Vector2.ZERO, Vector2(100, 0)], [6.0, 2.0])
	b.step(Vector2.ZERO, 0.1)
	assert_bool(b.is_pausing()).is_true()
	for i: int in 59:
		b.step(Vector2.ZERO, 0.1)
	assert_bool(b.is_pausing()).is_true()
	b.step(Vector2.ZERO, 0.11)
	assert_bool(b.is_pausing()).is_false()
	assert_int(b.target_index).is_equal(1)


func test_indoors_nothing_scares_it_and_it_waits_until_the_street_is_clear() -> void:
	var b: CitizenBrain = _round([Vector2.ZERO, Vector2(100, 0)], [1.0, 1.0], [true, false])
	b.step(Vector2.ZERO, 0.1)
	assert_bool(b.is_sheltered()).is_true()
	assert_bool(b.hear_hit(Vector2.ZERO, Vector2(10, 0))).is_false()
	for i: int in 50:
		b.step(Vector2.ZERO, 0.1, [Vector2(50, 0)])
	assert_bool(b.is_sheltered()).is_true()
	assert_bool(b.is_scattering()).is_false()
	for i: int in 31:
		b.step(Vector2.ZERO, 0.1)
	assert_bool(b.is_sheltered()).is_false()


func test_a_stop_it_cannot_reach_is_skipped() -> void:
	var b: CitizenBrain = _round([Vector2(100, 0), Vector2(0, 100)], [1.0, 1.0])
	for i: int in 12:
		b.step(Vector2.ZERO, 0.1)  # a wall: it never moves
	assert_int(b.target_index).is_equal(1)


func test_after_a_fright_it_rejoins_its_round_where_that_is_nearest() -> void:
	var b: CitizenBrain = _round([Vector2.ZERO, Vector2(1000, 0), Vector2(1000, 1000), Vector2(0, 1000)],
		[1.0, 1.0, 1.0, 1.0])
	b.alarm(Vector2(500, 500))
	var pos := Vector2(900, 700)  # beside the leg that ends at the third stop
	b.step(pos, b.calm_time + 0.1)
	assert_bool(b.is_scattering()).is_false()
	assert_int(b.target_index).is_equal(2)


# --- a round through two districts ---

const HOME := Rect2(0, 0, 1000, 400)
const ACROSS := Rect2(0, 400, 1000, 600)


## Home round 0 to 1, the way across down at x 300 and up at x 380, and a visit
## at (800, 500), stop 5.
func _visitor() -> CitizenBrain:
	var b := CitizenBrain.new(HOME, [Vector2(600, 100), Vector2(600, 200), Vector2(300, 200),
		Vector2(300, 600), Vector2(800, 600), Vector2(800, 500), Vector2(800, 600), Vector2(380, 600),
		Vector2(380, 100)] as Array[Vector2], 0, ACROSS)
	b.pauses = [1.0, 1.0, 0.0, 0.0, 0.0, 2.0, 0.0, 0.0, 0.0]
	b.visit_stop = 5
	return b


func test_only_a_marked_round_keeps_its_waypoints_in_a_second_district() -> void:
	assert_vector(_visitor().waypoints[5]).is_equal(Vector2(800, 500))
	var bound := CitizenBrain.new(HOME, [Vector2(300, 600)] as Array[Vector2])
	assert_vector(bound.waypoints[0]).is_equal(Vector2(300, 400))
	# Running, it stays in one of the two.
	assert_vector(_visitor().clamp_point(Vector2(1100, 700))).is_equal(Vector2(1000, 700))
	assert_vector(_visitor().clamp_point(Vector2(-5, 100))).is_equal(Vector2(0, 100))


func test_after_a_fright_it_goes_on_on_the_side_it_is_on() -> void:
	# [where, was at the stop already] -> the stop it goes on to.
	for want: Array in [
			[Vector2(310, 500), false, 3],  # on the way across: on down
			[Vector2(390, 300), true, 8],   # on the way across: on up
			[Vector2(500, 390), false, 2],  # home, beside it: first to where it begins
			[Vector2(800, 390), false, 1],  # just above the stop, with the wall between
			[Vector2(800, 410), false, 5],
			[Vector2(500, 420), true, 7],   # across, beside it
			[Vector2(800, 520), true, 6],
			[Vector2(610, 90), true, 0]]:
		var b := _visitor()
		b.visited = want[1]
		b.alarm(want[0])
		assert_int(b.rejoin_target(want[0])).override_failure_message(str(want)).is_equal(want[2])


func test_stopped_on_its_way_it_never_heads_for_the_other_side() -> void:
	for at: Vector2 in [Vector2(900, 380), Vector2(900, 420)]:
		var b := _visitor()
		for i: int in b.waypoints.size():
			b.resume(i, false, 0.0)
			# It cannot move an inch.
			for tick: int in int(1.2 / DT):
				b.step(at, DT)
			if b.target_index != i:
				assert_bool(ACROSS.has_point(b.waypoints[b.target_index])).is_equal(ACROSS.has_point(at))


func test_it_goes_there_every_time_round() -> void:
	var b := _visitor()
	var pos: Vector2 = b.waypoints[0]
	var visits: int = 0
	for i: int in int(130.0 / DT):
		var was: bool = b.is_pausing()
		pos += b.step(pos, DT)
		if b.is_pausing() and not was and b.target_index == b.visit_stop:
			visits += 1
			assert_bool(b.visited).is_false()
	assert_int(visits).is_equal(2)
