extends GdUnitTestSuite
## Slice 2 chunk 0: the new tuning resources load with the plan's defaults,
## and the upgrade catalog is valid and matches section 4.6.

const Fixture := preload("res://test/unit/gunsmith_catalog_fixture.gd")

var _tuning: Node


func before_test() -> void:
	_tuning = auto_free(load("res://src/autoload/tuning.gd").new())
	_tuning.load_all()


func test_all_slice2_resources_load() -> void:
	assert_object(_tuning.loot).is_not_null()
	assert_object(_tuning.runner).is_not_null()
	assert_object(_tuning.upgrades).is_not_null()
	# The Test Field's two (Slice 3 chunk 17 adds the Citadel's four).
	var field: int = 0
	for def: ChallengeDef in _tuning.challenges.values():
		if def.region_id == &"test_field":
			field += 1
	assert_int(field).is_equal(2)
	var live: Node = Engine.get_main_loop().root.get_node_or_null("Tuning")
	assert_object(live.get("loot")).is_not_null()
	assert_object(live.get("upgrades")).is_not_null()


func test_loot_defaults_match_plan() -> void:
	var l: LootTuning = _tuning.loot
	assert_float(l.shard_chance_early).is_equal(0.70)
	assert_float(l.shard_chance_late).is_equal(0.10)
	assert_int(l.taper_start).is_equal(50)
	assert_int(l.cap).is_equal(100)
	assert_float(l.poop_chance_capped).is_equal(0.30)
	assert_float(l.material_chance).is_equal(0.05)
	assert_int(l.bark_kill).is_equal(90)
	assert_int(l.challenge_shards).is_equal(5)
	assert_float(l.luck_band).is_equal(3.0)


func test_loot_tuning_feeds_the_curve() -> void:
	var c: LootCurve = _tuning.loot.apply_to()
	assert_float(c.shard_chance(1)).is_equal_approx(0.70, 1e-9)
	assert_float(c.shard_chance(100)).is_equal_approx(0.10, 1e-9)
	assert_float(c.shard_chance(101)).is_equal(0.0)
	assert_float(c.expected_shards(42)).is_equal_approx(29.4, 1e-9)
	assert_float(c.luck_band).is_equal(3.0)


func test_loot_edits_reach_an_existing_curve() -> void:
	var c: LootCurve = _tuning.loot.apply_to()
	_tuning.loot.shard_chance_early = 0.5
	_tuning.loot.luck_band = 0.0
	_tuning.loot.apply_to(c)
	assert_float(c.shard_chance(1)).is_equal_approx(0.5, 1e-9)
	assert_float(c.luck_band).is_equal(0.0)


func test_runner_defaults_match_plan() -> void:
	var r: RunnerStats = _tuning.runner
	assert_str(String(r.enemy_id)).is_equal("runner")
	assert_float(r.max_hp).is_equal(30.0)
	assert_float(r.spot_radius).is_equal(220.0)
	assert_float(r.flee_speed).is_equal(175.0)
	assert_float(r.run_time).is_equal(2.2)
	assert_float(r.stumble_time).is_equal(0.9)
	assert_float(r.escape_time).is_equal(14.0)
	assert_float(r.wander_radius).is_equal(60.0)


func test_runner_matchups_are_neutral() -> void:
	for hero: StringName in [&"brute", &"gunslinger"]:
		assert_float(_tuning.matchups.get_dealt(hero, _tuning.runner.enemy_id)).is_equal(1.0)


func test_challenge_defaults_match_plan() -> void:
	var c4: ChallengeDef = _tuning.challenge(&"test_field_c4")
	assert_int(c4.template).is_equal(ChallengeDef.Template.TIME_LIMIT)
	assert_float(c4.seconds).is_equal(25.0)
	assert_str(String(c4.cluster_name)).is_equal("4")
	assert_str(String(c4.region_id)).is_equal("test_field")
	var c6: ChallengeDef = _tuning.challenge(&"test_field_c6")
	assert_int(c6.template).is_equal(ChallengeDef.Template.HERO_ONLY)
	assert_str(String(c6.hero_id)).is_equal("gunslinger")
	assert_str(String(c6.cluster_name)).is_equal("6")
	for id: StringName in _tuning.challenges:
		var c: ChallengeDef = _tuning.challenges[id]
		assert_str(String(c.challenge_id)).is_equal(String(id))
		assert_str(c.notice_text).is_not_empty()


# --- upgrade catalog ---

func test_catalog_is_valid() -> void:
	assert_array(Array(_tuning.upgrades.validate())).is_empty()


