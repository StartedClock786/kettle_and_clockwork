extends GdUnitTestSuite
## Slice 3 chunk 4: the pure HeavyCycle (plan section 4.4). The 0.9 s
## wind-up, the slam window, 2.5 s start to start, and the stagger: it
## cancels a wind-up, closes a slam window, lasts 1.2 s, refreshes, and the
## interval keeps counting through it.

const DT: float = 1.0 / 60.0


func _cycle() -> HeavyCycle:
	var c := HeavyCycle.new()
	c.configure(load("res://src/data/heavy_stats.tres") as EnemyStats)
	return c


func _count(sig: Signal) -> Array:
	var got: Array = []
	sig.connect(func() -> void: got.append(true))
	return got


func _run(c: HeavyCycle, ticks: int, can_attack: bool = true) -> void:
	for i: int in ticks:
		c.tick(DT, can_attack)


func test_configure_reads_the_shipped_heavy_values() -> void:
	var c: HeavyCycle = _cycle()
	assert_float(c.windup_time).is_equal(0.9)
	assert_float(c.stagger_time).is_equal(1.2)
	assert_float(c.interval.duration).is_equal(2.5)
	assert_float(c.active_time).is_equal(0.12)


func test_no_windup_without_a_target_in_range() -> void:
	var c: HeavyCycle = _cycle()
	_run(c, 120, false)
	assert_int(c.state).is_equal(HeavyCycle.State.CHASE)
	assert_bool(c.is_planted()).is_false()


func test_windup_lasts_0_9_s_then_the_slam() -> void:
	var c: HeavyCycle = _cycle()
	var slams: Array = _count(c.slam_started)
	_run(c, 1)
	assert_int(c.state).is_equal(HeavyCycle.State.WINDUP)
	# 0.9 s = 54 ticks after the wind-up began.
	_run(c, 53)
	assert_int(slams.size()).is_equal(0)
	assert_float(c.windup_progress()).is_greater(0.95)
	_run(c, 1)
	assert_int(slams.size()).is_equal(1)
	assert_int(c.state).is_equal(HeavyCycle.State.SLAM)


func test_the_windup_commits_even_when_the_target_leaves() -> void:
	var c: HeavyCycle = _cycle()
	var slams: Array = _count(c.slam_started)
	_run(c, 1)
	_run(c, 54, false)
	assert_int(slams.size()).is_equal(1)


func test_the_slam_window_closes_after_the_active_time() -> void:
	var c: HeavyCycle = _cycle()
	var ends: Array = _count(c.slam_ended)
	_run(c, 55)
	# 0.12 s is 7.2 ticks: still live after 7, closed on the 8th.
	_run(c, 7, false)
	assert_int(ends.size()).is_equal(0)
	_run(c, 1, false)
	assert_int(ends.size()).is_equal(1)
	assert_int(c.state).is_equal(HeavyCycle.State.CHASE)


func test_slams_are_2_5_s_apart_start_to_start() -> void:
	var c: HeavyCycle = _cycle()
	var starts: Array[int] = []
	c.windup_started.connect(func() -> void: starts.append(-1))
	for t: int in range(1, 400):
		var before: int = starts.size()
		c.tick(DT, true)
		if starts.size() > before:
			starts[starts.size() - 1] = t
	assert_array(starts).is_equal([1, 151, 301])


func test_stagger_cancels_a_windup_and_lasts_1_2_s() -> void:
	var c: HeavyCycle = _cycle()
	var slams: Array = _count(c.slam_started)
	var ended: Array = _count(c.stagger_ended)
	var interrupted: Array = []
	c.stagger_started.connect(func(i: bool) -> void: interrupted.append(i))
	_run(c, 30)
	assert_bool(c.stagger()).is_true()
	assert_array(interrupted).is_equal([true])
	assert_bool(c.is_staggered()).is_true()
	assert_bool(c.is_planted()).is_true()
	# 1.2 s = 72 ticks.
	_run(c, 71)
	assert_bool(c.is_staggered()).is_true()
	_run(c, 1)
	assert_bool(c.is_staggered()).is_false()
	assert_int(ended.size()).is_equal(1)
	assert_int(slams.size()).is_equal(0)


func test_stagger_while_chasing_is_not_an_interrupt() -> void:
	var c: HeavyCycle = _cycle()
	assert_bool(c.stagger()).is_false()
	assert_bool(c.is_staggered()).is_true()
	_run(c, 71, true)
	assert_bool(c.is_staggered()).is_true()


func test_stagger_closes_a_slam_window() -> void:
	var c: HeavyCycle = _cycle()
	var ends: Array = _count(c.slam_ended)
	_run(c, 55)
	assert_int(c.state).is_equal(HeavyCycle.State.SLAM)
	c.stagger()
	assert_int(ends.size()).is_equal(1)
	assert_bool(c.is_staggered()).is_true()


func test_a_new_stagger_refreshes_the_time_left() -> void:
	var c: HeavyCycle = _cycle()
	c.stagger()
	_run(c, 36, false)
	c.stagger()
	_run(c, 71, false)
	assert_bool(c.is_staggered()).is_true()
	_run(c, 1, false)
	assert_bool(c.is_staggered()).is_false()


func test_the_interval_keeps_counting_through_a_stagger() -> void:
	var c: HeavyCycle = _cycle()
	var starts: Array[int] = []
	c.windup_started.connect(func() -> void: starts.append(-1))
	for t: int in range(1, 200):
		var before: int = starts.size()
		if t == 20:
			c.stagger()
		c.tick(DT, true)
		if starts.size() > before:
			starts[starts.size() - 1] = t
	# Wind-up at tick 1, staggered from tick 20 to tick 91; the next
	# wind-up still waits for the 2.5 s interval (tick 151), not longer.
	assert_array(starts).is_equal([1, 151])


func test_a_zero_stagger_does_nothing() -> void:
	var c: HeavyCycle = _cycle()
	_run(c, 1)
	assert_bool(c.stagger(0.0)).is_false()
	assert_int(c.state).is_equal(HeavyCycle.State.WINDUP)


func test_reset_returns_to_chase_with_the_interval_ready() -> void:
	var c: HeavyCycle = _cycle()
	_run(c, 10)
	c.stagger()
	c.reset()
	assert_int(c.state).is_equal(HeavyCycle.State.CHASE)
	assert_bool(c.interval.is_ready()).is_true()
	assert_float(c.stagger_remaining()).is_equal(0.0)
