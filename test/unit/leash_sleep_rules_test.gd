extends GdUnitTestSuite
## Slice 3 chunk 6 (plan sections 2 and 4.6): LeashRule, SimRadius, a
## cluster going dormant again (ClusterState.go_dormant) and a running
## challenge failing on it (ChallengeRules.on_cluster_slept).


# --- LeashRule ---

func test_leash_only_past_the_radius() -> void:
	assert_bool(LeashRule.is_beyond(Vector2(900, 0), Vector2.ZERO, 900.0)).is_false()
	assert_bool(LeashRule.is_beyond(Vector2(900.5, 0), Vector2.ZERO, 900.0)).is_true()
	assert_bool(LeashRule.is_beyond(Vector2(0, -1000), Vector2.ZERO, 900.0)).is_true()


func test_walk_home_goes_straight_and_stops_at_home() -> void:
	var rule := LeashRule.new()
	rule.start(Vector2(100, 0))
	assert_bool(rule.returning).is_true()
	var m: Vector2 = rule.step(Vector2.ZERO, 60.0, 0.5)
	assert_vector(m).is_equal_approx(Vector2(30, 0), Vector2(0.001, 0.001))
	m = rule.step(Vector2(90, 0), 60.0, 0.5)  # 30 px of reach, 10 left
	assert_vector(m).is_equal_approx(Vector2(10, 0), Vector2(0.001, 0.001))
	assert_bool(rule.returning).is_false()
	assert_vector(rule.step(Vector2(100, 0), 60.0, 0.5)).is_equal(Vector2.ZERO)


func test_cancel_stops_the_walk() -> void:
	var rule := LeashRule.new()
	rule.start(Vector2(100, 0))
	rule.cancel()
	assert_bool(rule.returning).is_false()
	assert_vector(rule.step(Vector2.ZERO, 60.0, 1.0)).is_equal(Vector2.ZERO)


func test_a_walk_blocked_for_a_second_ends_at_home() -> void:
	var rule := LeashRule.new()
	rule.start(Vector2(500, 0))
	assert_bool(rule.report(Vector2.ZERO, 1.0 / 60.0)).is_false()  # first distance
	for i: int in 59:
		assert_bool(rule.report(Vector2(0.1, 0), 1.0 / 60.0)).is_false()
	assert_bool(rule.report(Vector2(0.2, 0), 1.0 / 60.0)).is_true()
	assert_bool(rule.returning).is_false()


func test_going_back_and_forth_counts_as_stuck() -> void:
	var rule := LeashRule.new()
	rule.start(Vector2(500, 0))
	rule.report(Vector2(100, 0), 1.0 / 60.0)
	var stuck: bool = false
	for i: int in 66:  # one new closest at 104, then over a second without one
		if rule.report(Vector2(98, 0) if i % 2 == 0 else Vector2(104, 0), 1.0 / 60.0):
			stuck = true
	assert_bool(stuck).is_true()
	assert_bool(rule.returning).is_false()


func test_progress_resets_the_stuck_clock() -> void:
	var rule := LeashRule.new()
	rule.start(Vector2(500, 0))
	for i: int in 50:
		rule.report(Vector2.ZERO, 1.0 / 60.0)
	rule.report(Vector2(2, 0), 1.0 / 60.0)
	assert_float(rule.stuck_time).is_equal(0.0)
	for i: int in 50:
		assert_bool(rule.report(Vector2(2, 0), 1.0 / 60.0)).is_false()
	assert_bool(rule.returning).is_true()


# --- SimRadius ---

func test_awake_within_the_radius_of_any_player() -> void:
	var players: Array[Vector2] = [Vector2(5000, 0), Vector2(0, 1600)]
	assert_bool(SimRadius.awake(Vector2.ZERO, players, 1600.0)).is_true()
	players = [Vector2(5000, 0), Vector2(0, 1601)]
	assert_bool(SimRadius.awake(Vector2.ZERO, players, 1600.0)).is_false()


func test_nothing_sleeps_without_players() -> void:
	var none: Array[Vector2] = []
	assert_bool(SimRadius.awake(Vector2(99999, 0), none, 1600.0)).is_true()


# --- ClusterState.go_dormant ---

func test_an_awake_cluster_goes_dormant_once_and_can_wake_again() -> void:
	var state := ClusterState.new(2)
	var slept: Array = [0]
	state.slept.connect(func() -> void: slept[0] += 1)
	state.aggro()
	state.go_dormant()
	state.go_dormant()
	assert_int(slept[0]).is_equal(1)
	assert_bool(state.is_aggroed).is_false()
	var members: Array[Vector2] = [Vector2.ZERO]
	var players: Array[Vector2] = [Vector2(150, 0)]
	assert_bool(state.notice(members, players, 200.0)).is_true()


func test_a_dormant_or_cleared_cluster_does_not_go_dormant() -> void:
	var state := ClusterState.new(1)
	var slept: Array = [0]
	state.slept.connect(func() -> void: slept[0] += 1)
	state.go_dormant()
	state.aggro()
	state.on_member_died()
	state.go_dormant()
	assert_int(slept[0]).is_equal(0)
	assert_bool(state.is_cleared).is_true()


# --- ChallengeRules.on_cluster_slept ---

func test_a_running_challenge_fails_when_its_cluster_sleeps() -> void:
	var rules: ChallengeRules = ChallengeRules.time_limit(25.0)
	var failed: Array = [0]
	rules.failed.connect(func() -> void: failed[0] += 1)
	rules.start()
	rules.on_cluster_slept()
	assert_int(rules.state).is_equal(ChallengeRules.State.FAILED)
	assert_int(failed[0]).is_equal(1)


func test_an_idle_or_won_challenge_ignores_a_sleeping_cluster() -> void:
	var rules: ChallengeRules = ChallengeRules.no_damage()
	rules.on_cluster_slept()
	assert_int(rules.state).is_equal(ChallengeRules.State.IDLE)
	rules.mark_completed()
	rules.on_cluster_slept()
	assert_int(rules.state).is_equal(ChallengeRules.State.SUCCEEDED)
