extends GdUnitTestSuite
## Slice 2 plan section 4.2: curve values, expected Shards, luck smoothing,
## material drops and ledger phases.

const SEED: int = 20261206

var _curve: LootCurve


func before_test() -> void:
	_curve = LootCurve.new()


func _rng(seed_value: int = SEED) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


## A generator whose next randf() is [param value]-ish, found by search, so a
## test can pin one roll. Returns a fresh rng positioned at that state.
func _rng_rolling(below: bool, threshold: float) -> RandomNumberGenerator:
	for s: int in range(1, 10000):
		var probe := _rng(s)
		var v: float = probe.randf()
		if (below and v < threshold - 0.01) or (not below and v > threshold + 0.01):
			return _rng(s)
	return null


# --- Curve values -----------------------------------------------------------

func test_defaults_match_plan() -> void:
	assert_float(_curve.shard_chance_early).is_equal(0.70)
	assert_float(_curve.shard_chance_late).is_equal(0.10)
	assert_int(_curve.taper_start).is_equal(50)
	assert_int(_curve.cap).is_equal(100)
	assert_float(_curve.poop_chance_capped).is_equal(0.30)
	assert_float(_curve.material_chance).is_equal(0.05)
	assert_float(_curve.luck_band).is_equal(3.0)


func test_shard_chance_at_boundaries() -> void:
	assert_float(_curve.shard_chance(1)).is_equal_approx(0.70, 1e-9)
	assert_float(_curve.shard_chance(50)).is_equal_approx(0.70, 1e-9)
	assert_float(_curve.shard_chance(51)).is_equal_approx(0.688, 1e-9)
	assert_float(_curve.shard_chance(75)).is_equal_approx(0.40, 1e-9)
	assert_float(_curve.shard_chance(100)).is_equal_approx(0.10, 1e-9)
	assert_float(_curve.shard_chance(101)).is_equal(0.0)
	assert_float(_curve.shard_chance(500)).is_equal(0.0)


func test_expected_shards_matches_plan() -> void:
	assert_float(_curve.expected_shards(0)).is_equal(0.0)
	assert_float(_curve.expected_shards(1)).is_equal_approx(0.7, 1e-9)
	assert_float(_curve.expected_shards(42)).is_equal_approx(29.4, 1e-9)
	assert_float(_curve.expected_shards(50)).is_equal_approx(35.0, 1e-9)
	assert_float(_curve.expected_shards(100)).is_equal_approx(54.7, 1e-9)
	# Nothing more is expected after the cap.
	assert_float(_curve.expected_shards(101)).is_equal_approx(54.7, 1e-9)
	assert_float(_curve.expected_shards(300)).is_equal_approx(54.7, 1e-9)


func test_expected_shards_equals_sum_of_chances() -> void:
	var sum: float = 0.0
	for k: int in range(1, 121):
		sum += _curve.shard_chance(k)
		assert_float(_curve.expected_shards(k)).override_failure_message(
				"k = %d" % k).is_equal_approx(sum, 1e-9)


func test_expected_shards_follows_tuning() -> void:
	_curve.shard_chance_early = 0.5
	assert_float(_curve.expected_shards(10)).is_equal_approx(5.0, 1e-9)


# --- Unsmoothed rates (luck_band = 0) ------------------------------------------

func _shard_rate(k_from: int, k_to: int, rolls: int) -> Array[float]:
	## Returns [observed Shard share, expected Shard share] over random k in
	## the band, with smoothing off.
	_curve.luck_band = 0.0
	var rng := _rng()
	var pick := _rng(SEED + 1)
	var shards: int = 0
	var expected: float = 0.0
	for i: int in rolls:
		var k: int = pick.randi_range(k_from, k_to)
		expected += _curve.shard_chance(k)
		# A wildly "lucky" tally must not matter with smoothing off.
		if _curve.decide(k, 1000, rng) == LootCurve.Drop.SHARD:
			shards += 1
	return [float(shards) / rolls, expected / rolls]


func test_unsmoothed_rate_kills_1_to_50() -> void:
	var r: Array[float] = _shard_rate(1, 50, 10000)
	assert_float(r[0]).is_equal_approx(0.70, 0.02)


func test_unsmoothed_rate_kills_51_to_100() -> void:
	var r: Array[float] = _shard_rate(51, 100, 10000)
	assert_float(r[1]).is_equal_approx(0.394, 0.01)
	assert_float(r[0]).is_equal_approx(r[1], 0.02)


