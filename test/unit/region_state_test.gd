extends GdUnitTestSuite
## Slice 2 plan sections 4.2, 4.5 and 4.8: per-region saved progress.


func test_new_region_is_blank() -> void:
	var r := RegionState.new(&"test_field")
	assert_str(String(r.region_id)).is_equal("test_field")
	assert_int(r.kill_count).is_equal(0)
	assert_int(r.shards_dropped).is_equal(0)
	assert_bool(r.bark_fired).is_false()
	assert_bool(r.runner_caught).is_false()
	assert_array(r.clusters_first_cleared).is_empty()
	assert_array(r.challenges_completed).is_empty()


func test_record_kill_counts_from_one() -> void:
	var r := RegionState.new(&"test_field")
	assert_int(r.record_kill()).is_equal(1)
	assert_int(r.record_kill()).is_equal(2)
	assert_int(r.kill_count).is_equal(2)


func test_record_shard_drop_increments_tally() -> void:
	var r := RegionState.new(&"test_field")
	r.record_shard_drop()
	r.record_shard_drop()
	assert_int(r.shards_dropped).is_equal(2)


func test_cluster_first_clear_is_reported_once() -> void:
	var r := RegionState.new(&"test_field")
	assert_bool(r.mark_cluster_cleared(&"c1")).is_true()
	assert_bool(r.mark_cluster_cleared(&"c1")).is_false()
	assert_bool(r.mark_cluster_cleared(&"c2")).is_true()
	assert_bool(r.is_cluster_first_cleared(&"c1")).is_true()
	assert_bool(r.is_cluster_first_cleared(&"c3")).is_false()


func test_challenge_completion_is_reported_once() -> void:
	var r := RegionState.new(&"test_field")
	assert_bool(r.complete_challenge(&"c4_time")).is_true()
	assert_bool(r.complete_challenge(&"c4_time")).is_false()
	assert_bool(r.is_challenge_completed(&"c4_time")).is_true()
	assert_bool(r.is_challenge_completed(&"c6_hero")).is_false()


func test_kill_loop_with_curve_keeps_tally_in_step() -> void:
	# The way chunk 4's LootDirector will drive it.
	var r := RegionState.new(&"test_field")
	var curve := LootCurve.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var shards: int = 0
	for i: int in 120:
		var k: int = r.record_kill()
		if curve.decide(k, r.shards_dropped, rng) == LootCurve.Drop.SHARD:
			r.record_shard_drop()
			shards += 1
	assert_int(r.kill_count).is_equal(120)
	assert_int(r.shards_dropped).is_equal(shards)
	assert_int(shards).is_between(52, 58)
