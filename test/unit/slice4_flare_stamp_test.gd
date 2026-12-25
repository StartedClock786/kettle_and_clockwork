extends GdUnitTestSuite
## Slice 4 chunk 0: the Flare Round in the upgrade catalog (plan sections 2
## and 4.6; Slice 4.5 prices: 3 Cores, 3 Gear Scrap, 20 brass; all four Gunsmith upgrades and the Lamplighter's Formula
## first; not on the shelf without the Formula) and the stamp source aliases
## (section 2: a notary and its stamp quest count as one source).

const Fx = preload("res://test/unit/gunsmith_catalog_fixture.gd")
const FLARE: StringName = &"gs_flare_round"
const FORMULA: StringName = &"lamplighters_formula"
const FOUR: Array[StringName] = [&"gs_ricochet_2", &"gs_ricochet_3",
	&"gs_heavy_rounds", &"gs_wide_volley"]

var _catalog: UpgradeCatalog


func before_test() -> void:
	_catalog = load("res://src/data/upgrade_catalog.tres").duplicate(true)


func _state() -> UpgradeState:
	var u := UpgradeState.new(_catalog.to_specs())
	# The stall gate has its own tests (stall_level_test.gd).
	u.stall_levels = {&"gunsmith": 3}
	return u


# --- the catalog entry ---

func test_the_catalog_is_still_valid() -> void:
	assert_array(Array(_catalog.validate())).is_empty()


func test_the_flare_round_is_the_gunsmiths_fifth_upgrade() -> void:
	assert_array(_catalog.ids()).is_equal(FOUR + [FLARE])
	var d: UpgradeDef = _catalog.get_def(FLARE)
	assert_str(String(d.merchant)).is_equal("gunsmith")
	assert_dict(d.cost).is_equal({&"cores": 3, &"brass_scrap": 3, &"coins": 20})
	assert_array(d.requires_also).is_equal(FOUR)
	assert_array(d.requires_items).is_equal([FORMULA])
	assert_array(d.effects.map(func(e: StatModDef) -> StringName: return e.key)) \
			.is_equal([UpgradeStats.FLARE_ROUND])


func test_the_flare_round_stat_is_0_before_and_1_after() -> void:
	var u := _state()
	var hero: HeroStats = load("res://src/data/gunslinger_stats.tres")
	var globals: GlobalTuning = load("res://src/data/global_tuning.tres")
	var res: StatResolver = UpgradeStats.resolver(hero, globals, u)
	assert_float(res.value(UpgradeStats.FLARE_ROUND)).is_equal(0.0)
	u.owned.append(FLARE)
	assert_float(res.value(UpgradeStats.FLARE_ROUND)).is_equal(1.0)


# --- buying ---

func test_not_on_the_shelf_without_the_formula() -> void:
	var u := _state()
	u.owned.append_array(FOUR)
	assert_bool(u.is_on_shelf(FLARE)).is_false()
	assert_bool(u.is_unlocked(FLARE)).is_false()
	assert_bool(u.can_buy(FLARE, Fx.rich_wallet())).is_false()


func test_with_the_formula_but_not_all_four_upgrades_it_is_locked() -> void:
	for missing: StringName in FOUR:
		var u := _state()
		u.held_items = [FORMULA]
		for id: StringName in FOUR:
			if id != missing:
				u.owned.append(id)
		assert_bool(u.is_on_shelf(FLARE)).is_true()
		assert_bool(u.is_unlocked(FLARE)).override_failure_message(missing).is_false()
		assert_bool(u.can_buy(FLARE, Fx.rich_wallet())).is_false()


func test_with_the_formula_and_all_four_it_is_bought_for_3_cores() -> void:
	var u := _state()
	u.held_items = [FORMULA]
	u.owned.append_array(FOUR)
	var w := Fx.rich_wallet()
	var cores: int = w.cores
	assert_bool(u.buy(FLARE, w)).is_true()
	assert_int(w.cores).is_equal(cores - 3)
	assert_bool(u.is_owned(FLARE)).is_true()


func test_two_cores_are_not_enough() -> void:
	var u := _state()
	u.held_items = [FORMULA]
	u.owned.append_array(FOUR)
	var w := Wallet.new()
	w.add_cores(2)
	w.add_material(Wallet.BRASS_SCRAP, 3)
	w.add_coins(20)
	assert_bool(u.can_buy(FLARE, w)).is_false()


func test_upgrades_without_items_are_always_on_the_shelf() -> void:
	var u := _state()
	for id: StringName in FOUR:
		assert_bool(u.is_on_shelf(id)).is_true()


func test_validate_finds_unknown_requirements() -> void:
	var d: UpgradeDef = _catalog.get_def(FLARE)
	d.requires_also = [&"gs_no_such"]
	d.requires_items = [&""]
	assert_int(_catalog.validate().size()).is_equal(2)
	d.requires_also = [FLARE]
	d.requires_items = []
	assert_array(Array(_catalog.validate())).contains(["gs_flare_round requires itself"])


# --- stamp aliases ---

func test_each_notary_is_an_alias_of_its_stamp_quest() -> void:
	assert_str(String(StampBook.canonical(&"notary_bakers_row"))).is_equal("collateral")
	assert_str(String(StampBook.canonical(&"notary_bureau_terrace"))).is_equal("pending_deceased")
	assert_str(String(StampBook.canonical(&"notary_gilded_heights"))).is_equal("off_with_his_head")
	assert_str(String(StampBook.canonical(&"debug_1"))).is_equal("debug_1")


func test_a_notary_stamp_and_its_quest_stamp_count_once() -> void:
	var data := SaveData.new()
	var b := StampBook.new(data)
	assert_bool(b.give_stamp(&"notary_bakers_row")).is_true()
	assert_bool(b.has_stamp(StampBook.COLLATERAL)).is_true()
	assert_bool(b.can_stamp(StampBook.COLLATERAL)).is_false()
	assert_bool(b.give_stamp(StampBook.COLLATERAL)).is_false()
	assert_array(data.stamps).is_equal([&"notary_bakers_row"])


func test_a_quest_stamp_blocks_its_notary() -> void:
	var data := SaveData.new()
	var b := StampBook.new(data)
	assert_bool(b.give_stamp(StampBook.PENDING_DECEASED)).is_true()
	assert_bool(b.give_stamp(&"notary_bureau_terrace")).is_false()
	assert_bool(b.give_stamp(&"notary_gilded_heights")).is_true()
	assert_bool(b.give_stamp(StampBook.COLLATERAL)).is_true()
	assert_bool(b.is_full()).is_true()


func test_the_notary_asks_through_the_alias_in_dialogue() -> void:
	var data := SaveData.new()
	data.stamps.append(StampBook.COLLATERAL)
	var ctx := DialogueContext.make("brute", data)
	assert_bool(ctx.stamped("notary_bakers_row")).is_true()
	assert_bool(ctx.stamped("notary_gilded_heights")).is_false()
