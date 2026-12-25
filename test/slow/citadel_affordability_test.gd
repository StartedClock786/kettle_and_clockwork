extends GdUnitTestSuite
## Slice 4.5 chunk 2 (plan sections 4.3 and 5): farming is optional, checked
## against the real scene and the real data. One clear of the Citadel's
## counted enemies pays, in Brass Coins, for everything in the plan's Citadel
## table, for 1,000 fixed seeds; its clusters pay the Gear Scrap; and the
## starting purse holds it all. A price, drop or placement change that breaks
## this turns the suite red.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const SEEDS: int = 1000

var _dir: String


func after_test() -> void:
	SaveStoreTestHelper.remove_tree(_dir)


func _citadel() -> Region:
	_dir = create_temp_dir("affordability_%d" % Time.get_ticks_usec())
	var gs: Node = auto_free(GAME_STATE.new())
	gs.configure(SaveStore.new(_dir))
	add_child(gs)
	var host: Node2D = auto_free(Node2D.new())
	add_child(host)
	var router: Node = auto_free(SCENE_ROUTER.new())
	router.configure(gs, host)
	add_child(router)
	gs.new_game()
	# The Garlic Keepers come with the Vampire's rescue.
	gs.data.set_flag(VampireRescue.ARRIVED_FLAG, true)
	router.start_game()
	router.go_to(WorldMap.CITADEL, WorldMap.CITADEL_ENTRY_SPAWN)
	return router.current_region()


## What Gus's moves cost together, in [param resource].
func _moves(resource: StringName) -> int:
	var catalog: UpgradeCatalog = load("res://src/data/upgrade_catalog.tres") as UpgradeCatalog
	var total: int = 0
	for def: UpgradeDef in catalog.for_merchant(&"gunsmith"):
		total += int(def.cost.get(resource, 0))
	return total


func test_one_clear_pays_for_the_whole_citadel_list_for_every_seed() -> void:
	var e: EconomyTuning = load("res://src/data/economy_tuning.tres") as EconomyTuning
	var needed: int = _moves(Wallet.COINS) + e.stall_2_price + e.stall_3_price \
		+ e.campfire_2_price + e.certificate_price + e.purse_price + e.pot_price
	assert_int(needed).is_equal(316)
	assert_int(needed).is_less_equal(e.purse_base)

	var sizes: Array[CoinRules.Size] = []
	var paying_clusters: int = 0
	for c: EncounterCluster in _citadel().clusters():
		if not c.is_patrol():
			paying_clusters += 1
		for enemy: Enemy in c.living_members():
			assert_bool(enemy.counts_for_loot).is_true()
			sizes.append(CoinRules.size_of(enemy.enemy_id,
				enemy.garlic == GarlicRules.Kind.CENSER))
	assert_int(sizes.size()).is_equal(91)
	assert_int(paying_clusters * GameState.BASE_MATERIAL_AMOUNT) \
		.is_greater_equal(_moves(Wallet.BRASS_SCRAP))

	var rules: CoinRules = e.apply_to_coins()
	var rng := RandomNumberGenerator.new()
	var lowest: int = 1 << 30
	var short: Array[int] = []
	for seed_value: int in SEEDS:
		rng.seed = seed_value
		var total: int = 0
		for size: CoinRules.Size in sizes:
			total += rules.roll(size, rng)
		lowest = mini(lowest, total)
		if total < needed:
			short.append(seed_value)
	prints("one clear pays at least", lowest, "brass; needed", needed)
	assert_array(short).override_failure_message("seeds that fall short: %s" % [short]).is_empty()
