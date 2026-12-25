extends GdUnitTestSuite
## Slice 2 chunk 9 (plan section 4.6): the shop row states and cost text
## (pure ShopRules), and the stat keys UpgradeStats maps to the tuning data.

const Fx := preload("res://test/unit/gunsmith_catalog_fixture.gd")


func _state() -> UpgradeState:
	return UpgradeState.new(Fx.catalog())


func _wallet(cores: int, brass: int, wax: int) -> Wallet:
	var w := Wallet.new()
	w.add_cores(cores)
	w.add_material(Wallet.BRASS_SCRAP, brass)
	w.add_material(Wallet.WAX_SEAL, wax)
	w.add_coins(12)
	return w


# --- row states ---

func test_every_row_is_available_with_enough_and_nothing_owned_except_locked_iii() -> void:
	var u: UpgradeState = _state()
	var w: Wallet = Fx.rich_wallet()
	assert_int(ShopRules.row_state(u, w, Fx.RICOCHET_2)).is_equal(ShopRules.RowState.AVAILABLE)
	assert_int(ShopRules.row_state(u, w, Fx.RICOCHET_3)).is_equal(ShopRules.RowState.LOCKED)
	assert_int(ShopRules.row_state(u, w, Fx.HEAVY_ROUNDS)).is_equal(ShopRules.RowState.AVAILABLE)
	assert_int(ShopRules.row_state(u, w, Fx.WIDE_VOLLEY)).is_equal(ShopRules.RowState.AVAILABLE)


func test_rows_are_cant_afford_when_any_ingredient_is_short() -> void:
	var u: UpgradeState = _state()
	# Cores but too little Gear Scrap, and no Wax Seal.
	var w: Wallet = _wallet(5, 1, 0)
	assert_int(ShopRules.row_state(u, w, Fx.RICOCHET_2)).is_equal(ShopRules.RowState.CANT_AFFORD)
	assert_int(ShopRules.row_state(u, w, Fx.HEAVY_ROUNDS)).is_equal(ShopRules.RowState.CANT_AFFORD)
	assert_int(ShopRules.row_state(u, w, Fx.WIDE_VOLLEY)).is_equal(ShopRules.RowState.CANT_AFFORD)
	# Materials but no Core.
	w = _wallet(0, 9, 9)
	assert_int(ShopRules.row_state(u, w, Fx.RICOCHET_2)).is_equal(ShopRules.RowState.CANT_AFFORD)
	assert_int(ShopRules.row_state(u, w, Fx.WIDE_VOLLEY)).is_equal(ShopRules.RowState.CANT_AFFORD)


func test_exact_cost_is_affordable() -> void:
	var u: UpgradeState = _state()
	assert_int(ShopRules.row_state(u, _wallet(1, 2, 0), Fx.RICOCHET_2)) \
		.is_equal(ShopRules.RowState.AVAILABLE)
	assert_int(ShopRules.row_state(u, _wallet(1, 0, 1), Fx.WIDE_VOLLEY)) \
		.is_equal(ShopRules.RowState.AVAILABLE)


@warning_ignore("unused_parameter")
func test_locked_wins_over_affordability(rich: bool, test_parameters := [[true], [false]]) -> void:
	var w: Wallet = Fx.rich_wallet() if rich else Wallet.new()
	assert_int(ShopRules.row_state(_state(), w, Fx.RICOCHET_3)).is_equal(ShopRules.RowState.LOCKED)


func test_iii_unlocks_once_ii_is_owned_and_follows_the_wallet() -> void:
	var u: UpgradeState = _state()
	u.owned.append(Fx.RICOCHET_2)
	assert_int(ShopRules.row_state(u, _wallet(1, 3, 0), Fx.RICOCHET_3)) \
		.is_equal(ShopRules.RowState.AVAILABLE)
	assert_int(ShopRules.row_state(u, _wallet(1, 2, 0), Fx.RICOCHET_3)) \
		.is_equal(ShopRules.RowState.CANT_AFFORD)


@warning_ignore("unused_parameter")
func test_owned_wins_over_everything(rich: bool, test_parameters := [[true], [false]]) -> void:
	var u: UpgradeState = _state()
	for id: StringName in [Fx.RICOCHET_2, Fx.RICOCHET_3, Fx.HEAVY_ROUNDS, Fx.WIDE_VOLLEY]:
		u.owned.append(id)
	var w: Wallet = Fx.rich_wallet() if rich else Wallet.new()
	for id: StringName in u.ids():
		assert_int(ShopRules.row_state(u, w, id)).override_failure_message(String(id)) \
			.is_equal(ShopRules.RowState.OWNED)


