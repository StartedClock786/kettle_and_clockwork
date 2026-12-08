extends GdUnitTestSuite
## Slice 3 chunk 2: BleedState, the Vampire's bleed (plan section 4.2): 3/s
## per stack, ticks every 0.5 s, lasts 4 s, at most 3 stacks, a new stack
## refreshes the duration.

const DT: float = 1.0 / 60.0


func _bleed() -> BleedState:
	return BleedState.new(3.0, 4.0, 3, 0.5)


## Ticks [param b] for [param seconds] in 1/60 s steps; returns the damage
## of every tick that landed, in order.
func _run(b: BleedState, seconds: float) -> Array[float]:
	var out: Array[float] = []
	for i: int in roundi(seconds * 60.0):
		var d: float = b.tick(DT)
		if d > 0.0:
			out.append(d)
	return out


func _sum(values: Array[float]) -> float:
	var total: float = 0.0
	for v: float in values:
		total += v
	return total


func test_starts_with_no_bleed() -> void:
	var b := _bleed()
	assert_bool(b.is_active()).is_false()
	assert_float(b.tick(1.0)).is_equal(0.0)


func test_one_stack_ticks_every_half_second_for_1_5() -> void:
	var b := _bleed()
	b.add(1)
	assert_float(b.tick(0.49)).is_equal(0.0)
	assert_float(b.tick(0.01)).is_equal_approx(1.5, 0.0001)
	assert_float(b.tick(0.49)).is_equal(0.0)
	assert_float(b.tick(0.01)).is_equal_approx(1.5, 0.0001)


func test_one_stack_deals_3_per_second_for_4_seconds_then_ends() -> void:
	var b := _bleed()
	b.add(1)
	var ticks: Array[float] = _run(b, 4.0)
	assert_int(ticks.size()).is_equal(8)
	assert_float(_sum(ticks)).is_equal_approx(12.0, 0.0001)
	assert_bool(b.is_active()).is_false()
	assert_array(_run(b, 2.0)).is_empty()


func test_tick_damage_scales_with_stacks() -> void:
	var b := _bleed()
	b.add(2)
	assert_float(b.tick(0.5)).is_equal_approx(3.0, 0.0001)
	b.add(1)
	assert_float(b.tick(0.5)).is_equal_approx(4.5, 0.0001)


func test_at_most_3_stacks() -> void:
	var b := _bleed()
	for i: int in 5:
		b.add(1)
	assert_int(b.stacks).is_equal(3)
	assert_int(b.add(2)).is_equal(3)
	assert_float(b.damage_per_tick()).is_equal_approx(4.5, 0.0001)


func test_a_new_stack_refreshes_the_duration_of_all() -> void:
	var b := _bleed()
	b.add(1)
	_run(b, 3.0)
	b.add(1)
	assert_float(b.remaining).is_equal_approx(4.0, 0.0001)
	# Two stacks for 4 more seconds: 8 ticks of 3.0.
	var ticks: Array[float] = _run(b, 4.0)
	assert_int(ticks.size()).is_equal(8)
	assert_float(_sum(ticks)).is_equal_approx(24.0, 0.0001)
	assert_bool(b.is_active()).is_false()


func test_refresh_keeps_the_tick_rhythm() -> void:
	var b := _bleed()
	b.add(1)
	b.tick(0.3)
	b.add(1)
	# The next tick still comes 0.5 s after the first stack, not after the
	# refresh.
	assert_float(b.time_to_next_tick()).is_equal_approx(0.2, 0.0001)
	assert_float(b.tick(0.2)).is_equal_approx(3.0, 0.0001)


func test_a_big_delta_lands_every_tick_inside_it() -> void:
	var b := _bleed()
	b.add(1)
	assert_float(b.tick(1.6)).is_equal_approx(4.5, 0.0001)
	assert_float(b.tick(10.0)).is_equal_approx(7.5, 0.0001)
	assert_bool(b.is_active()).is_false()


func test_expires_before_a_tick_when_the_duration_is_not_a_multiple() -> void:
	var b := BleedState.new(3.0, 1.2, 3, 0.5)
	b.add(1)
	assert_int(_run(b, 2.0).size()).is_equal(2)
	assert_bool(b.is_active()).is_false()


func test_live_tuning_applies() -> void:
	var b := _bleed()
	b.add(1)
	b.configure(10.0, 4.0, 3, 0.25)
	assert_float(b.tick(0.5)).is_equal_approx(2.5, 0.0001)


func test_lowering_max_stacks_caps_the_stacks() -> void:
	var b := _bleed()
	b.add(3)
	b.configure(3.0, 4.0, 1, 0.5)
	assert_int(b.stacks).is_equal(1)


func test_zero_stacks_or_zero_max_adds_nothing() -> void:
	var b := _bleed()
	assert_int(b.add(0)).is_equal(0)
	var off := BleedState.new(3.0, 4.0, 0, 0.5)
	assert_int(off.add(1)).is_equal(0)
	assert_bool(off.is_active()).is_false()


func test_clear_ends_it() -> void:
	var b := _bleed()
	b.add(2)
	b.clear()
	assert_bool(b.is_active()).is_false()
	assert_float(b.tick(1.0)).is_equal(0.0)
