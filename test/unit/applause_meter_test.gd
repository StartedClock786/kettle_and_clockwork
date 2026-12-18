extends GdUnitTestSuite
## Slice 4 chunk 13 (plan section 4.8 quest 8, chunk 13 tests "every
## applause rule"): the pure [ApplauseMeter]. A ricochet chain of 3 pays +8
## once; +4 per kill and +10 more for a finisher; +5 for every 10 s without
## taking damage (taking damage starts over); after 3 s without dealing
## damage it drains 4/s (dealing damage stops it); at 60 or more a rose
## every 6 s, below 25 a cabbage, nothing between; full at 100; it stays
## between 0 and 100; the tuning defaults and a configure.

const DT: float = 1.0 / 60.0


func _meter(start: float = 40.0) -> ApplauseMeter:
	var m := ApplauseMeter.new(start)
	m.configure(load("res://src/data/quest_minigame_tuning.tres") as QuestMinigameTuning)
	return m


## Ticks [param m] for [param seconds] in 1/60 s steps; returns the throws.
func _run(m: ApplauseMeter, seconds: float, keep_dealing: bool = false) -> Array[int]:
	var out: Array[int] = []
	for i: int in roundi(seconds / DT):
		if keep_dealing:
			m.dealt()
		var t: ApplauseMeter.Throw = m.tick(DT)
		if t != ApplauseMeter.Throw.NONE:
			out.append(int(t))
	return out


func test_the_defaults_are_the_plans() -> void:
	var m := _meter()
	assert_float(m.max_value).is_equal(100.0)
	assert_int(m.chain_min).is_equal(3)
	assert_float(m.chain_bonus).is_equal(8.0)
	assert_float(m.heavy_kill_bonus).is_equal(10.0)
	assert_float(m.no_hit_bonus).is_equal(5.0)
	assert_float(m.no_hit_period).is_equal(10.0)
	assert_float(m.kill_bonus).is_equal(4.0)
	assert_float(m.drain_delay).is_equal(3.0)
	assert_float(m.drain_rate).is_equal(4.0)
	assert_float(m.rose_threshold).is_equal(60.0)
	assert_float(m.rose_interval).is_equal(6.0)
	assert_float(m.cabbage_threshold).is_equal(25.0)
	var t: QuestMinigameTuning = load("res://src/data/quest_minigame_tuning.tres") as QuestMinigameTuning
	assert_float(t.rose_heal).is_equal(10.0)
	assert_float(t.rose_drop_radius).is_equal(200.0)
	assert_float(t.applause_start).is_equal(25.0)


func test_a_chain_pays_once_on_the_hit_that_reaches_three() -> void:
	var m := _meter()
	assert_float(m.chain(1)).is_equal(0.0)
	assert_float(m.chain(2)).is_equal(0.0)
	assert_float(m.chain(3)).is_equal(8.0)
	assert_float(m.chain(4)).is_equal(0.0)
	assert_float(m.chain(0)).is_equal(0.0)
	assert_float(m.value).is_equal(48.0)


func test_a_kill_pays_four_and_a_finisher_ten_more() -> void:
	var m := _meter()
	assert_float(m.kill(false)).is_equal(4.0)
	assert_float(m.kill(true)).is_equal(14.0)
	assert_float(m.value).is_equal(58.0)


func test_every_ten_seconds_without_a_hit_pays_five() -> void:
	var m := _meter()
	_run(m, 9.9, true)
	assert_float(m.value).is_equal(40.0)
	_run(m, 0.1, true)
	assert_float(m.value).is_equal(45.0)
	_run(m, 10.0, true)
	assert_float(m.value).is_equal(50.0)


func test_taking_damage_starts_the_streak_over() -> void:
	var m := _meter()
	_run(m, 9.0, true)
	m.hurt()
	_run(m, 9.0, true)
	assert_float(m.value).is_equal(40.0)
	_run(m, 1.0, true)
	assert_float(m.value).is_equal(45.0)