func test_unsmoothed_rate_after_cap_is_poop_or_health() -> void:
	_curve.luck_band = 0.0
	var rng := _rng()
	var poops: int = 0
	for i: int in 10000:
		var drop: LootCurve.Drop = _curve.decide(101 + i % 400, 0, rng)
		assert_int(drop).is_not_equal(LootCurve.Drop.SHARD)
		if drop == LootCurve.Drop.POOP:
			poops += 1
	assert_float(poops / 10000.0).is_equal_approx(0.30, 0.02)


func test_no_poop_before_cap() -> void:
	var rng := _rng()
	for k: int in range(1, 101):
		for i: int in 20:
			assert_int(_curve.decide(k, 0, rng)).is_not_equal(LootCurve.Drop.POOP)


# --- Luck smoothing -----------------------------------------------------------

func test_ahead_just_above_band_forces_health_without_a_roll() -> void:
	# Before kill 11, E(10) = 7.0. S = 11 is 4 ahead.
	var rng := _rng_rolling(true, 0.70)  # an unforced roll would be a Shard
	var state_before: int = rng.state
	assert_int(_curve.decide(11, 11, rng)).is_equal(LootCurve.Drop.HEALTH)
	assert_int(rng.state).is_equal(state_before)


func test_ahead_by_a_fraction_above_band_forces_health() -> void:
	# Before kill 2, E(1) = 0.7. S = 4 is 3.3 ahead.
	var rng := _rng_rolling(true, 0.70)
	assert_int(_curve.decide(2, 4, rng)).is_equal(LootCurve.Drop.HEALTH)


func test_behind_just_below_band_forces_shard_without_a_roll() -> void:
	# E(10) = 7.0. S = 3 is 4 behind.
	var rng := _rng_rolling(false, 0.70)  # an unforced roll would be Health
	var state_before: int = rng.state
	assert_int(_curve.decide(11, 3, rng)).is_equal(LootCurve.Drop.SHARD)
	assert_int(rng.state).is_equal(state_before)


func test_exactly_at_plus_band_rolls_normally() -> void:
	# E(10) = 7.0, S = 10: exactly 3 ahead, so the roll decides.
	var shard_rng := _rng_rolling(true, 0.70)
	assert_int(_curve.decide(11, 10, shard_rng)).is_equal(LootCurve.Drop.SHARD)
	var health_rng := _rng_rolling(false, 0.70)
	assert_int(_curve.decide(11, 10, health_rng)).is_equal(LootCurve.Drop.HEALTH)


func test_exactly_at_minus_band_rolls_normally() -> void:
	# E(10) = 7.0, S = 4: exactly 3 behind.
	var shard_rng := _rng_rolling(true, 0.70)
	assert_int(_curve.decide(11, 4, shard_rng)).is_equal(LootCurve.Drop.SHARD)
	var health_rng := _rng_rolling(false, 0.70)
	assert_int(_curve.decide(11, 4, health_rng)).is_equal(LootCurve.Drop.HEALTH)


func test_never_a_forced_shard_after_cap() -> void:
	_curve.poop_chance_capped = 0.0
	var rng := _rng()
	# Far behind the expected 54.7, but the cap is over.
	for k: int in range(101, 301):
		assert_int(_curve.decide(k, 0, rng)).is_equal(LootCurve.Drop.HEALTH)


func test_never_a_forced_shard_when_the_chance_is_zero() -> void:
	# Tuned so kill 100 has a 0 Shard chance: far behind must still not force one.
	_curve.shard_chance_late = 0.0
	assert_float(_curve.shard_chance(100)).is_equal(0.0)
	var rng := _rng()
	for i: int in 50:
		assert_int(_curve.decide(100, 0, rng)).is_equal(LootCurve.Drop.HEALTH)


func test_poop_roll_untouched_by_smoothing_after_cap() -> void:
	# Far ahead must not force Health after the cap: the poop roll still runs.
	var rng := _rng_rolling(true, 0.30)
	assert_int(_curve.decide(101, 1000, rng)).is_equal(LootCurve.Drop.POOP)


func test_luck_band_zero_turns_smoothing_off() -> void:
	_curve.luck_band = 0.0
	var rng := _rng_rolling(true, 0.70)
	# 4 ahead would force Health with smoothing on; off, the roll gives a Shard.
	assert_int(_curve.decide(11, 11, rng)).is_equal(LootCurve.Drop.SHARD)


