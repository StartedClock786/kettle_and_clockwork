extends GdUnitTestSuite
## Slice 4.5 chunk 0: the pure rules of the stall and Campfire levels
## (plan sections 2, 4.2 and 4.4), the tonic belt and the other consumables
## and max HP (section 4.6).

const T := UpgradeSpec.Tier


# --- stall levels ---

func test_each_tier_needs_its_stall_level() -> void:
	assert_int(StallRules.level_for(T.L2)).is_equal(1)
	assert_int(StallRules.level_for(T.L3)).is_equal(2)
	assert_int(StallRules.level_for(T.MASTER)).is_equal(3)
	# level 1, 2, 3 against L2, L3, MASTER.
	var want: Array = [[true, false, false], [true, true, false], [true, true, true]]
	for level: int in [1, 2, 3]:
		for tier: UpgradeSpec.Tier in [T.L2, T.L3, T.MASTER]:
			assert_bool(StallRules.sells(level, tier)).override_failure_message(
				"level %d tier %d" % [level, tier]).is_equal(want[level - 1][tier])


func test_stall_prices_go_up_to_the_last_level() -> void:
	assert_int(StallRules.next_price(1, 40, 60)).is_equal(40)
	assert_int(StallRules.next_price(2, 40, 60)).is_equal(60)
	assert_int(StallRules.next_price(3, 40, 60)).is_equal(0)
	assert_int(StallRules.next_price(0, 40, 60)).is_equal(40)
	assert_int(StallRules.next_price(9, 40, 60)).is_equal(0)


func test_stall_levels_are_clamped() -> void:
	assert_int(StallRules.clamped(-2)).is_equal(1)
	assert_int(StallRules.clamped(2)).is_equal(2)
	assert_int(StallRules.clamped(7)).is_equal(3)


func test_the_implied_level_is_the_lowest_that_sells_everything_owned() -> void:
	var none: Array[UpgradeSpec.Tier] = []
	var basics: Array[UpgradeSpec.Tier] = [T.L2, T.L2]
	var third: Array[UpgradeSpec.Tier] = [T.L3, T.L2]
	var master: Array[UpgradeSpec.Tier] = [T.L2, T.MASTER, T.L3]
	assert_int(StallRules.implied(none)).is_equal(1)
	assert_int(StallRules.implied(basics)).is_equal(1)
	assert_int(StallRules.implied(third)).is_equal(2)
	assert_int(StallRules.implied(master)).is_equal(3)


# --- Campfire levels ---

func test_campfire_prices_and_clamping() -> void:
	assert_int(CampLevels.next_price(1, 40, 80)).is_equal(40)
	assert_int(CampLevels.next_price(2, 40, 80)).is_equal(80)
	assert_int(CampLevels.next_price(3, 40, 80)).is_equal(0)
	assert_int(CampLevels.clamped(0)).is_equal(1)
	assert_int(CampLevels.clamped(4)).is_equal(3)


func test_each_campfire_level_adds_its_perk_and_keeps_the_last() -> void:
	assert_array([1, 2, 3].map(CampLevels.has_embers)).is_equal([false, true, true])
	assert_array([1, 2, 3].map(CampLevels.has_free_tonic)).is_equal([false, false, true])


func test_embers_heal_a_quarter_of_max_hp_in_all_over_their_time() -> void:
	var given: float = 0.0
	var ticks: int = 0
	while ticks < 1000:
		var heal: float = CampLevels.embers_heal(140.0, given, 1.0 / 60.0, 0.25, 5.0)
		if heal <= 0.0001:
			break
		given += heal
		ticks += 1
	assert_float(given).is_equal_approx(35.0, 0.001)
	assert_int(ticks).is_between(299, 301)
	assert_float(CampLevels.embers_heal(140.0, 35.0, 1.0, 0.25, 5.0)).is_equal(0.0)


func test_embers_without_a_duration_heal_at_once_and_never_backwards() -> void:
	assert_float(CampLevels.embers_heal(80.0, 0.0, 0.1, 0.25, 0.0)).is_equal(20.0)
	assert_float(CampLevels.embers_heal(80.0, 50.0, 0.1, 0.25, 0.0)).is_equal(0.0)
	assert_float(CampLevels.embers_heal(80.0, 0.0, -1.0, 0.25, 5.0)).is_equal(0.0)


