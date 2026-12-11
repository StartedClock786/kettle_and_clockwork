extends GdUnitTestSuite
## Slice 3 chunk 13: BossPhases (plan section 4.11), the Tax Collector's
## phases, rhythm, timers and adds, pure.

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
	_p.filing_started.connect(func() -> void: _events.append("filing"))
	_p.filing_ended.connect(func() -> void: _events.append("filed"))
	_p.fan_fired.connect(func() -> void: _events.append("coins"))
	_p.suction_started.connect(func() -> void: _events.append("pull"))
	_p.suction_ended.connect(func() -> void: _events.append("pulled"))
	_p.adds_due.connect(func() -> void: _events.append("adds"))


## Ticks [param seconds] in 1/60 s steps.
func _run(seconds: float) -> void:
	for i: int in roundi(seconds / DT):
		_p.tick(DT)


## The actions started, in order (other events left out).
func _actions() -> Array[String]:
	var out: Array[String] = []
	for e: String in _events:
		if e in ["SLAM", "FAN", "SUCTION"]:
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


func test_phase_1_alternates_slam_and_coin_fan_slam_first() -> void:
	_run(20.0)
	var acts: Array[String] = _actions()
	assert_int(acts.size()).is_greater_equal(4)
	for i: int in acts.size():
		assert_str(acts[i]).is_equal("SLAM" if i % 2 == 0 else "FAN")


func test_phase_2_makes_every_third_action_a_suction() -> void:
	_p.update_phase(0.5)
	_run(40.0)
	var acts: Array[String] = _actions()
	assert_array(acts.slice(0, 6)).is_equal(["SLAM", "FAN", "SUCTION", "SLAM", "FAN", "SUCTION"])


func test_the_suction_count_restarts_with_each_phase() -> void:
	_p.update_phase(0.5)
	_run(1.0 + DT)  # the first action of phase 2 starts
	assert_str(_actions()[0]).is_equal("SLAM")
	_p.update_phase(0.2)
	assert_int(_p.next_action()).is_equal(A.FAN)
	_events.clear()
	_run(30.0)
	assert_array(_actions().slice(0, 3)).is_equal(["FAN", "SLAM", "SUCTION"])


func test_slam_telegraph_is_0_8_s_then_a_short_hit_then_2_s_of_filing() -> void:
	assert_float(_until_state_changes()).is_equal_approx(1.0, DT)  # the gap
	assert_int(_p.state).is_equal(S.SLAM_TELEGRAPH)
	assert_float(_until_state_changes()).is_equal_approx(0.8, DT)
	assert_int(_p.state).is_equal(S.SLAM)
	assert_bool(_p.is_slam_live()).is_true()
	assert_float(_until_state_changes()).is_equal_approx(BossPhases.SLAM_ACTIVE, DT)
	assert_int(_p.state).is_equal(S.FILING)
	assert_bool(_p.is_weak()).is_true()
	assert_float(_until_state_changes()).is_equal_approx(2.0, DT)
	assert_bool(_p.is_weak()).is_false()
	assert_array(_events).is_equal(["SLAM", "slammed", "filing", "filed"])


func test_he_is_weak_only_while_filing_and_planted_during_every_action() -> void:
	assert_bool(_p.is_planted()).is_false()
	for i: int in 900:
		_p.tick(DT)
		assert_bool(_p.is_weak()).is_equal(_p.state == S.FILING)
		assert_bool(_p.is_planted()).is_equal(_p.state != S.GAP)


func test_coin_fan_fires_after_its_flourish() -> void:
	_p.reset()
	_p._slam_next = false
	assert_float(_until_state_changes()).is_equal_approx(1.0, DT)
	assert_int(_p.state).is_equal(S.FAN_TELEGRAPH)
	assert_float(_until_state_changes()).is_equal_approx(0.4, DT)
	assert_array(_events).is_equal(["FAN", "coins"])
	assert_int(_p.state).is_equal(S.GAP)


func test_suction_telegraphs_0_6_s_and_pulls_for_2_5_s() -> void:
	_p.update_phase(0.5)
	_p._actions_in_phase = 2
	_until_state_changes()
	assert_int(_p.state).is_equal(S.SUCTION_TELEGRAPH)
	assert_float(_until_state_changes()).is_equal_approx(0.6, DT)
	assert_bool(_p.is_pulling()).is_true()
	assert_float(_until_state_changes()).is_equal_approx(2.5, DT)
	assert_bool(_p.is_pulling()).is_false()


func test_phase_3_runs_telegraphs_and_gaps_20_percent_faster_but_not_filing() -> void:
	_p.update_phase(0.2)
	_p._actions_in_phase = 0
	_p._timer = _p.action_gap / 1.2
	assert_float(_until_state_changes()).is_equal_approx(1.0 / 1.2, DT)
	assert_float(_until_state_changes()).is_equal_approx(0.8 / 1.2, DT)
	_until_state_changes()  # the hit window
	assert_float(_until_state_changes()).is_equal_approx(2.0, DT)
	assert_float(_until_state_changes()).is_equal_approx(1.0 / 1.2, DT)


func test_no_adds_in_phase_1() -> void:
	_run(60.0)
	assert_bool(_p.adds_running()).is_false()
	assert_array(_events).not_contains(["adds"])


func test_adds_come_when_phase_2_starts_and_every_15_s() -> void:
	_run(3.0)
	_events.clear()
	_p.update_phase(0.5)
	_p.tick(DT)
	assert_int(_events.count("adds")).is_equal(1)
	_run(15.0 - 2.0 * DT)
	assert_int(_events.count("adds")).is_equal(1)
	_run(2.0 * DT)
	assert_int(_events.count("adds")).is_equal(2)
	_p.update_phase(0.1)
	_run(15.0)
	assert_int(_events.count("adds")).is_equal(3)


func test_a_wave_is_3_and_never_more_than_4_alive() -> void:
	assert_int(_p.wave_size(0)).is_equal(3)
	assert_int(_p.wave_size(1)).is_equal(3)
	assert_int(_p.wave_size(2)).is_equal(2)
	assert_int(_p.wave_size(3)).is_equal(1)
	assert_int(_p.wave_size(4)).is_equal(0)
	assert_int(_p.wave_size(6)).is_equal(0)


func test_reset_goes_back_to_phase_1_without_adds() -> void:
	_p.update_phase(0.1)
	_run(5.0)
	_p.reset()
	assert_int(_p.phase).is_equal(1)
	assert_int(_p.state).is_equal(S.GAP)
	assert_bool(_p.adds_running()).is_false()
	assert_int(_p.next_action()).is_equal(A.SLAM)


func test_configure_reads_live_values() -> void:
	var stats := TaxCollectorStats.new()
	stats.slam_telegraph = 0.5
	stats.weak_time = 3.0
	stats.max_adds = 6
	_p.configure(stats)
	_until_state_changes()
	assert_float(_until_state_changes()).is_equal_approx(0.5, DT)
	_until_state_changes()
	assert_float(_until_state_changes()).is_equal_approx(3.0, DT)
	assert_int(_p.wave_size(4)).is_equal(2)
