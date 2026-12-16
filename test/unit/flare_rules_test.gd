extends GdUnitTestSuite
## Slice 4 chunk 5 (plan sections 2 and 4.6): the Flare Round's pure rules.
## The hold-E split before and after it is owned, at the 0.5 s edge in real
## ticks, a cancel mid-hold, and the burst's reach and flee direction.

const DT: float = 1.0 / 60.0
const HOLD: float = 0.5

var _r: FlareRules


func before_test() -> void:
	_r = FlareRules.new()


## Presses, holds [param ticks] ticks of DT after the press tick, releases.
## Returns every non-NONE fire in order.
func _tap(ticks: int, owns: bool = true) -> Array:
	var out: Array = []
	var seq: Array = [true]
	for i: int in ticks:
		seq.append(true)
	seq.append(false)
	for held: bool in seq:
		var f: FlareRules.Fire = _r.update(held, DT, owns, HOLD)
		if f != FlareRules.Fire.NONE:
			out.append(f)
	return out


func test_before_it_is_owned_a_press_fires_the_volley_on_the_press() -> void:
	assert_int(_r.update(true, DT, false, HOLD)).is_equal(FlareRules.Fire.VOLLEY)
	# Holding and releasing fire nothing more.
	for i: int in 60:
		assert_int(_r.update(true, DT, false, HOLD)).is_equal(FlareRules.Fire.NONE)
	assert_int(_r.update(false, DT, false, HOLD)).is_equal(FlareRules.Fire.NONE)
	assert_array(_tap(60, false)).is_equal([FlareRules.Fire.VOLLEY])


func test_owned_nothing_fires_on_the_press_or_while_held() -> void:
	assert_int(_r.update(true, DT, true, HOLD)).is_equal(FlareRules.Fire.NONE)
	for i: int in 120:
		assert_int(_r.update(true, DT, true, HOLD)).is_equal(FlareRules.Fire.NONE)
	assert_bool(_r.holding).is_true()


func test_owned_a_tap_fires_the_volley_on_release() -> void:
	assert_array(_tap(0)).is_equal([FlareRules.Fire.VOLLEY])
	assert_array(_tap(5)).is_equal([FlareRules.Fire.VOLLEY])


func test_owned_the_half_second_edge_in_ticks() -> void:
	# 29 ticks = 0.483 s: Fan Volley; 30 ticks = 0.5 s: the flare.
	assert_array(_tap(29)).is_equal([FlareRules.Fire.VOLLEY])
	assert_array(_tap(30)).is_equal([FlareRules.Fire.FLARE])
	assert_array(_tap(90)).is_equal([FlareRules.Fire.FLARE])


func test_owned_a_0_49_hold_is_the_volley_and_0_5_the_flare() -> void:
	_r.update(true, 0.0, true, HOLD)
	_r.update(true, 0.49, true, HOLD)
	assert_int(_r.update(false, 0.0, true, HOLD)).is_equal(FlareRules.Fire.VOLLEY)
	_r.update(true, 0.0, true, HOLD)
	_r.update(true, 0.5, true, HOLD)
	assert_int(_r.update(false, 0.0, true, HOLD)).is_equal(FlareRules.Fire.FLARE)


func test_release_fire_edges() -> void:
	assert_int(FlareRules.release_fire(0.0, HOLD)).is_equal(FlareRules.Fire.VOLLEY)
	assert_int(FlareRules.release_fire(0.49, HOLD)).is_equal(FlareRules.Fire.VOLLEY)
	assert_int(FlareRules.release_fire(0.4998, HOLD)).is_equal(FlareRules.Fire.VOLLEY)
	assert_int(FlareRules.release_fire(0.49995, HOLD)).is_equal(FlareRules.Fire.FLARE)
	assert_int(FlareRules.release_fire(0.5, HOLD)).is_equal(FlareRules.Fire.FLARE)
	# The tuned hold is read, not a constant.
	assert_int(FlareRules.release_fire(0.45, 0.4)).is_equal(FlareRules.Fire.FLARE)


func test_cancel_mid_hold_fires_nothing_and_a_new_press_starts_afresh() -> void:
	_r.update(true, DT, true, HOLD)
	for i: int in 40:
		_r.update(true, DT, true, HOLD)
	_r.cancel()
	assert_int(_r.update(true, DT, true, HOLD)).is_equal(FlareRules.Fire.NONE)
	assert_int(_r.update(false, DT, true, HOLD)).is_equal(FlareRules.Fire.NONE)
	assert_array(_tap(2)).is_equal([FlareRules.Fire.VOLLEY])


func test_burst_reach_scare_and_flee() -> void:
	assert_bool(FlareRules.in_burst(Vector2.ZERO, Vector2(120, 0), 120.0)).is_true()
	assert_bool(FlareRules.in_burst(Vector2.ZERO, Vector2(120.5, 0), 120.0)).is_false()
	assert_bool(FlareRules.scares(true, false)).is_true()
	assert_bool(FlareRules.scares(true, true)).is_false()
	assert_bool(FlareRules.scares(false, false)).is_false()
	assert_vector(FlareRules.flee_dir(Vector2(10, 10), Vector2(10, 40))).is_equal(Vector2.DOWN)
	assert_vector(FlareRules.flee_dir(Vector2(5, 5), Vector2(5, 5))).is_equal(Vector2.RIGHT)
	assert_vector(FlareRules.range_end(Vector2(1, 1), Vector2(3, 0), 320.0)).is_equal(Vector2(321, 1))
