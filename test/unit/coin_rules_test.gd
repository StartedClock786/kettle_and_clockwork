extends GdUnitTestSuite
## Slice 4.5 chunk 0, plan section 4.1: what a kill pays in Brass Coins.
## Always random, sometimes nothing, never outside the enemy's range.

const S := CoinRules.Size
const ROLLS: int = 20000


func _rng(p_seed: int = 7) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed
	return rng


func test_every_enemy_has_the_plans_size() -> void:
	for id: StringName in [&"walker", &"flyer", &"digger"]:
		assert_int(CoinRules.size_of(id)).override_failure_message(id).is_equal(S.SMALL)
	for id: StringName in [&"shielded", &"shooter"]:
		assert_int(CoinRules.size_of(id)).override_failure_message(id).is_equal(S.MEDIUM)
	assert_int(CoinRules.size_of(&"heavy")).is_equal(S.LARGE)
	assert_int(CoinRules.size_of(&"somebody_new")).is_equal(S.SMALL)


func test_a_garlic_censer_monk_is_medium_though_he_carries_the_walkers_id() -> void:
	var monk: GarlicCenserMonk = auto_free(GarlicCenserMonk.new())
	assert_str(String(monk.enemy_id)).is_equal("walker")
	assert_int(CoinRules.size_of(monk.enemy_id,
		monk.garlic == GarlicRules.Kind.CENSER)).is_equal(S.MEDIUM)
	# A Walker under a garlic ring stays small.
	assert_int(CoinRules.size_of(&"walker", false)).is_equal(S.SMALL)


func test_the_ranges() -> void:
	var r := CoinRules.new()
	assert_that(r.amounts(S.SMALL)).is_equal(Vector2i(4, 7))
	assert_that(r.amounts(S.MEDIUM)).is_equal(Vector2i(5, 10))
	assert_that(r.amounts(S.LARGE)).is_equal(Vector2i(6, 12))


func test_every_amount_in_the_range_comes_up_and_nothing_else() -> void:
	var r := CoinRules.new()
	for size: CoinRules.Size in [S.SMALL, S.MEDIUM, S.LARGE]:
		var rng: RandomNumberGenerator = _rng()
		var seen: Dictionary = {}
		for i: int in ROLLS:
			seen[r.roll(size, rng)] = true
		var want: Array = [0]
		var range_: Vector2i = r.amounts(size)
		want.append_array(range(range_.x, range_.y + 1))
		var got: Array = seen.keys()
		got.sort()
		assert_array(got).is_equal(want)


func test_a_quarter_of_kills_drop_nothing_and_the_average_holds() -> void:
	var r := CoinRules.new()
	for size: CoinRules.Size in [S.SMALL, S.MEDIUM, S.LARGE]:
		var rng: RandomNumberGenerator = _rng(11)
		var none: int = 0
		var total: int = 0
		for i: int in ROLLS:
			var c: int = r.roll(size, rng)
			total += c
			none += 1 if c == 0 else 0
		assert_float(none / float(ROLLS)).is_equal_approx(0.25, 0.015)
		assert_float(total / float(ROLLS)).is_equal_approx(r.average(size), 0.12)


func test_the_averages_of_the_plan() -> void:
	var r := CoinRules.new()
	assert_float(r.average(S.SMALL)).is_equal_approx(4.125, 0.0001)
	assert_float(r.average(S.MEDIUM)).is_equal_approx(5.625, 0.0001)
	assert_float(r.average(S.LARGE)).is_equal_approx(6.75, 0.0001)
	# One Citadel clear (section 4.1): 50 small, 36 medium, 5 large.
	assert_float(50 * r.average(S.SMALL) + 36 * r.average(S.MEDIUM)
		+ 5 * r.average(S.LARGE)).is_equal_approx(442.5, 0.0001)


func test_none_chance_at_its_ends() -> void:
	var r := CoinRules.new()
	r.none_chance = 1.0
	var rng: RandomNumberGenerator = _rng()
	for i: int in 200:
		assert_int(r.roll(S.LARGE, rng)).is_equal(0)
	assert_float(r.average(S.LARGE)).is_equal(0.0)
	r.none_chance = 0.0
	for i: int in 200:
		assert_int(r.roll(S.LARGE, rng)).is_greater_equal(6)


func test_a_range_pulled_inside_out_pays_its_lowest() -> void:
	var r := CoinRules.new()
	r.none_chance = 0.0
	r.small_min = 9
	assert_that(r.amounts(S.SMALL)).is_equal(Vector2i(9, 9))
	assert_int(r.roll(S.SMALL, _rng())).is_equal(9)


func test_the_same_seed_pays_the_same() -> void:
	var r := CoinRules.new()
	var a: RandomNumberGenerator = _rng(3)
	var b: RandomNumberGenerator = _rng(3)
	for i: int in 100:
		assert_int(r.roll(S.MEDIUM, a)).is_equal(r.roll(S.MEDIUM, b))
