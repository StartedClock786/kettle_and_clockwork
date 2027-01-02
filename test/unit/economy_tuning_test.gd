extends GdUnitTestSuite
## Slice 4.5 chunk 0, plan sections 4.1 to 4.6 and 4.8: economy_tuning.tres
## holds the plan's numbers, every one of them is on the F1 panel, and the
## catalog's moves carry their tiers.

const T := UpgradeSpec.Tier

## The plan's tables, in full: a changed default must be changed here too.
const PLAN: Dictionary = {
	"coin_none_chance": 0.25,
	"coin_small_min": 4, "coin_small_max": 7,
	"coin_medium_min": 5, "coin_medium_max": 10,
	"coin_large_min": 6, "coin_large_max": 12,
	"purse_base": 350, "purse_step": 100, "purse_price": 30,
	"stall_2_price": 40, "stall_3_price": 60,
	"campfire_2_price": 40, "campfire_3_price": 80,
	"embers_radius": 120.0, "embers_heal": 0.25, "embers_time": 5.0,
	"certificate_price": 60, "certificate_share": 0.05,
	"tonic_price": 10, "tonic_heal": 0.35, "tonic_max": 3, "tonic_gap": 1.0,
	"pot_price": 30, "soup_price": 5, "soup_share": 0.15,
	"candle_price": 5, "candle_radius": 360.0,
	"salts_price": 30, "salts_heal": 0.3, "salts_safety": 1.5,
	"eels_price": 2, "eels_heal": 0.1, "eel_licence_price": 3,
	"eel_stage_points": 6, "eel_rest_points": 2, "eel_bought_points": 1,
	"eel_licence_points": 2, "eel_min_rests": 2,
	"mud_iou_price": 3, "mud_stage_points": 6, "mud_rest_points": 2,
	"mud_glint_points": 1, "mud_iou_points": 2, "mud_job_points": 1, "mud_min_rests": 2,
	"gag_eel_price": 5, "gag_hat_price": 10, "gag_shoe_price": 15,
	"gag_dent_price": 1, "gag_stamp_price": 10, "gag_wig_price": 15,
	"build_1_price": 30, "build_2_price": 50,
	"pond_heal_1": 0.18, "pond_heal_2": 0.21,
	"stage_swap_mult_1": 0.9, "stage_swap_mult_2": 0.8,
	"stone_safety_1": 1.0, "stone_safety_2": 2.0,
}

var _tuning: Node


func before_test() -> void:
	_tuning = auto_free(load("res://src/autoload/tuning.gd").new())
	_tuning.load_all()


