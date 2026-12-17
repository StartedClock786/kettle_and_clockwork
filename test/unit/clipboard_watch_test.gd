extends GdUnitTestSuite
## Slice 4 chunk 8 (plan section 4.8 quest 3): *Off With His Head*'s
## [ClipboardWatch]. Crackwell's fixed cycle (3.0, 2.5, 3.5, 2.8 s down,
## 1.6 s up between, no RNG), checked at every edge one tick either side;
## the four actions in order; an action while she looks up resets the show
## (from the top: actions, cycle and gag); a wrong spot changes nothing;
## the gag skips one look-up, once per show.

const R := ClipboardWatch.Result
const DT: float = 1.0 / 60.0
const DOWNS: Array[float] = [3.0, 2.5, 3.5, 2.8]
const UP: float = 1.6


func _watch(done: int = 0) -> ClipboardWatch:
	return ClipboardWatch.new(PackedFloat32Array(DOWNS), UP, done)


func _ticks(w: ClipboardWatch, n: int) -> void:
	for i: int in n:
		w.tick(DT)


## Whole ticks of 1/60 s in [param seconds].
static func _t(seconds: float) -> int:
	return roundi(seconds * 60.0)


func test_the_defaults_are_the_plans() -> void:
	var w := ClipboardWatch.new()
	var t := QuestMinigameTuning.new()
	var saved: QuestMinigameTuning = load("res://src/data/quest_minigame_tuning.tres")
	for downs: PackedFloat32Array in [w.downs, t.clip_down, saved.clip_down]:
		assert_int(downs.size()).is_equal(4)
		for i: int in 4:
			assert_float(downs[i]).is_equal_approx(DOWNS[i], 0.0001)
	for up: float in [w.up_time, t.clip_up, saved.clip_up]:
		assert_float(up).is_equal_approx(1.6, 0.0001)
	assert_array(ClipboardWatch.ACTIONS).is_equal([&"trapdoor", &"fennick", &"cabbage", &"jam"])


func test_she_starts_looking_down() -> void:
	var w := _watch()
	assert_bool(w.looking_up()).is_false()
	assert_float(w.time_left()).is_equal_approx(3.0, 0.0001)
	assert_str(String(w.next_action())).is_equal("trapdoor")


func test_every_edge_of_two_whole_cycles_one_tick_either_side() -> void:
	var w := _watch()
	var at: int = 0
	for lap: int in 2:
		for d: float in DOWNS:
			# Down for the whole look down: up exactly at its end, not a tick before.
			_ticks(w, _t(d) - 1)
			at += _t(d) - 1
			assert_bool(w.looking_up()).override_failure_message("tick %d" % at).is_false()
			_ticks(w, 1)
			at += 1
			assert_bool(w.looking_up()).override_failure_message("tick %d" % at).is_true()
			# Up for 1.6 s: down again exactly at its end.
			_ticks(w, _t(UP) - 1)
			at += _t(UP) - 1
			assert_bool(w.looking_up()).override_failure_message("tick %d" % at).is_true()
			_ticks(w, 1)
			at += 1
			assert_bool(w.looking_up()).override_failure_message("tick %d" % at).is_false()


func test_a_big_step_runs_through_several_periods() -> void:
	var w := _watch()
	w.tick(3.0 + 1.6 + 2.5 + 0.5)
	assert_bool(w.looking_up()).is_true()
	assert_float(w.time_left()).is_equal_approx(1.1, 0.001)


func test_the_four_actions_in_order_while_she_looks_down() -> void:
	var w := _watch()
	for action: StringName in ClipboardWatch.ACTIONS:
		assert_int(w.act(action)).is_equal(R.DONE)
	assert_bool(w.is_finished()).is_true()
	assert_int(w.done).is_equal(4)
	assert_str(String(w.next_action())).is_equal("")
	assert_int(w.act(ClipboardWatch.JAM)).is_equal(R.FINISHED)


func test_a_spot_out_of_order_changes_nothing() -> void:
	var w := _watch()
	for wrong: StringName in [ClipboardWatch.FENNICK, ClipboardWatch.CABBAGE, ClipboardWatch.JAM]:
		assert_int(w.act(wrong)).is_equal(R.NOT_YET)
	assert_int(w.done).is_equal(0)
	assert_int(w.act(ClipboardWatch.TRAPDOOR)).is_equal(R.DONE)
	assert_int(w.act(ClipboardWatch.TRAPDOOR)).is_equal(R.NOT_YET)
	assert_int(w.done).is_equal(1)
	assert_int(w.act(&"axe")).is_equal(R.UNKNOWN)


func test_a_wrong_spot_while_she_looks_up_is_not_caught() -> void:
	var w := _watch(2)
	_ticks(w, _t(3.0))
	assert_bool(w.looking_up()).is_true()
	assert_int(w.act(ClipboardWatch.TRAPDOOR)).is_equal(R.NOT_YET)
	assert_int(w.done).is_equal(2)


