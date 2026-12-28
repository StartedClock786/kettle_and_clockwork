extends GdUnitTestSuite
## Slice 3 chunk 13: BossPhases (plan section 4.11), the Tax Collector's
## phases, rounds and timers, pure (Tax Collector Rework Plan, chunk 0).

const DT: float = 1.0 / 60.0
const A := BossPhases.Action
const S := BossPhases.State

var _p: BossPhases
var _events: Array[String] = []


func before_test() -> void:
	_p = BossPhases.new()
	_p.configure(TaxCollectorStats.new())
	_p.reset()
	_events = []
	_p.action_started.connect(func(a: BossPhases.Action) -> void: _events.append(A.keys()[a]))
	_p.slammed.connect(func() -> void: _events.append("slammed"))
	_p.opening_started.connect(func(o: BossPhases.Opening) -> void: _events.append(BossPhases.Opening.keys()[o]))
	_p.opening_ended.connect(func() -> void: _events.append("closed"))
	_p.fan_fired.connect(func() -> void: _events.append("coins"))
	_p.suction_started.connect(func() -> void: _events.append("pull"))
	_p.suction_ended.connect(func() -> void: _events.append("pulled"))


## Ticks [param seconds] in 1/60 s steps.
func _run(seconds: float) -> void:
	for i: int in roundi(seconds / DT):
		_p.tick(DT)


## The actions started, in order (other events left out).
func _actions() -> Array[String]:
	var out: Array[String] = []
	for e: String in _events:
		if e in ["SLAM", "FAN", "SUCTION", "TRIPLICATE"]:
			out.append(e)
	return out


## Ticks until the state changes; returns the seconds it took.
func _until_state_changes() -> float:
	var from: S = _p.state
	var t: float = 0.0
	while _p.state == from and t < 60.0:
		_p.tick(DT)
		t += DT
	return t


func test_phase_thresholds_are_66_and_33_percent() -> void:
	assert_int(BossPhases.phase_for(1.0, 0.66, 0.33)).is_equal(1)
	assert_int(BossPhases.phase_for(595.0 / 900.0, 0.66, 0.33)).is_equal(1)
	assert_int(BossPhases.phase_for(594.0 / 900.0, 0.66, 0.33)).is_equal(2)
	assert_int(BossPhases.phase_for(298.0 / 900.0, 0.66, 0.33)).is_equal(2)
	assert_int(BossPhases.phase_for(297.0 / 900.0, 0.66, 0.33)).is_equal(3)
	assert_int(BossPhases.phase_for(0.0, 0.66, 0.33)).is_equal(3)


func test_the_phase_only_goes_up_and_reports_each_step() -> void:
	var seen: Array[int] = []
	_p.phase_changed.connect(func(ph: int) -> void: seen.append(ph))
	assert_int(_p.update_phase(0.1)).is_equal(3)
	assert_array(seen).is_equal([2, 3])
	assert_int(_p.update_phase(1.0)).is_equal(3)
	assert_array(seen).is_equal([2, 3])


func test_each_phase_repeats_its_round_in_order() -> void:
	var rounds: Dictionary[float, Array] = {
		1.0: ["SLAM", "FAN"],
		0.5: ["TRIPLICATE", "FAN", "SUCTION"],
		0.2: ["TRIPLICATE", "FAN", "SUCTION"],
	}
	for hp: float in rounds:
		_p.reset()
		_p.update_phase(hp)
		_events.clear()
		_run(40.0)
		var want: Array = rounds[hp]
		var acts: Array[String] = _actions()
		assert_int(acts.size()).is_greater_equal(want.size() * 2)
		for i: int in acts.size():
			assert_str(acts[i]).override_failure_message("HP %.1f, action %d" % [hp, i]) \
				.is_equal(want[i % want.size()])


func test_a_new_phase_starts_its_round_from_the_first_action() -> void:
	_run(1.0 + DT)  # phase 1's slam starts: its coin fan would be next
	assert_int(_p.next_action()).is_equal(A.FAN)
	_p.update_phase(0.5)
	assert_int(_p.next_action()).is_equal(A.TRIPLICATE)
	_events.clear()
	while _actions().size() < 2:
		_p.tick(DT)
	assert_int(_p.next_action()).is_equal(A.SUCTION)
	_p.update_phase(0.2)
	assert_int(_p.next_action()).is_equal(A.TRIPLICATE)
	_events.clear()
	_run(30.0)
	assert_array(_actions().slice(0, 3)).is_equal(["TRIPLICATE", "FAN", "SUCTION"])


func test_a_new_phase_lets_the_running_action_finish() -> void:
	_run(1.0 + DT)
	assert_int(_p.state).is_equal(S.SLAM_TELEGRAPH)
	_p.update_phase(0.5)
	assert_int(_p.state).is_equal(S.SLAM_TELEGRAPH)
	_run(1.0)
	assert_array(_events).is_equal(["SLAM", "slammed", "FILING"])