func test_it_drains_four_a_second_after_three_seconds_without_dealing_damage() -> void:
	var m := _meter(50.0)
	m.no_hit_period = 0.0
	_run(m, 3.0)
	assert_float(m.value).is_equal_approx(50.0, 0.01)
	_run(m, 1.0)
	assert_float(m.value).is_equal_approx(46.0, 0.01)
	_run(m, 2.5)
	assert_float(m.value).is_equal_approx(36.0, 0.01)


func test_dealing_damage_stops_the_drain_and_starts_the_delay_over() -> void:
	var m := _meter(50.0)
	m.no_hit_period = 0.0
	_run(m, 4.0)
	assert_float(m.value).is_equal_approx(46.0, 0.01)
	m.dealt()
	_run(m, 2.9)
	assert_float(m.value).is_equal_approx(46.0, 0.01)
	_run(m, 1.1)
	assert_float(m.value).is_equal_approx(42.0, 0.05)


func test_a_happy_crowd_throws_a_rose_every_six_seconds() -> void:
	var m := _meter(60.0)
	m.no_hit_period = 0.0
	assert_int(m.mood()).is_equal(ApplauseMeter.Throw.ROSE)
	assert_array(_run(m, 5.9, true)).is_empty()
	assert_array(_run(m, 0.1, true)).is_equal([ApplauseMeter.Throw.ROSE])
	assert_array(_run(m, 12.0, true)).is_equal([ApplauseMeter.Throw.ROSE, ApplauseMeter.Throw.ROSE])


func test_a_bored_crowd_throws_cabbages_and_a_middling_one_nothing() -> void:
	var bored := _meter(24.0)
	bored.no_hit_period = 0.0
	assert_int(bored.mood()).is_equal(ApplauseMeter.Throw.CABBAGE)
	assert_array(_run(bored, 6.0, true)).is_equal([ApplauseMeter.Throw.CABBAGE])
	var middling := _meter(25.0)
	middling.no_hit_period = 0.0
	assert_int(middling.mood()).is_equal(ApplauseMeter.Throw.NONE)
	assert_array(_run(middling, 30.0, true)).is_empty()
	var nearly := _meter(59.0)
	nearly.no_hit_period = 0.0
	assert_array(_run(nearly, 30.0, true)).is_empty()


func test_a_change_of_mood_waits_a_whole_interval_for_its_first_throw() -> void:
	var m := _meter(50.0)
	m.no_hit_period = 0.0
	_run(m, 4.0, true)
	m.add(20.0)
	assert_array(_run(m, 5.9, true)).is_empty()
	assert_array(_run(m, 0.1, true)).is_equal([ApplauseMeter.Throw.ROSE])


func test_full_at_the_top_and_kept_between_zero_and_the_top() -> void:
	var m := _meter(95.0)
	assert_bool(m.is_full()).is_false()
	assert_float(m.kill(true)).is_equal(5.0)
	assert_float(m.value).is_equal(100.0)
	assert_bool(m.is_full()).is_true()
	assert_float(m.fraction()).is_equal(1.0)
	m.add(-500.0)
	assert_float(m.value).is_equal(0.0)
	var drained := _meter(2.0)
	drained.no_hit_period = 0.0
	_run(drained, 10.0)
	assert_float(drained.value).is_equal(0.0)


func test_a_reset_clears_every_timer() -> void:
	var m := _meter(70.0)
	_run(m, 5.0)
	m.reset(25.0)
	assert_float(m.value).is_equal(25.0)
	assert_float(m.since_hurt).is_equal(0.0)
	assert_float(m.since_dealt).is_equal(0.0)
	assert_float(m.throw_left).is_equal(0.0)


func test_configure_reads_the_live_values() -> void:
	var t: QuestMinigameTuning = (load("res://src/data/quest_minigame_tuning.tres") as QuestMinigameTuning) \
		.duplicate() as QuestMinigameTuning
	t.kill_bonus = 7.0
	t.chain_min = 2
	t.applause_max = 50.0
	var m := ApplauseMeter.new(80.0)
	m.configure(t)
	assert_float(m.value).is_equal(50.0)
	m.reset(10.0)
	assert_float(m.kill(false)).is_equal(7.0)
	assert_float(m.chain(2)).is_equal(8.0)
