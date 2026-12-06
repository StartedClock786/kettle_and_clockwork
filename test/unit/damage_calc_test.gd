extends GdUnitTestSuite

const MATCHUP_ROWS: Array = [
	# hero, enemy, dealt, taken (plan section 4.5)
	[&"brute", &"walker", 1.00, 0.85],
	[&"brute", &"shielded", 1.00, 1.00],
	[&"brute", &"flyer", 0.80, 1.20],
	[&"brute", &"digger", 1.00, 1.00],
	[&"gunslinger", &"walker", 1.00, 1.20],
	[&"gunslinger", &"shielded", 1.00, 1.00],
	[&"gunslinger", &"flyer", 1.20, 0.90],
	[&"gunslinger", &"digger", 1.15, 1.15],
]

var _tuning: Node


func before_test() -> void:
	_tuning = auto_free(load("res://src/autoload/tuning.gd").new())
	_tuning.load_all()


func test_neutral_hit_is_unchanged() -> void:
	var r: DamageResult = DamageCalc.resolve(20.0)
	assert_float(r.final_damage).is_equal(20.0)
	assert_float(r.absorbed).is_equal(0.0)
	assert_float(r.matchup_mult).is_equal(1.0)
	assert_object(r.tint).is_equal(Color.WHITE)


func test_shield_absorbs_sixty_percent() -> void:
	var r: DamageResult = DamageCalc.resolve(10.0, 1.0, 0.6)
	assert_float(r.final_damage).is_equal_approx(4.0, 0.0001)
	assert_float(r.absorbed).is_equal_approx(6.0, 0.0001)


func test_shield_never_blocks_entirely() -> void:
	var r: DamageResult = DamageCalc.resolve(10.0, 1.0, 0.6)
	assert_float(r.final_damage).is_greater(0.0)


func test_broken_shield_means_zero_absorb() -> void:
	var r: DamageResult = DamageCalc.resolve(10.0, 1.0, 0.0)
	assert_float(r.final_damage).is_equal(10.0)


func test_matchup_and_shield_combine() -> void:
	# 10 * 1.2 = 12, then 60% absorbed -> 4.8 final, 7.2 absorbed.
	var r: DamageResult = DamageCalc.resolve(10.0, 1.2, 0.6)
	assert_float(r.final_damage).is_equal_approx(4.8, 0.0001)
	assert_float(r.absorbed).is_equal_approx(7.2, 0.0001)


func test_absorb_fraction_is_clamped() -> void:
	assert_float(DamageCalc.resolve(10.0, 1.0, 5.0).final_damage).is_equal(0.0)
	assert_float(DamageCalc.resolve(10.0, 1.0, -1.0).final_damage).is_equal(10.0)


func test_negative_base_damage_is_zero() -> void:
	assert_float(DamageCalc.resolve(-5.0).final_damage).is_equal(0.0)


func test_tint_buff_nerf_neutral() -> void:
	assert_object(DamageCalc.resolve(10.0, 1.15).tint).is_equal(DamageCalc.TINT_BUFF)
	assert_object(DamageCalc.resolve(10.0, 0.8).tint).is_equal(DamageCalc.TINT_NERF)
	assert_object(DamageCalc.resolve(10.0, 1.0).tint).is_equal(DamageCalc.TINT_NEUTRAL)


func test_every_matchup_row_dealt() -> void:
	for row: Array in MATCHUP_ROWS:
		var mult: float = _tuning.matchups.get_dealt(row[0], row[1])
		var r: DamageResult = DamageCalc.resolve(10.0, mult)
		assert_float(r.final_damage).override_failure_message(
			"%s dealt to %s" % [row[0], row[1]]).is_equal_approx(10.0 * float(row[2]), 0.0001)
		assert_object(r.tint).is_equal(DamageCalc.tint_for(float(row[2])))


func test_every_matchup_row_taken() -> void:
	for row: Array in MATCHUP_ROWS:
		var mult: float = _tuning.matchups.get_taken(row[0], row[1])
		var r: DamageResult = DamageCalc.resolve(10.0, mult)
		assert_float(r.final_damage).override_failure_message(
			"%s taken from %s" % [row[0], row[1]]).is_equal_approx(10.0 * float(row[3]), 0.0001)


func test_all_matchups_stay_inside_the_design_band() -> void:
	# Plan: roughly 15 to 25 percent either way, never a useless hero.
	for row: Array in MATCHUP_ROWS:
		for idx: int in [2, 3]:
			var m: float = float(row[idx])
			assert_float(m).is_between(0.75, 1.25)