static func _fields(o: Object) -> Array[String]:
	var out: Array[String] = []
	for p: Dictionary in o.get_property_list():
		if p["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and p["usage"] & PROPERTY_USAGE_STORAGE:
			out.append(p["name"])
	return out


func test_the_resource_holds_exactly_the_plans_numbers() -> void:
	var fields: Array[String] = _fields(_tuning.economy)
	assert_array(fields).contains_exactly_in_any_order(PLAN.keys())
	var fresh := EconomyTuning.new()
	for f: String in PLAN:
		assert_that(_tuning.economy.get(f)).override_failure_message(f).is_equal(PLAN[f])
		assert_that(fresh.get(f)).override_failure_message(f + " (script)").is_equal(PLAN[f])


func test_every_value_is_on_the_panel_and_inside_its_slider() -> void:
	var on_panel: Array[String] = []
	var extra: Dictionary = TuningParams.extra_from(_tuning)
	for p: TuningParam in TuningParams.slice4_5():
		if p.source == "upgrade":
			continue  # the moves' costs, below
		on_panel.append(p.field)
		assert_str(p.key).is_equal("economy/" + p.field)
		assert_str(p.group).is_equal("Economy")
		var v: float = TuningParams.read(p, _tuning.globals, _tuning.matchups, {}, extra)
		assert_float(v).override_failure_message(p.key).is_equal_approx(float(PLAN[p.field]), 0.0001)
		assert_float(v).override_failure_message(p.key).is_between(p.min_value, p.max_value)
		assert_bool(p.is_int).override_failure_message(p.key).is_equal(PLAN[p.field] is int)
	assert_array(on_panel).contains_exactly_in_any_order(PLAN.keys())


func test_a_slider_changes_the_live_value_and_prints() -> void:
	var extra: Dictionary = TuningParams.extra_from(_tuning)
	TuningParams.write(TuningParams.find("economy/tonic_price"), _tuning.globals,
		_tuning.matchups, 13.4, {}, extra)
	assert_int(_tuning.economy.tonic_price).is_equal(13)
	var text: String = TuningParams.print_text(_tuning.globals, _tuning.matchups, {}, extra)
	assert_str(text).contains("[economy_tuning.tres]")
	assert_str(text).contains("tonic_price = 13")


## Definition of done 5 (chunk 8): the moves' costs, which live in the
## catalog, are on the panel too: exactly those the catalog has.
func test_every_moves_cost_is_on_the_panel_and_inside_its_slider() -> void:
	var extra: Dictionary = TuningParams.extra_from(_tuning)
	var on_panel: Dictionary = {}
	for p: TuningParam in TuningParams.move_costs():
		assert_str(p.group).is_equal("Economy")
		assert_bool(p.is_int).is_true()
		var v: float = TuningParams.read(p, _tuning.globals, _tuning.matchups, {}, extra)
		assert_float(v).override_failure_message(p.key).is_between(p.min_value, p.max_value)
		on_panel[p.key] = int(v)
	var in_catalog: Dictionary = {}
	for def: UpgradeDef in _tuning.upgrades.upgrades:
		for id: StringName in def.cost:
			in_catalog["upgrade/%s/cost:%s" % [def.id, id]] = def.cost[id]
	assert_int(in_catalog.size()).is_equal(15)
	assert_dict(on_panel).is_equal(in_catalog)


func test_a_moves_price_slider_counts_at_once_and_prints() -> void:
	var ups := UpgradeState.new(_tuning.upgrades.to_specs())
	var extra: Dictionary = TuningParams.extra_from(_tuning)
	TuningParams.write(TuningParams.find("upgrade/gs_ricochet_2/cost:coins"), _tuning.globals,
		_tuning.matchups, 13.4, {}, extra)
	assert_dict(ups.spec(&"gs_ricochet_2").cost).is_equal(
		{&"cores": 1, &"brass_scrap": 2, &"coins": 13})
	assert_int(ups.spec(&"gs_heavy_rounds").cost[&"coins"]).is_equal(8)
	assert_array(Array(_tuning.upgrades.validate())).is_empty()
	var text: String = TuningParams.print_text(_tuning.globals, _tuning.matchups, {}, extra)
	var block: String = text.get_slice("[upgrade_catalog.tres, gs_ricochet_2]\ncost = ", 1) \
		.get_slice("\n}", 0) + "\n}"
	assert_dict(str_to_var(block)).is_equal({&"cores": 1, &"brass_scrap": 2, &"coins": 13})
	# The file on disk, and any other copy, keeps its price.
	var other: Node = auto_free(load("res://src/autoload/tuning.gd").new())
	other.load_all()
	assert_int(other.upgrades.get_def(&"gs_ricochet_2").cost[&"coins"]).is_equal(8)


func test_the_values_reach_the_rules() -> void:
	var e: EconomyTuning = _tuning.economy
	e.coin_none_chance = 0.5
	e.coin_large_max = 20
	e.tonic_gap = 2.0
	e.tonic_heal = 0.5
	e.tonic_max = 2
	var r: CoinRules = e.apply_to_coins()
	assert_float(r.none_chance).is_equal(0.5)
	assert_that(r.amounts(CoinRules.Size.SMALL)).is_equal(Vector2i(4, 7))
	assert_that(r.amounts(CoinRules.Size.MEDIUM)).is_equal(Vector2i(5, 10))
	assert_that(r.amounts(CoinRules.Size.LARGE)).is_equal(Vector2i(6, 20))
	var belt := TonicBelt.new()
	belt.wait = 0.4
	assert_object(e.apply_to_belt(belt)).is_same(belt)
	assert_array([belt.cap, belt.gap, belt.heal, belt.wait]).is_equal([2, 2.0, 0.5, 0.4])


func test_the_codecs_purse_matches_the_tuning() -> void:
	assert_int(_tuning.economy.purse_base).is_equal(Wallet.BASE_COIN_LIMIT)
	assert_int(_tuning.economy.purse_step).is_equal(Wallet.COIN_LIMIT_STEP)
	assert_int(_tuning.economy.tonic_max).is_equal(SaveData.TONICS_MAX)


func test_every_gag_item_has_a_price() -> void:
	var prices: Array = GagItems.IDS.map(_tuning.economy.gag_price)
	assert_array(prices).is_equal([5, 10, 15, 1, 10, 15])
	assert_int(_tuning.economy.gag_price(&"right_shoe")).is_equal(0)


func test_the_catalogs_tiers() -> void:
	var want: Dictionary = {
		&"gs_ricochet_2": T.L2, &"gs_heavy_rounds": T.L2, &"gs_wide_volley": T.L2,
		&"gs_ricochet_3": T.L3, &"gs_flare_round": T.MASTER}
	var specs: Array[UpgradeSpec] = _tuning.upgrades.to_specs()
	assert_int(specs.size()).is_equal(want.size())
	for s: UpgradeSpec in specs:
		assert_int(s.tier).override_failure_message(s.id).is_equal(want[s.id])


func test_a_cost_may_name_coins() -> void:
	var cat: UpgradeCatalog = _tuning.upgrades
	cat.upgrades[0].cost = {&"cores": 1, &"coins": 8}
	assert_array(Array(cat.validate())).is_empty()
