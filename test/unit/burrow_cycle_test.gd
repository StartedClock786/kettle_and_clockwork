extends GdUnitTestSuite
## Chunk 8: the Digger's pure burrow rhythm. Burrowed until in reach, a 0.5 s
## telegraph, surfaced for 2.5 s with one pop-up strike at the moment it
## surfaces, then burrowed again.

const DT: float = 1.0 / 60.0


class Log:
	var events: Array = []


func _cycle(log: Log) -> BurrowCycle:
	var c := BurrowCycle.new(0.5, 2.5, 0.12)
	c.telegraph_started.connect(func() -> void: log.events.append("telegraph"))
	c.surfaced.connect(func() -> void: log.events.append("surfaced"))
	c.strike_ended.connect(func() -> void: log.events.append("strike_end"))
	c.burrowed.connect(func() -> void: log.events.append("burrowed"))
	return c


func _ticks(c: BurrowCycle, count: int, in_reach: bool) -> void:
	for i: int in count:
		c.tick(DT, in_reach)


func test_starts_burrowed_and_unexposed() -> void:
	var c := BurrowCycle.new()
	assert_int(c.state).is_equal(BurrowCycle.State.BURROWED)
	assert_bool(c.is_exposed()).is_false()
	assert_bool(c.is_planted()).is_false()
	assert_bool(c.is_striking()).is_false()


func test_stays_burrowed_while_out_of_reach() -> void:
	var log := Log.new()
	var c: BurrowCycle = _cycle(log)
	_ticks(c, 600, false)
	assert_int(c.state).is_equal(BurrowCycle.State.BURROWED)
	assert_array(log.events).is_empty()


func test_in_reach_starts_the_telegraph_at_once() -> void:
	var log := Log.new()
	var c: BurrowCycle = _cycle(log)
	c.tick(DT, true)
	assert_int(c.state).is_equal(BurrowCycle.State.TELEGRAPH)
	assert_array(log.events).is_equal(["telegraph"])
	assert_bool(c.is_planted()).is_true()
	assert_bool(c.is_exposed()).is_false()


func test_telegraph_lasts_exactly_0_5_seconds() -> void:
	var log := Log.new()
	var c: BurrowCycle = _cycle(log)
	c.tick(DT, true)  # tick 1 starts the telegraph
	_ticks(c, 29, true)  # ticks 2..30: 29 of the 30 telegraph ticks
	assert_int(c.state).is_equal(BurrowCycle.State.TELEGRAPH)
	assert_bool(c.is_exposed()).is_false()
	c.tick(DT, true)  # tick 31 completes 0.5 s
	assert_int(c.state).is_equal(BurrowCycle.State.SURFACED)
	assert_array(log.events).is_equal(["telegraph", "surfaced"])
	assert_bool(c.is_exposed()).is_true()


func test_telegraph_runs_out_even_if_the_target_leaves() -> void:
	var c: BurrowCycle = _cycle(Log.new())
	c.tick(DT, true)
	_ticks(c, 30, false)
	assert_int(c.state).is_equal(BurrowCycle.State.SURFACED)


func test_telegraph_progress_goes_from_0_to_1() -> void:
	var c: BurrowCycle = _cycle(Log.new())
	assert_float(c.telegraph_progress()).is_equal(0.0)
	c.tick(DT, true)
	assert_float(c.telegraph_progress()).is_equal_approx(0.0, 0.0001)
	_ticks(c, 15, true)
	assert_float(c.telegraph_progress()).is_equal_approx(0.5, 0.0001)
	_ticks(c, 15, true)
	assert_float(c.telegraph_progress()).is_equal(0.0)  # surfaced now


