extends GdUnitTestSuite
## Slow half of test/scene/loot_curve_test.gd: tests that took 0.2 s or more each
## in the 16 Dec 2026 timing. tools/test.sh dev leaves this folder out.
##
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
