extends GdUnitTestSuite
## Slice 2 chunk 5 (plan section 4.4): when the bark, the OVER QUOTA stamp
## and the poop quips fire.


func test_bark_fires_exactly_on_the_bark_kill() -> void:
	assert_bool(CapRules.bark_due(89, 90, false)).is_false()
	assert_bool(CapRules.bark_due(90, 90, false)).is_true()
	assert_bool(CapRules.bark_due(91, 90, false)).is_false()


func test_bark_never_fires_twice() -> void:
	assert_bool(CapRules.bark_due(90, 90, true)).is_false()


func test_bark_follows_a_tuned_bark_kill() -> void:
	assert_bool(CapRules.bark_due(90, 60, false)).is_false()
	assert_bool(CapRules.bark_due(60, 60, false)).is_true()


func test_bark_kill_zero_turns_the_bark_off() -> void:
	assert_bool(CapRules.bark_due(0, 0, false)).is_false()


func test_over_quota_only_before_the_first_poop() -> void:
	assert_bool(CapRules.over_quota_due(false)).is_true()
	assert_bool(CapRules.over_quota_due(true)).is_false()


func test_pick_line_uses_one_random_number_and_stays_in_range() -> void:
	var lines: Array[String] = ["a", "b"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var twin := RandomNumberGenerator.new()
	twin.seed = 7
	for i: int in 50:
		var line: String = CapRules.pick_line(lines, rng)
		assert_str(line).is_equal(lines[twin.randi_range(0, 1)])
	assert_int(rng.state).is_equal(twin.state)


func test_pick_line_picks_both_lines_over_time() -> void:
	var lines: Array[String] = ["a", "b"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var seen: Dictionary = {}
	for i: int in 40:
		seen[CapRules.pick_line(lines, rng)] = true
	assert_array(seen.keys()).contains_exactly_in_any_order(["a", "b"])


func test_pick_line_with_no_lines_is_empty_and_uses_no_random_number() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var before: int = rng.state
	assert_str(CapRules.pick_line([], rng)).is_equal("")
	assert_int(rng.state).is_equal(before)


func test_quips_are_throttled_to_one_every_six_seconds() -> void:
	var r := CapRules.new()
	assert_bool(r.try_quip(1, 0.0)).is_true()
	assert_bool(r.try_quip(1, 3.0)).is_false()
	assert_bool(r.try_quip(1, 5.99)).is_false()
	assert_bool(r.try_quip(1, 6.0)).is_true()
	assert_bool(r.try_quip(1, 11.9)).is_false()
	assert_bool(r.try_quip(1, 12.0)).is_true()


func test_a_throttled_quip_does_not_restart_the_wait() -> void:
	var r := CapRules.new()
	r.try_quip(1, 0.0)
	r.try_quip(1, 5.0)
	assert_bool(r.can_quip(1, 6.0)).is_true()


func test_each_player_has_its_own_throttle() -> void:
	var r := CapRules.new()
	assert_bool(r.try_quip(1, 0.0)).is_true()
	assert_bool(r.try_quip(2, 1.0)).is_true()
	assert_bool(r.try_quip(2, 2.0)).is_false()


func test_quip_interval_is_tunable() -> void:
	var r := CapRules.new()
	r.quip_interval = 2.0
	r.try_quip(1, 0.0)
	assert_bool(r.can_quip(1, 2.0)).is_true()


func test_reset_forgets_every_quip() -> void:
	var r := CapRules.new()
	r.try_quip(1, 0.0)
	r.reset()
	assert_bool(r.can_quip(1, 0.5)).is_true()