func test_a_rest_tops_up_an_empty_belt_only_at_the_last_level() -> void:
	assert_int(CampLevels.tonics_after_rest(1, 0)).is_equal(0)
	assert_int(CampLevels.tonics_after_rest(2, 0)).is_equal(0)
	assert_int(CampLevels.tonics_after_rest(3, 0)).is_equal(1)
	assert_int(CampLevels.tonics_after_rest(3, 2)).is_equal(2)


# --- tonics ---

func test_a_drink_heals_35_percent_and_starts_the_gap() -> void:
	var b := TonicBelt.new()
	assert_float(b.drink(1, 10.0, 140.0)).is_equal_approx(49.0, 0.0001)
	assert_float(b.wait).is_equal(1.0)


func test_a_drink_that_would_do_nothing_is_refused_without_a_gap() -> void:
	var b := TonicBelt.new()
	assert_float(b.drink(0, 10.0, 100.0)).override_failure_message("none carried").is_equal(0.0)
	assert_float(b.drink(2, 100.0, 100.0)).override_failure_message("full HP").is_equal(0.0)
	assert_float(b.drink(2, 0.0, 100.0)).override_failure_message("down").is_equal(0.0)
	assert_float(b.wait).is_equal(0.0)


func test_the_gap_between_two_drinks() -> void:
	var b := TonicBelt.new()
	b.drink(3, 10.0, 100.0)
	b.step(0.99)
	assert_bool(b.can_drink(2, 10.0, 100.0)).is_false()
	b.step(0.02)
	assert_bool(b.can_drink(2, 10.0, 100.0)).is_true()
	b.step(-5.0)
	assert_float(b.wait).is_equal(0.0)


func test_the_belt_holds_three() -> void:
	var b := TonicBelt.new()
	assert_array([0, 1, 2, 3, 4].map(b.has_room)).is_equal([true, true, true, false, false])


# --- soup, candle, salts, max HP ---

func test_soup_and_candle_are_used_once_each_until_a_rest() -> void:
	var active: Array[StringName] = []
	assert_bool(ConsumableRules.use(active, ConsumableRules.SOUP)).is_true()
	assert_bool(ConsumableRules.use(active, ConsumableRules.SOUP)).is_false()
	assert_bool(ConsumableRules.use(active, ConsumableRules.CANDLE)).is_true()
	assert_bool(ConsumableRules.use(active, &"porridge")).is_false()
	assert_array(active).is_equal([&"soup", &"candle"])


func test_salts_lift_only_the_last_one_standing() -> void:
	assert_bool(ConsumableRules.salts_trigger(1, 0)).is_true()
	assert_bool(ConsumableRules.salts_trigger(1, 1)).is_false()
	assert_bool(ConsumableRules.salts_trigger(0, 0)).is_false()


func test_max_hp_of_the_plan() -> void:
	# One certificate: Brute 147, Gunslinger 84, Vampire 105.
	assert_float(ConsumableRules.max_hp(140.0, 1, 0.05, false, 0.15)).is_equal(147.0)
	assert_float(ConsumableRules.max_hp(80.0, 1, 0.05, false, 0.15)).is_equal(84.0)
	assert_float(ConsumableRules.max_hp(100.0, 1, 0.05, false, 0.15)).is_equal(105.0)


func test_max_hp_shares_add_up_on_the_base() -> void:
	assert_float(ConsumableRules.max_hp(100.0, 0, 0.05, false, 0.15)).is_equal(100.0)
	assert_float(ConsumableRules.max_hp(100.0, 0, 0.05, true, 0.15)).is_equal(115.0)
	assert_float(ConsumableRules.max_hp(100.0, 6, 0.05, false, 0.15)).is_equal(130.0)
	assert_float(ConsumableRules.max_hp(100.0, 6, 0.05, true, 0.15)).is_equal(145.0)
	assert_float(ConsumableRules.max_hp(81.0, 1, 0.05, false, 0.15)).is_equal(85.0)
	assert_float(ConsumableRules.max_hp(100.0, -3, 0.05, false, 0.15)).is_equal(100.0)