func test_slam_telegraph_is_0_8_s_then_a_short_hit_then_2_s_of_filing() -> void:
	assert_float(_until_state_changes()).is_equal_approx(1.0, DT)  # the gap
	assert_int(_p.state).is_equal(S.SLAM_TELEGRAPH)
	assert_float(_until_state_changes()).is_equal_approx(0.8, DT)
	assert_int(_p.state).is_equal(S.SLAM)
	assert_bool(_p.is_slam_live()).is_true()
	assert_float(_until_state_changes()).is_equal_approx(BossPhases.SLAM_ACTIVE, DT)
	assert_int(_p.state).is_equal(S.OPENING)
	assert_int(_p.opening).is_equal(BossPhases.Opening.FILING)
	assert_bool(_p.is_open()).is_true()
	assert_float(_until_state_changes()).is_equal_approx(2.0, DT)
	assert_bool(_p.is_open()).is_false()
	assert_int(_p.opening).is_equal(BossPhases.Opening.NONE)
	assert_array(_events).is_equal(["SLAM", "slammed", "FILING", "closed"])


func test_in_triplicate_is_three_telegraphed_stamps_then_3_s_of_filing() -> void:
	_p.slam_telegraphed.connect(func() -> void: _events.append("circle"))
	_p.update_phase(0.5)
	_until_state_changes()  # the gap
	for stamp: int in 3:
		assert_int(_p.state).is_equal(S.SLAM_TELEGRAPH)
		assert_float(_until_state_changes()).is_equal_approx(0.6, DT)
		assert_bool(_p.is_slam_live()).is_true()
		assert_bool(_p.is_open()).is_false()
		assert_float(_until_state_changes()).is_equal_approx(BossPhases.SLAM_ACTIVE, DT)
	assert_int(_p.opening).is_equal(BossPhases.Opening.FILING)
	assert_float(_until_state_changes()).is_equal_approx(3.0, DT)
	_events.erase("TRIPLICATE")
	assert_array(_events).is_equal(["circle", "slammed", "circle", "slammed", "circle",
		"slammed", "FILING", "closed"])


func test_a_reset_during_in_triplicate_leaves_no_stamps_for_the_next_slam() -> void:
	_p.update_phase(0.5)
	_run(1.2)
	assert_int(_p.stamps_left).is_equal(2)
	_p.reset()
	_events.clear()
	_run(2.0)
	assert_array(_events).is_equal(["SLAM", "slammed", "FILING"])


func test_he_is_open_only_in_the_opening_and_planted_during_every_action() -> void:
	assert_bool(_p.is_planted()).is_false()
	for i: int in 900:
		_p.tick(DT)
		assert_bool(_p.is_open()).is_equal(_p.state == S.OPENING)
		assert_bool(_p.is_planted()).is_equal(_p.state != S.GAP)


func test_coin_fan_fires_after_its_flourish() -> void:
	_p.reset()
	_p._round_index = 1
	assert_float(_until_state_changes()).is_equal_approx(1.0, DT)
	assert_int(_p.state).is_equal(S.FAN_TELEGRAPH)
	assert_float(_until_state_changes()).is_equal_approx(0.4, DT)
	assert_array(_events).is_equal(["FAN", "coins"])
	assert_int(_p.state).is_equal(S.GAP)


func test_suction_telegraphs_0_6_s_and_pulls_for_2_5_s() -> void:
	_p.update_phase(0.5)
	_p._round_index = 2
	_until_state_changes()
	assert_int(_p.state).is_equal(S.SUCTION_TELEGRAPH)
	assert_float(_until_state_changes()).is_equal_approx(0.6, DT)
	assert_bool(_p.is_pulling()).is_true()
	assert_float(_until_state_changes()).is_equal_approx(2.5, DT)
	assert_bool(_p.is_pulling()).is_false()


func test_phase_3_runs_telegraphs_and_gaps_20_percent_faster_but_not_filing() -> void:
	_p.update_phase(0.2)
	_p._timer = _p.action_gap / 1.2
	assert_float(_until_state_changes()).is_equal_approx(1.0 / 1.2, DT)
	for stamp: int in 3:
		assert_float(_until_state_changes()).is_equal_approx(0.6 / 1.2, DT)
		_until_state_changes()  # the hit window
	assert_float(_until_state_changes()).is_equal_approx(3.0, DT)
	assert_float(_until_state_changes()).is_equal_approx(1.0 / 1.2, DT)


func test_reset_goes_back_to_phase_1_and_the_start_of_its_round() -> void:
	_p.update_phase(0.1)
	_run(5.0)
	_p.reset()
	assert_int(_p.phase).is_equal(1)
	assert_int(_p.state).is_equal(S.GAP)
	assert_int(_p.opening).is_equal(BossPhases.Opening.NONE)
	assert_int(_p.next_action()).is_equal(A.SLAM)


func test_configure_reads_live_values() -> void:
	var stats := TaxCollectorStats.new()
	stats.slam_telegraph = 0.5
	stats.weak_time = 3.0
	_p.configure(stats)
	_until_state_changes()
	assert_float(_until_state_changes()).is_equal_approx(0.5, DT)
	_until_state_changes()
	assert_float(_until_state_changes()).is_equal_approx(3.0, DT)
