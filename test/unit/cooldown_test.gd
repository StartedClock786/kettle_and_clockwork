extends GdUnitTestSuite


func test_new_cooldown_is_ready() -> void:
	var cd := Cooldown.new(2.0)
	assert_bool(cd.is_ready()).is_true()
	assert_float(cd.fraction()).is_equal(0.0)


func test_start_makes_it_not_ready() -> void:
	var cd := Cooldown.new(2.0)
	cd.start()
	assert_bool(cd.is_ready()).is_false()
	assert_float(cd.fraction()).is_equal(1.0)


func test_tick_counts_down_to_ready() -> void:
	var cd := Cooldown.new(2.0)
	cd.start()
	cd.tick(1.0)
	assert_bool(cd.is_ready()).is_false()
	assert_float(cd.fraction()).is_equal_approx(0.5, 0.0001)
	cd.tick(1.0)
	assert_bool(cd.is_ready()).is_true()


func test_remaining_never_goes_negative() -> void:
	var cd := Cooldown.new(1.0)
	cd.start()
	cd.tick(5.0)
	assert_float(cd.remaining).is_equal(0.0)
	assert_float(cd.fraction()).is_equal(0.0)


func test_restart_after_ready() -> void:
	var cd := Cooldown.new(1.0)
	cd.start()
	cd.tick(1.0)
	cd.start()
	assert_bool(cd.is_ready()).is_false()


func test_zero_duration_is_always_ready() -> void:
	var cd := Cooldown.new(0.0)
	cd.start()
	assert_bool(cd.is_ready()).is_true()
	assert_float(cd.fraction()).is_equal(0.0)


func test_reset_makes_it_ready() -> void:
	var cd := Cooldown.new(3.0)
	cd.start()
	cd.reset()
	assert_bool(cd.is_ready()).is_true()


func test_float_drift_does_not_delay_ready_by_a_tick() -> void:
	# 360 ticks of 1/60 s are 6.0 s, but naive float subtraction leaves ~1e-14.
	var cd := Cooldown.new(6.0)
	cd.start()
	for i: int in 360:
		cd.tick(1.0 / 60.0)
	assert_bool(cd.is_ready()).is_true()
	assert_float(cd.remaining).is_equal(0.0)


func test_one_tick_short_is_still_not_ready() -> void:
	var cd := Cooldown.new(6.0)
	cd.start()
	for i: int in 359:
		cd.tick(1.0 / 60.0)
	assert_bool(cd.is_ready()).is_false()