func test_surfaced_lasts_exactly_2_5_seconds() -> void:
	var log := Log.new()
	var c: BurrowCycle = _cycle(log)
	_ticks(c, 31, true)  # surfaced on tick 31
	_ticks(c, 149, true)
	assert_int(c.state).is_equal(BurrowCycle.State.SURFACED)
	c.tick(DT, true)  # 150 ticks = 2.5 s
	assert_int(c.state).is_equal(BurrowCycle.State.BURROWED)
	assert_bool(c.is_exposed()).is_false()
	assert_str(str(log.events.back())).is_equal("burrowed")


func test_the_strike_window_is_0_12_seconds_right_after_surfacing() -> void:
	var log := Log.new()
	var c: BurrowCycle = _cycle(log)
	_ticks(c, 31, true)
	assert_bool(c.is_striking()).is_true()
	_ticks(c, 6, true)
	assert_bool(c.is_striking()).is_true()
	c.tick(DT, true)  # 7 ticks = 0.1167 s, still under 0.12
	assert_bool(c.is_striking()).is_true()
	c.tick(DT, true)  # 8 ticks = 0.133 s
	assert_bool(c.is_striking()).is_false()
	assert_array(log.events).is_equal(["telegraph", "surfaced", "strike_end"])


func test_only_one_strike_per_surfacing() -> void:
	var log := Log.new()
	var c: BurrowCycle = _cycle(log)
	_ticks(c, 31 + 149, true)  # the whole surfacing, in reach throughout
	assert_int(log.events.count("surfaced")).is_equal(1)
	assert_int(log.events.count("strike_end")).is_equal(1)
	assert_int(c.strikes_this_surfacing).is_equal(1)


func test_after_burrowing_it_telegraphs_again_if_still_in_reach() -> void:
	var log := Log.new()
	var c: BurrowCycle = _cycle(log)
	_ticks(c, 31 + 150, true)  # one full surfacing
	assert_int(c.strikes_this_surfacing).is_equal(0)
	c.tick(DT, true)
	assert_int(c.state).is_equal(BurrowCycle.State.TELEGRAPH)
	assert_array(log.events).is_equal(
		["telegraph", "surfaced", "strike_end", "burrowed", "telegraph"])


func test_two_surfacings_give_two_strikes() -> void:
	var log := Log.new()
	var c: BurrowCycle = _cycle(log)
	_ticks(c, 2 * (31 + 150), true)
	assert_int(log.events.count("surfaced")).is_equal(2)


func test_a_strike_longer_than_the_surfacing_still_ends() -> void:
	var log := Log.new()
	var c := BurrowCycle.new(0.5, 0.1, 1.0)
	c.strike_ended.connect(func() -> void: log.events.append("strike_end"))
	_ticks(c, 31 + 6, true)
	assert_int(c.state).is_equal(BurrowCycle.State.BURROWED)
	assert_bool(c.is_striking()).is_false()
	assert_array(log.events).is_equal(["strike_end"])


func test_timings_can_change_between_cycles() -> void:
	var c: BurrowCycle = _cycle(Log.new())
	c.telegraph_time = 1.0
	c.tick(DT, true)
	_ticks(c, 59, true)
	assert_int(c.state).is_equal(BurrowCycle.State.TELEGRAPH)
	c.tick(DT, true)
	assert_int(c.state).is_equal(BurrowCycle.State.SURFACED)


func test_remaining_counts_down() -> void:
	var c: BurrowCycle = _cycle(Log.new())
	assert_float(c.remaining()).is_equal(0.0)
	_ticks(c, 31, true)
	assert_float(c.remaining()).is_equal_approx(2.5, 0.0001)
	_ticks(c, 60, true)
	assert_float(c.remaining()).is_equal_approx(1.5, 0.0001)


func test_reset_returns_underground_without_signals() -> void:
	var log := Log.new()
	var c: BurrowCycle = _cycle(log)
	_ticks(c, 31, true)
	log.events.clear()
	c.reset()
	assert_int(c.state).is_equal(BurrowCycle.State.BURROWED)
	assert_bool(c.is_striking()).is_false()
	assert_int(c.strikes_this_surfacing).is_equal(0)
	assert_array(log.events).is_empty()