func test_owned_iii_shows_owned_even_if_ii_were_missing() -> void:
	# A hand-edited save could own III without II; it is still owned.
	var u: UpgradeState = _state()
	u.owned.append(Fx.RICOCHET_3)
	assert_int(ShopRules.row_state(u, Wallet.new(), Fx.RICOCHET_3)).is_equal(ShopRules.RowState.OWNED)


# --- texts ---

func test_state_texts() -> void:
	assert_str(ShopRules.state_text(ShopRules.RowState.AVAILABLE)).is_equal("available")
	assert_str(ShopRules.state_text(ShopRules.RowState.CANT_AFFORD)).is_equal("can't afford")
	assert_str(ShopRules.state_text(ShopRules.RowState.LOCKED, "Ricochet II")) \
		.is_equal("locked: needs Ricochet II")
	assert_str(ShopRules.state_text(ShopRules.RowState.LOCKED)).is_equal("locked")
	assert_str(ShopRules.state_text(ShopRules.RowState.OWNED)).is_equal("owned")


func test_cost_text_lists_cores_first_then_materials() -> void:
	assert_str(ShopRules.cost_text({&"brass_scrap": 2, &"cores": 1})).is_equal("1 Core, 2 Gear Scrap")
	assert_str(ShopRules.cost_text({&"cores": 1, &"wax_seal": 1})).is_equal("1 Core, 1 Wax Seal")
	assert_str(ShopRules.cost_text({&"cores": 2, &"shards": 5})).is_equal("2 Cores, 5 Shards")


# --- UpgradeStats ---

func _hero() -> HeroStats:
	return (load("res://src/data/gunslinger_stats.tres") as HeroStats).duplicate(true)


func _globals() -> GlobalTuning:
	return (load("res://src/data/global_tuning.tres") as GlobalTuning).duplicate(true)


func test_base_values_are_the_slice1_gunslinger_values() -> void:
	var h: HeroStats = _hero()
	var g: GlobalTuning = _globals()
	var base: Dictionary = Fx.base_values()
	for key: StringName in UpgradeStats.KEYS:
		assert_float(UpgradeStats.base_value(key, h, g)).override_failure_message(String(key)) \
			.is_equal(float(base[key]))


func test_every_catalog_effect_names_a_known_stat_key() -> void:
	var catalog: UpgradeCatalog = load("res://src/data/upgrade_catalog.tres") as UpgradeCatalog
	for def: UpgradeDef in catalog.upgrades:
		for e: StatModDef in def.effects:
			assert_bool(UpgradeStats.KEYS.has(e.key)).override_failure_message(
				"%s: %s" % [def.id, e.key]).is_true()


func test_resolver_reads_the_live_base_under_owned_upgrades() -> void:
	var h: HeroStats = _hero()
	var g: GlobalTuning = _globals()
	var u: UpgradeState = _state()
	var r: StatResolver = UpgradeStats.resolver(h, g, u)
	assert_int(r.int_value(UpgradeStats.MAX_BOUNCES)).is_equal(1)
	u.owned.append(Fx.RICOCHET_2)
	u.owned.append(Fx.HEAVY_ROUNDS)
	assert_int(r.int_value(UpgradeStats.MAX_BOUNCES)).is_equal(2)
	assert_float(r.value(UpgradeStats.SHOT_DAMAGE)).is_equal_approx(12.0, 0.0001)
	g.max_bounces = 3
	h.attack_damage = 20.0
	assert_int(r.int_value(UpgradeStats.MAX_BOUNCES)).is_equal(4)
	assert_float(r.value(UpgradeStats.SHOT_DAMAGE)).is_equal_approx(24.0, 0.0001)


func test_resolver_without_upgrades_is_the_base() -> void:
	var h: HeroStats = _hero()
	var r: StatResolver = UpgradeStats.resolver(h, _globals(), null)
	assert_int(r.int_value(UpgradeStats.VOLLEY_COUNT)).is_equal(5)
	assert_float(r.value(UpgradeStats.VOLLEY_FAN)).is_equal(60.0)