## Plays kills 1..[param last_kill] of one region and returns its Shard total.
func _region_total(rng: RandomNumberGenerator, last_kill: int) -> int:
	var dropped: int = 0
	for k: int in range(1, last_kill + 1):
		if _curve.decide(k, dropped, rng) == LootCurve.Drop.SHARD:
			dropped += 1
	return dropped


func test_smoothed_regions_pay_52_to_58_over_kills_1_to_100() -> void:
	var rng := _rng()
	var lo: int = 1000
	var hi: int = -1
	for region: int in 10000:
		var total: int = _region_total(rng, 100)
		lo = mini(lo, total)
		hi = maxi(hi, total)
	assert_int(lo).is_greater_equal(52)
	assert_int(hi).is_less_equal(58)


func test_smoothed_regions_pay_26_to_32_over_kills_1_to_42() -> void:
	var rng := _rng(SEED + 7)
	var lo: int = 1000
	var hi: int = -1
	for region: int in 10000:
		var total: int = _region_total(rng, 42)
		lo = mini(lo, total)
		hi = maxi(hi, total)
	assert_int(lo).is_greater_equal(26)
	assert_int(hi).is_less_equal(32)


func test_smoothing_bounds_hold_for_every_roll_sequence() -> void:
	# Exhaustive: every reachable tally after each kill, whatever the rolls.
	var reachable: Dictionary = {0: true}
	for k: int in range(1, 101):
		var next: Dictionary = {}
		var chance: float = _curve.shard_chance(k)
		for s: int in reachable:
			var ahead: float = s - _curve.expected_shards(k - 1)
			if ahead > _curve.luck_band:
				next[s] = true
			elif ahead < -_curve.luck_band and chance > 0.0:
				next[s + 1] = true
			else:
				next[s] = true
				next[s + 1] = true
		reachable = next
		if k == 42:
			assert_int(reachable.keys().min()).is_equal(26)
			assert_int(reachable.keys().max()).is_equal(32)
	assert_int(reachable.keys().min()).is_equal(52)
	assert_int(reachable.keys().max()).is_equal(58)


func test_unsmoothed_regions_swing_wider() -> void:
	# Guard: the bounds above come from smoothing, not from the sample.
	_curve.luck_band = 0.0
	var rng := _rng()
	var lo: int = 1000
	var hi: int = -1
	for region: int in 2000:
		var total: int = _region_total(rng, 100)
		lo = mini(lo, total)
		hi = maxi(hi, total)
	assert_bool(lo < 52 or hi > 58).is_true()


# --- Materials ----------------------------------------------------------------

func test_material_rate_up_to_cap() -> void:
	var rng := _rng()
	var hits: int = 0
	for i: int in 10000:
		if _curve.material_roll(1 + i % 100, rng):
			hits += 1
	assert_float(hits / 10000.0).is_equal_approx(0.05, 0.02)


func test_material_chance_zero_from_kill_101() -> void:
	_curve.material_chance = 1.0
	var rng := _rng()
	assert_bool(_curve.material_roll(100, rng)).is_true()
	for k: int in range(101, 301):
		assert_bool(_curve.material_roll(k, rng)).is_false()


# --- Phases ---------------------------------------------------------------------

func test_phase_at_each_boundary() -> void:
	assert_int(_curve.phase(0)).is_equal(LootCurve.Phase.PLENTIFUL)
	assert_int(_curve.phase(1)).is_equal(LootCurve.Phase.PLENTIFUL)
	assert_int(_curve.phase(50)).is_equal(LootCurve.Phase.PLENTIFUL)
	assert_int(_curve.phase(51)).is_equal(LootCurve.Phase.THINNING)
	assert_int(_curve.phase(100)).is_equal(LootCurve.Phase.THINNING)
	assert_int(_curve.phase(101)).is_equal(LootCurve.Phase.PICKED_CLEAN)


func test_phase_names() -> void:
	assert_str(LootCurve.phase_name(LootCurve.Phase.PLENTIFUL)).is_equal("Plentiful")
	assert_str(LootCurve.phase_name(LootCurve.Phase.THINNING)).is_equal("Thinning")
	assert_str(LootCurve.phase_name(LootCurve.Phase.PICKED_CLEAN)).is_equal("Picked Clean")
