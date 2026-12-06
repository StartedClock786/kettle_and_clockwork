extends GdUnitTestSuite
## Chunk 5: ChargeState, the Shockwave's tap/hold logic. Threshold 0.8 s.

const DT: float = 1.0 / 60.0
const NONE: ChargeState.Release = ChargeState.Release.NONE
const TAP: ChargeState.Release = ChargeState.Release.TAP
const CHARGED: ChargeState.Release = ChargeState.Release.CHARGED


## Holds for [param ticks] ticks (the press tick included), then lets go.
## Returns what the release produced.
func _hold_then_release(c: ChargeState, ticks: int) -> ChargeState.Release:
	for i: int in ticks:
		assert_int(c.update(true, DT)).is_equal(NONE)
	return c.update(false, DT)


func test_a_single_tick_press_is_a_tap() -> void:
	assert_int(_hold_then_release(ChargeState.new(0.8), 1)).is_equal(TAP)


func test_47_ticks_is_just_short_of_full_and_is_a_tap() -> void:
	assert_int(_hold_then_release(ChargeState.new(0.8), 47)).is_equal(TAP)


func test_48_ticks_is_exactly_0_8_s_and_is_charged() -> void:
	assert_int(_hold_then_release(ChargeState.new(0.8), 48)).is_equal(CHARGED)


func test_holding_past_full_stays_charged_until_release() -> void:
	var c := ChargeState.new(0.8)
	for i: int in 200:
		assert_int(c.update(true, DT)).is_equal(NONE)
	assert_bool(c.is_charging()).is_true()
	assert_bool(c.is_full()).is_true()
	assert_int(c.update(false, DT)).is_equal(CHARGED)


func test_threshold_follows_charge_time() -> void:
	assert_int(_hold_then_release(ChargeState.new(0.5), 29)).is_equal(TAP)
	assert_int(_hold_then_release(ChargeState.new(0.5), 30)).is_equal(CHARGED)


func test_progress_and_full() -> void:
	var c := ChargeState.new(0.8)
	assert_float(c.progress()).is_equal(0.0)
	c.update(true, DT)
	assert_bool(c.is_charging()).is_true()
	assert_float(c.progress()).is_equal_approx(DT / 0.8, 0.0001)
	for i: int in 23:
		c.update(true, DT)
	assert_float(c.progress()).is_equal_approx(0.5, 0.0001)
	assert_bool(c.is_full()).is_false()
	for i: int in 24:
		c.update(true, DT)
	assert_bool(c.is_full()).is_true()
	assert_float(c.progress()).is_equal(1.0)


func test_release_resets_the_state() -> void:
	var c := ChargeState.new(0.8)
	_hold_then_release(c, 10)
	assert_bool(c.is_charging()).is_false()
	assert_float(c.held_time).is_equal(0.0)
	assert_int(c.update(false, DT)).is_equal(NONE)


func test_cannot_start_while_not_allowed() -> void:
	var c := ChargeState.new(0.8)
	assert_int(c.update(true, DT, false)).is_equal(NONE)
	assert_bool(c.is_charging()).is_false()
	assert_int(c.update(false, DT, false)).is_equal(NONE)


func test_a_held_button_does_not_start_a_charge_when_it_becomes_allowed() -> void:
	var c := ChargeState.new(0.8)
	c.update(true, DT, false)  # pressed during cooldown
	c.update(true, DT, true)   # still held when the skill comes ready
	assert_bool(c.is_charging()).is_false()
	c.update(false, DT, true)
	c.update(true, DT, true)   # a fresh press works
	assert_bool(c.is_charging()).is_true()


func test_once_started_the_gate_does_not_matter() -> void:
	var c := ChargeState.new(0.8)
	c.update(true, DT, true)
	for i: int in 60:
		c.update(true, DT, false)
	assert_int(c.update(false, DT, false)).is_equal(CHARGED)


func test_cancel_drops_the_charge_without_a_release() -> void:
	var c := ChargeState.new(0.8)
	for i: int in 60:
		c.update(true, DT)
	c.cancel()
	assert_bool(c.is_charging()).is_false()
	assert_int(c.update(false, DT)).is_equal(NONE)


func test_after_cancel_a_still_held_button_needs_a_fresh_press() -> void:
	var c := ChargeState.new(0.8)
	c.update(true, DT)
	c.cancel()
	c.update(true, DT)
	assert_bool(c.is_charging()).is_false()


func test_manual_release_when_idle_is_none() -> void:
	assert_int(ChargeState.new().release()).is_equal(NONE)
