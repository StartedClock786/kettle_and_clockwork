extends GdUnitTestSuite

const DT: float = 1.0 / 60.0


class Log:
	var events: Array = []


func _cycle(log: Log) -> MeleeCycle:
	var c := MeleeCycle.new(0.4, 0.12, 1.2)
	c.windup_started.connect(func() -> void: log.events.append("windup"))
	c.strike_started.connect(func() -> void: log.events.append("strike"))
	c.strike_ended.connect(func() -> void: log.events.append("end"))
	return c


func _ticks(c: MeleeCycle, count: int, can_attack: bool) -> void:
	for i: int in count:
		c.tick(DT, can_attack)


func test_starts_chasing() -> void:
	var c := MeleeCycle.new()
	assert_int(c.state).is_equal(MeleeCycle.State.CHASE)
	assert_bool(c.is_planted()).is_false()


func test_does_not_attack_when_out_of_range() -> void:
	var log := Log.new()
	var c: MeleeCycle = _cycle(log)
	_ticks(c, 300, false)
	assert_array(log.events).is_empty()
	assert_int(c.state).is_equal(MeleeCycle.State.CHASE)


func test_in_range_starts_the_windup_at_once() -> void:
	var log := Log.new()
	var c: MeleeCycle = _cycle(log)
	c.tick(DT, true)
	assert_int(c.state).is_equal(MeleeCycle.State.WINDUP)
	assert_array(log.events).is_equal(["windup"])
	assert_bool(c.is_planted()).is_true()


func test_windup_lasts_exactly_0_4_seconds_before_the_strike() -> void:
	var log := Log.new()
	var c: MeleeCycle = _cycle(log)
	c.tick(DT, true)  # tick 1 starts the wind-up
	_ticks(c, 23, true)  # ticks 2..24: 0.4 s counted from tick 2 is not over yet
	assert_array(log.events).is_equal(["windup"])
	c.tick(DT, true)  # tick 25 completes 24 wind-up ticks (0.4 s)
	assert_array(log.events).is_equal(["windup", "strike"])
	assert_int(c.state).is_equal(MeleeCycle.State.STRIKE)


func test_strike_lasts_0_12_seconds() -> void:
	var log := Log.new()
	var c: MeleeCycle = _cycle(log)
	_ticks(c, 25, true)  # into the strike
	_ticks(c, 6, true)
	assert_array(log.events).is_equal(["windup", "strike"])
	c.tick(DT, true)  # 7 ticks = 0.1167 s ... the 8th ends it
	c.tick(DT, true)
	assert_array(log.events).is_equal(["windup", "strike", "end"])
	assert_int(c.state).is_equal(MeleeCycle.State.CHASE)


func test_attack_commits_even_if_the_target_leaves() -> void:
	var log := Log.new()
	var c: MeleeCycle = _cycle(log)
	c.tick(DT, true)
	_ticks(c, 40, false)  # target ran away
	assert_array(log.events).is_equal(["windup", "strike", "end"])


func test_interval_counts_from_the_start_of_one_attack_to_the_next() -> void:
	var log := Log.new()
	var c: MeleeCycle = _cycle(log)
	_ticks(c, 72, true)  # attack 1 started at tick 1; 1.2 s = 72 ticks
	assert_int(log.events.count("windup")).is_equal(1)
	c.tick(DT, true)  # tick 73: interval over, attack 2 starts
	assert_int(log.events.count("windup")).is_equal(2)


func test_no_second_attack_before_the_interval() -> void:
	var log := Log.new()
	var c: MeleeCycle = _cycle(log)
	_ticks(c, 71, true)
	assert_int(log.events.count("windup")).is_equal(1)


func test_windup_progress_goes_from_zero_to_one() -> void:
	var c := MeleeCycle.new(0.4, 0.12, 1.2)
	assert_float(c.windup_progress()).is_equal(0.0)
	c.tick(DT, true)
	assert_float(c.windup_progress()).is_equal(0.0)
	_ticks(c, 12, true)
	assert_float(c.windup_progress()).is_equal_approx(0.5, 0.05)
	_ticks(c, 12, true)  # strike starts
	assert_float(c.windup_progress()).is_equal(0.0)


func test_reset_goes_back_to_chasing_and_ready() -> void:
	var c := MeleeCycle.new(0.4, 0.12, 1.2)
	_ticks(c, 10, true)
	c.reset()
	assert_int(c.state).is_equal(MeleeCycle.State.CHASE)
	assert_bool(c.interval.is_ready()).is_true()
	assert_bool(c.is_planted()).is_false()


func test_timing_is_independent_of_tick_rate() -> void:
	# Lambdas capture plain variables by value, so record into arrays.
	var c := MeleeCycle.new(0.4, 0.12, 1.2)
	var elapsed: Array = [0.0]
	var started_at: Array = []
	var struck_at: Array = []
	c.windup_started.connect(func() -> void: started_at.append(elapsed[0]))
	c.strike_started.connect(func() -> void: struck_at.append(elapsed[0]))
	for i: int in 40:
		elapsed[0] += 1.0 / 30.0
		c.tick(1.0 / 30.0, true)
	assert_array(started_at).is_not_empty()
	assert_array(struck_at).is_not_empty()
	assert_float(float(struck_at[0]) - float(started_at[0])).is_equal_approx(0.4, 1.0 / 30.0)