func test_catalog_has_the_four_gunsmith_upgrades_in_order() -> void:
	# Slice 4 adds the Flare Round as the fifth (slice4_flare_stamp_test.gd).
	var ids: Array[StringName] = _tuning.upgrades.ids()
	assert_array(ids).is_equal([Fixture.RICOCHET_2, Fixture.RICOCHET_3,
			Fixture.HEAVY_ROUNDS, Fixture.WIDE_VOLLEY, &"gs_flare_round"])
	assert_int(_tuning.upgrades.for_merchant(&"gunsmith").size()).is_equal(5)
	for u: UpgradeDef in _tuning.upgrades.upgrades:
		assert_str(u.display_name).is_not_empty()
		assert_str(u.effect_text).is_not_empty()


func test_catalog_matches_the_plan_table() -> void:
	var expected: Array[UpgradeSpec] = Fixture.catalog()
	# The four Slice 2 upgrades come first; Slice 4's Flare Round follows.
	var actual: Array[UpgradeSpec] = _tuning.upgrades.to_specs().slice(0, 4)
	assert_int(actual.size()).is_equal(expected.size())
	for i: int in expected.size():
		var e: UpgradeSpec = expected[i]
		var a: UpgradeSpec = actual[i]
		assert_str(String(a.id)).is_equal(String(e.id))
		assert_dict(a.cost).is_equal(e.cost)
		assert_str(String(a.requires)).is_equal(String(e.requires))
		assert_bool(a.optional).is_equal(e.optional)
		assert_int(a.effects.size()).is_equal(e.effects.size())
		for j: int in e.effects.size():
			assert_str(String(a.effects[j].key)).is_equal(String(e.effects[j].key))
			assert_float(a.effects[j].add).is_equal(e.effects[j].add)
			assert_float(a.effects[j].mult).is_equal(e.effects[j].mult)


func test_catalog_specs_drive_the_resolver() -> void:
	var specs: Array[UpgradeSpec] = _tuning.upgrades.to_specs()
	var state := UpgradeState.new(specs)
	state.stall_levels = {&"gunsmith": 2}
	var wallet: Wallet = Fixture.rich_wallet()
	for id: StringName in [Fixture.RICOCHET_2, Fixture.RICOCHET_3, Fixture.HEAVY_ROUNDS, Fixture.WIDE_VOLLEY]:
		assert_bool(state.buy(id, wallet)).is_true()
	var base: Dictionary = Fixture.base_values()
	var resolver := StatResolver.new(func(key: StringName) -> float: return base[key], state)
	assert_int(resolver.int_value(Fixture.MAX_BOUNCES)).is_equal(3)
	assert_float(resolver.value(Fixture.SHOT_DAMAGE)).is_equal_approx(12.0, 1e-9)
	assert_int(resolver.int_value(Fixture.VOLLEY_COUNT)).is_equal(7)
	assert_float(resolver.value(Fixture.VOLLEY_FAN)).is_equal_approx(80.0, 1e-9)


func test_validate_catches_bad_entries() -> void:
	var cat := UpgradeCatalog.new()
	cat.upgrades = [_def(&"a", {&"cores": 1}), _def(&"a", {&"cores": 1}),
			_def(&"", {&"cores": 1}), _def(&"b", {}), _def(&"c", {&"gold": 1}),
			_def(&"d", {&"cores": 0}), _def(&"e", {&"cores": 1}, &"missing"),
			_def(&"f", {&"cores": 1}, &"f")] as Array[UpgradeDef]
	var errors: String = "\n".join(cat.validate())
	for fragment: String in ["duplicate id a", "empty id", "b: empty cost", "unknown cost id gold",
			"bad amount 0", "e requires unknown missing", "f requires itself"]:
		assert_str(errors).contains(fragment)


func test_runtime_edits_do_not_leak_into_other_instances() -> void:
	_tuning.loot.challenge_shards = 10
	_tuning.runner.flee_speed = 999.0
	_tuning.upgrades.upgrades[0].cost[&"cores"] = 9
	_tuning.upgrades.upgrades[0].effects[0].add = 5.0
	_tuning.challenge(&"test_field_c4").seconds = 1.0
	var other: Node = auto_free(load("res://src/autoload/tuning.gd").new())
	other.load_all()
	assert_int(other.loot.challenge_shards).is_equal(5)
	assert_float(other.runner.flee_speed).is_equal(175.0)
	assert_int(other.upgrades.upgrades[0].cost[&"cores"]).is_equal(1)
	assert_float(other.upgrades.upgrades[0].effects[0].add).is_equal(1.0)
	assert_float(other.challenge(&"test_field_c4").seconds).is_equal(25.0)


func test_load_all_discards_slice2_edits() -> void:
	_tuning.loot.luck_band = 0.0
	_tuning.load_all()
	assert_float(_tuning.loot.luck_band).is_equal(3.0)


func _def(id: StringName, cost: Dictionary, requires: StringName = &"") -> UpgradeDef:
	var d := UpgradeDef.new()
	d.id = id
	d.cost = cost
	d.requires = requires
	var mod := StatModDef.new()
	mod.key = &"x"
	d.effects = [mod] as Array[StatModDef]
	return d