func test_an_action_while_she_looks_up_starts_the_show_over() -> void:
	var w := _watch()
	assert_int(w.act(ClipboardWatch.TRAPDOOR)).is_equal(R.DONE)
	assert_int(w.act(ClipboardWatch.FENNICK)).is_equal(R.DONE)
	_ticks(w, _t(3.0 + 1.6 + 2.5))
	assert_bool(w.looking_up()).is_true()
	assert_int(w.act(ClipboardWatch.CABBAGE)).is_equal(R.CAUGHT)
	assert_int(w.done).is_equal(0)
	assert_int(w.catches).is_equal(1)
	# From the top: the cycle starts again at her first look down.
	assert_bool(w.looking_up()).is_false()
	assert_float(w.time_left()).is_equal_approx(3.0, 0.0001)
	assert_str(String(w.next_action())).is_equal("trapdoor")


func test_caught_at_the_first_tick_of_a_look_up_not_at_the_last_tick_before() -> void:
	var a := _watch()
	_ticks(a, _t(3.0) - 1)
	assert_int(a.act(ClipboardWatch.TRAPDOOR)).is_equal(R.DONE)
	var b := _watch()
	_ticks(b, _t(3.0))
	assert_int(b.act(ClipboardWatch.TRAPDOOR)).is_equal(R.CAUGHT)
	# And free again on the first tick after the look up.
	var c := _watch()
	_ticks(c, _t(3.0 + 1.6) - 1)
	assert_int(c.act(ClipboardWatch.TRAPDOOR)).is_equal(R.CAUGHT)
	var d := _watch()
	_ticks(d, _t(3.0 + 1.6))
	assert_int(d.act(ClipboardWatch.TRAPDOOR)).is_equal(R.DONE)


func test_the_gag_skips_her_next_look_up_once() -> void:
	var w := _watch()
	assert_bool(w.use_gag()).is_true()
	assert_bool(w.use_gag()).is_false()
	# 3.0 down, then (skipped up) straight into the 2.5 look down.
	_ticks(w, _t(3.0))
	assert_bool(w.looking_up()).is_false()
	assert_float(w.time_left()).is_equal_approx(2.5, 0.001)
	_ticks(w, _t(2.5))
	assert_bool(w.looking_up()).is_true()


func test_the_gag_while_she_looks_up_ends_that_look_up() -> void:
	var w := _watch()
	_ticks(w, _t(3.0) + 10)
	assert_bool(w.looking_up()).is_true()
	assert_bool(w.use_gag()).is_true()
	assert_bool(w.looking_up()).is_false()
	assert_float(w.time_left()).is_equal_approx(2.5, 0.001)
	assert_int(w.act(ClipboardWatch.TRAPDOOR)).is_equal(R.DONE)
	# Her next look-up is not skipped.
	_ticks(w, _t(2.5))
	assert_bool(w.looking_up()).is_true()


func test_a_catch_gives_the_gag_back() -> void:
	var w := _watch()
	assert_bool(w.use_gag()).is_true()
	_ticks(w, _t(3.0 + 2.5))
	assert_bool(w.looking_up()).is_true()
	assert_int(w.act(ClipboardWatch.TRAPDOOR)).is_equal(R.CAUGHT)
	assert_bool(w.gag_used).is_false()
	assert_bool(w.use_gag()).is_true()


func test_no_gag_once_the_show_is_over() -> void:
	var w := _watch(4)
	assert_bool(w.use_gag()).is_false()


func test_the_cycle_keeps_going_round() -> void:
	var w := _watch()
	var lap: float = 3.0 + 2.5 + 3.5 + 2.8 + 4.0 * 1.6
	for i: int in 5:
		_ticks(w, _t(lap))
		assert_bool(w.looking_up()).is_false()
		assert_float(w.time_left()).is_equal_approx(3.0, 0.001)
	assert_int(w.period).is_less(8)


func test_a_watch_at_saved_progress_carries_on_from_there() -> void:
	var w := _watch(3)
	assert_str(String(w.next_action())).is_equal("jam")
	assert_int(w.act(ClipboardWatch.JAM)).is_equal(R.DONE)
	assert_bool(w.is_finished()).is_true()
	assert_int(_watch(9).done).is_equal(4)
	assert_int(_watch(-2).done).is_equal(0)


func test_zero_periods_from_the_panel_do_not_spin() -> void:
	var w := ClipboardWatch.new(PackedFloat32Array([0.0]), 0.0)
	w.tick(1.0)
	assert_float(w.period_length()).is_greater_equal(ClipboardWatch.MIN_PERIOD)
	var empty := ClipboardWatch.new(PackedFloat32Array(), 1.0)
	empty.tick(0.5)
	assert_float(empty.period_length()).is_greater(0.0)
