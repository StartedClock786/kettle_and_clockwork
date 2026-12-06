extends GdUnitTestSuite
## Chunk 5: StrikeCycle, the punch's wind-up and active window.

const DT: float = 1.0 / 60.0


func _recorder(c: StrikeCycle) -> Array:
	var events: Array = []
	c.strike_started.connect(func() -> void: events.append("start"))
	c.strike_ended.connect(func() -> void: events.append("end"))
	return events


func test_starts_idle() -> void:
	var c := StrikeCycle.new(0.1, 0.12)
	assert_bool(c.is_idle()).is_true()


func test_windup_lasts_0_10_s_including_the_start_tick() -> void:
	var c := StrikeCycle.new(0.1, 0.12)
	var events: Array = _recorder(c)
	assert_bool(c.start()).is_true()
	for i: int in 5:
		c.tick(DT)
	assert_int(c.state).is_equal(StrikeCycle.State.WINDUP)
	assert_array(events).is_empty()
	c.tick(DT)  # 6 ticks = 0.10 s
	assert_int(c.state).is_equal(StrikeCycle.State.ACTIVE)
	assert_array(events).is_equal(["start"])


func test_active_window_lasts_0_12_s() -> void:
	var c := StrikeCycle.new(0.1, 0.12)
	var events: Array = _recorder(c)
	c.start()
	for i: int in 6:
		c.tick(DT)
	for i: int in 7:  # 7 ticks = 0.117 s: still active
		c.tick(DT)
	assert_int(c.state).is_equal(StrikeCycle.State.ACTIVE)
	c.tick(DT)  # 8 ticks = 0.133 s: past 0.12 s
	assert_int(c.state).is_equal(StrikeCycle.State.IDLE)
	assert_array(events).is_equal(["start", "end"])


func test_cannot_start_while_busy() -> void:
	var c := StrikeCycle.new(0.1, 0.12)
	c.start()
	assert_bool(c.start()).is_false()
	for i: int in 7:
		c.tick(DT)
	assert_bool(c.start()).is_false()


func test_can_start_again_once_idle() -> void:
	var c := StrikeCycle.new(0.1, 0.12)
	c.start()
	for i: int in 30:
		c.tick(DT)
	assert_bool(c.is_idle()).is_true()
	assert_bool(c.start()).is_true()


func test_ticking_while_idle_does_nothing() -> void:
	var c := StrikeCycle.new(0.1, 0.12)
	var events: Array = _recorder(c)
	for i: int in 30:
		c.tick(DT)
	assert_bool(c.is_idle()).is_true()
	assert_array(events).is_empty()


func test_cancel_during_windup_never_strikes() -> void:
	var c := StrikeCycle.new(0.1, 0.12)
	var events: Array = _recorder(c)
	c.start()
	c.tick(DT)
	c.cancel()
	for i: int in 30:
		c.tick(DT)
	assert_bool(c.is_idle()).is_true()
	assert_array(events).is_empty()


func test_cancel_during_active_ends_the_strike_once() -> void:
	var c := StrikeCycle.new(0.1, 0.12)
	var events: Array = _recorder(c)
	c.start()
	for i: int in 7:
		c.tick(DT)
	c.cancel()
	c.cancel()
	assert_array(events).is_equal(["start", "end"])


func test_zero_windup_strikes_on_the_first_tick() -> void:
	var c := StrikeCycle.new(0.0, 0.12)
	c.start()
	c.tick(DT)
	assert_int(c.state).is_equal(StrikeCycle.State.ACTIVE)
