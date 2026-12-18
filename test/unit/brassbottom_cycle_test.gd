extends GdUnitTestSuite
## Slice 4 chunk 13 (plan section 4.9, chunk 13 tests "Brassbottom's
## numbers and salute"): the pure [BrassbottomCycle]. Chop, cleave, cleave,
## repeat; the chop's 1.0 s and the cleave's 0.8 s telegraphs; the blade
## stuck 1.5 s after a chop at x1.5 damage; the Duel route's salute adds
## 0.6 s to every telegraph; the charged Shockwave's 1.5 s stagger cancels a
## wind-up, which comes again; the reach to start each attack.

const DT: float = 1.0 / 60.0
const C = preload("res://src/core/brassbottom_cycle.gd")


func _cycle(duel: bool = false) -> BrassbottomCycle:
	var c := BrassbottomCycle.new()
	c.configure(load("res://src/data/brassbottom_stats.tres") as BrassbottomStats)
	c.duel = duel
	return c


## Ticks [param c] for [param seconds] in range; returns the events seen.
func _run(c: BrassbottomCycle, seconds: float, in_reach: bool = true) -> Array[int]:
	var out: Array[int] = []
	for i: int in roundi(seconds / DT):
		var e: C.Event = c.tick(DT, in_reach)
		if e != C.Event.NONE:
			out.append(int(e))
	return out


func test_the_stats_are_the_plans() -> void:
	var s: BrassbottomStats = load("res://src/data/brassbottom_stats.tres") as BrassbottomStats
	assert_float(s.max_hp).is_equal(600.0)
	assert_float(s.move_speed).is_equal(40.0)
	assert_float(s.chop_telegraph).is_equal(1.0)
	assert_float(s.chop_length).is_equal(140.0)
	assert_float(s.chop_damage).is_equal(30.0)
	assert_float(s.stuck_time).is_equal(1.5)
	assert_float(s.stuck_damage_taken_mult).is_equal(1.5)
	assert_float(s.cleave_arc_deg).is_equal(180.0)
	assert_float(s.cleave_radius).is_equal(100.0)
	assert_float(s.cleave_telegraph).is_equal(0.8)
	assert_float(s.cleave_damage).is_equal(20.0)
	assert_float(s.stagger_time).is_equal(1.5)
	assert_float(s.salute_time).is_equal(0.6)


func test_he_chases_until_the_next_attack_is_in_reach() -> void:
	var c := _cycle()
	assert_array(_run(c, 2.0, false)).is_empty()
	assert_int(c.state).is_equal(C.State.CHASE)
	assert_bool(c.is_planted()).is_false()
	assert_int(c.tick(DT, true)).is_equal(C.Event.TELEGRAPH_STARTED)
	assert_int(c.attack).is_equal(C.Attack.CHOP)


func test_the_rhythm_is_chop_cleave_cleave_repeat() -> void:
	var c := _cycle()
	var attacks: Array[int] = []
	for i: int in 2000:
		if c.tick(DT, true) == C.Event.TELEGRAPH_STARTED:
			attacks.append(int(c.attack))
		if attacks.size() == 6:
			break
	assert_array(attacks).is_equal([C.Attack.CHOP, C.Attack.CLEAVE, C.Attack.CLEAVE,
		C.Attack.CHOP, C.Attack.CLEAVE, C.Attack.CLEAVE])


func test_the_chop_strikes_after_one_second_then_sticks_for_one_and_a_half() -> void:
	var c := _cycle()
	c.tick(DT, true)
	assert_array(_run(c, 1.0 - DT)).is_empty()
	assert_bool(c.is_winding_up()).is_true()
	assert_array(_run(c, DT)).is_equal([C.Event.STRUCK])
	assert_bool(c.is_stuck()).is_true()
	assert_float(c.damage_mult(1.5)).is_equal(1.5)
	assert_array(_run(c, 1.5 - DT, false)).is_empty()
	assert_bool(c.is_stuck()).is_true()
	assert_array(_run(c, DT, false)).is_equal([C.Event.FREED])
	assert_float(c.damage_mult(1.5)).is_equal(1.0)


func test_the_cleave_strikes_after_point_eight_and_does_not_stick() -> void:
	var c := _cycle()
	c.index = 1
	c.tick(DT, true)
	assert_int(c.attack).is_equal(C.Attack.CLEAVE)
	assert_float(c.telegraph_time(C.Attack.CLEAVE)).is_equal(0.8)
	assert_array(_run(c, 0.8 - DT)).is_empty()
	assert_array(_run(c, DT)).is_equal([C.Event.STRUCK])
	assert_bool(c.is_stuck()).is_false()
	assert_float(c.damage_mult(1.5)).is_equal(1.0)


func test_the_duel_salute_adds_point_six_to_every_telegraph() -> void:
	var c := _cycle(true)
	assert_float(c.telegraph_time(C.Attack.CHOP)).is_equal_approx(1.6, 0.0001)
	assert_float(c.telegraph_time(C.Attack.CLEAVE)).is_equal_approx(1.4, 0.0001)
	c.tick(DT, true)
	assert_bool(c.is_saluting()).is_true()
	_run(c, 0.6)
	assert_bool(c.is_saluting()).is_false()
	assert_bool(c.is_winding_up()).is_true()
	assert_array(_run(c, 1.0 - DT)).is_empty()
	assert_array(_run(c, DT)).is_equal([C.Event.STRUCK])
	assert_bool(_cycle(false).is_saluting()).is_false()


func test_a_stagger_cancels_the_wind_up_which_comes_again() -> void:
	var c := _cycle()
	c.tick(DT, true)
	_run(c, 0.5)
	assert_bool(c.stagger()).is_true()
	assert_bool(c.is_staggered()).is_true()
	assert_array(_run(c, 1.5 - DT)).is_empty()
	assert_array(_run(c, DT)).is_equal([C.Event.RECOVERED])
	assert_int(c.tick(DT, true)).is_equal(C.Event.TELEGRAPH_STARTED)
	assert_int(c.attack).is_equal(C.Attack.CHOP)


func test_a_stagger_outside_a_wind_up_interrupts_nothing() -> void:
	var c := _cycle()
	assert_bool(c.stagger()).is_false()
	assert_bool(c.is_staggered()).is_true()


func test_the_reach_is_eighty_percent_of_each_attack() -> void:
	assert_float(C.reach(C.Attack.CHOP, 140.0, 100.0)).is_equal_approx(112.0, 0.0001)
	assert_float(C.reach(C.Attack.CLEAVE, 140.0, 100.0)).is_equal_approx(80.0, 0.0001)


func test_a_reset_starts_the_rhythm_over() -> void:
	var c := _cycle()
	c.index = 2
	c.tick(DT, true)
	c.reset()
	assert_int(c.state).is_equal(C.State.CHASE)
	assert_int(c.next_attack()).is_equal(C.Attack.CHOP)
	assert_float(c.progress()).is_equal(0.0)
