extends GdUnitTestSuite
## Slice 4.5 chunk 6: how each of the three soldiers follows ([ChaseRules]),
## at its exact limits.

const T: String = "res://src/data/quest_minigame_tuning.tres"


func test_each_soldier_follows_at_his_limit_and_gives_up_past_it() -> void:
	var t: QuestMinigameTuning = load(T) as QuestMinigameTuning
	var limits: Array[float] = [420.0, 480.0, 260.0]
	for kind: int in ChaseRules.KIND_COUNT:
		var limit: float = StructurallyUnsound.lose_distance(kind, t)
		assert_float(limit).is_equal(limits[kind])
		assert_bool(ChaseRules.gives_up(limit, limit)).is_false()
		assert_bool(ChaseRules.gives_up(limit + 0.01, limit)).is_true()


func test_the_heavy_gives_up_soonest() -> void:
	var t: QuestMinigameTuning = load(T) as QuestMinigameTuning
	assert_float(t.heavy_lose_distance).is_less(t.digger_lose_distance)
	assert_float(t.heavy_lose_distance).is_less(t.shooter_lose_distance)
	# Every one notices a hero well inside the distance he follows from.
	assert_float(t.crown_wake_radius).is_less(t.heavy_lose_distance)


func test_the_digger_bursts_only_after_the_hero_stood_still_long_enough() -> void:
	var r := ChaseRules.new()
	assert_bool(r.holds_burst(0.35)).is_true()
	r.listen(0.0, 0.34)
	assert_bool(r.holds_burst(0.35)).is_true()
	r.listen(0.0, 0.01)
	assert_bool(r.holds_burst(0.35)).is_false()
	# One step starts it again; exactly the footstep speed is a step.
	r.listen(ChaseRules.FOOTSTEP_SPEED * 0.1, 0.1)
	assert_bool(r.holds_burst(0.35)).is_true()
	r.listen(ChaseRules.FOOTSTEP_SPEED * 0.1 - 0.01, 0.1)
	assert_float(r.still_for).is_equal_approx(0.1, 0.0001)
	r.listen(5.0, 0.0)
	assert_float(r.still_for).is_equal_approx(0.1, 0.0001)


func test_arriving_at_the_exact_radius_and_the_shooter_from_his_distance() -> void:
	assert_bool(ChaseRules.arrives(120.0, 120.0)).is_true()
	assert_bool(ChaseRules.arrives(120.01, 120.0)).is_false()
	assert_bool(ChaseRules.arrives(340.0, 120.0, 240.0)).is_true()
	assert_bool(ChaseRules.arrives(340.01, 120.0, 240.0)).is_false()
