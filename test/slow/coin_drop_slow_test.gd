extends GdUnitTestSuite
## Slice 4.5 chunk 1 (plan section 4.1): counted kills drop Brass Coins.
## Ranges and odds per enemy through the real death path, the same at every
## kill number; the purse's limit; who drops none; the other drops untouched;
## the sweeps.
##
## Set up like loot_test.gd: an own GameState, router, loot values and seeds;
## time is driven through [method LootDirector.step].

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const WALKER: PackedScene = preload("res://scenes/walker.tscn")
const K := PickupRules.Kind
const S := CoinRules.Size
const TICK: float = 1.0 / 60.0
const FAR := Vector2(1500, 640)

var _dir: String
var _gs: Node
var _router: Node
var _loot: LootTuning
var _economy: EconomyTuning


func before_test() -> void:
	_dir = create_temp_dir("coins_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	_seed(4242, 99)
	add_child(_gs)
	var host: Node2D = auto_free(Node2D.new())
	add_child(host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, host)
	add_child(_router)
	_loot = (load("res://src/data/loot_tuning.tres") as LootTuning).duplicate()
	_economy = (load("res://src/data/economy_tuning.tres") as EconomyTuning).duplicate()


func after_test() -> void:
	SaveStoreTestHelper.remove_tree(_dir)


# --- helpers ---

func _seed(loot_seed: int, coin_seed: int) -> void:
	var a := RandomNumberGenerator.new()
	a.seed = loot_seed
	_gs.set_rng(a)
	var b := RandomNumberGenerator.new()
	b.seed = coin_seed
	_gs.set_coin_rng(b)


func _field(players: int = 1) -> void:
	_gs.player_count = players
	_gs.new_game()
	_router.start_game()
	_router.go_to(WorldMap.TEST_FIELD, &"field_fire")
	_director().loot = _loot
	_director().economy = _economy
	_director().auto_step = false


func _region() -> Region:
	return _router.current_region()


func _director() -> LootDirector:
	return _region().loot_director()


func _p(index: int = 1) -> Player:
	return _region().player(index)


func _coins() -> int:
	return _gs.wallet().coins


func _on_disk() -> int:
	return SaveStore.new(_dir).read().data.wallet.coins


func _advance(seconds: float) -> void:
	for i: int in ceili(seconds / TICK):
		_director().step(TICK)


## Kills a fresh enemy of [param scene]; returns what it dropped and clears
## the ground.
func _kill(scene: PackedScene = WALKER, setup: Callable = Callable()) -> Array[Pickup]:
	var e: Enemy = scene.instantiate() as Enemy
	if setup.is_valid():
		setup.call(e)
	_region().add_child(e)
	e.global_position = FAR
	e.health.damage(e.health.current)
	e.call(&"_die")
	var out: Array[Pickup] = _director().pickups()
	for p: Pickup in out:
		p.remove()
	e.queue_free()
	return out


func _coin_amount(pickups: Array[Pickup]) -> int:
	var found: Array[int] = []
	for p: Pickup in pickups:
		if p.kind == K.COIN:
			found.append(p.amount)
	assert_int(found.size()).is_less_equal(1)
	return 0 if found.is_empty() else found[0]


## Coins at [param at], at the end of their hop.
func _drop(amount: int, at: Vector2) -> Pickup:
	var c: Pickup = _director().spawn_coins(amount, at)
	c.step(c.rules.hop_time - 0.001)
	return c


# --- what a kill pays ---

@warning_ignore("unused_parameter")
func test_each_enemy_pays_its_range_and_nothing_a_quarter_of_the_time(
		scene: String, low: int, high: int, test_parameters := [
		["walker", 4, 7], ["flyer", 4, 7], ["digger", 4, 7],
		["shielded", 5, 10], ["shooter", 5, 10], ["garlic_censer_monk", 5, 10],
		["heavy", 6, 12]]) -> void:
	_field()
	var packed: PackedScene = load("res://scenes/%s.tscn" % scene)
	var seen: Dictionary = {}
	var none: int = 0
	for i: int in 400:
		var amount: int = _coin_amount(_kill(packed))
		if amount == 0:
			none += 1
		else:
			seen[amount] = true
	var got: Array = seen.keys()
	got.sort()
	assert_array(got).is_equal(range(low, high + 1))
	# 100 expected; four standard deviations either way.
	assert_int(none).is_between(65, 135)


func test_a_walker_under_a_garlic_ring_pays_the_small_amount() -> void:
	_field()
	_economy.coin_none_chance = 0.0
	_economy.coin_small_min = 1
	_economy.coin_small_max = 1
	assert_int(_coin_amount(_kill(WALKER, func(e: Enemy) -> void:
		e.garlic = GarlicRules.Kind.RING))).is_equal(1)


func test_the_odds_are_the_same_at_every_kill_number() -> void:
	_field()
	var runs: Array = []
	for before: int in [0, 99, 100, 499]:
		_seed(1, 5)
		var amounts: Array[int] = []
		for i: int in 40:
			_gs.region(WorldMap.TEST_FIELD).kill_count = before
			amounts.append(_coin_amount(_kill()))
		runs.append(amounts)
	assert_array(runs[0]).contains([0])
	assert_int((runs[0] as Array).max()).is_greater(0)
	for i: int in [1, 2, 3]:
		assert_array(runs[i]).is_equal(runs[0])


func test_a_kill_that_rolls_nothing_spawns_no_coin() -> void:
	_field()
	_economy.coin_none_chance = 1.0
	for i: int in 20:
		assert_int(_kill().filter(func(p: Pickup) -> bool: return p.kind == K.COIN).size()) \
			.is_equal(0)


func test_quest_and_uncounted_enemies_drop_no_coins() -> void:
	_field()
	_economy.coin_none_chance = 0.0
	for i: int in 10:
		assert_array(_kill(WALKER, func(e: Enemy) -> void: e.quest_enemy = true)).is_empty()
		assert_array(_kill(WALKER, func(e: Enemy) -> void: e.counts_for_loot = false)).is_empty()


func test_the_loot_runner_drops_no_coins() -> void:
	_field()
	_economy.coin_none_chance = 0.0
	var runner: LootRunner = _region().loot_runner()
	assert_object(runner).is_not_null()
	runner.last_hit_source = _p()
	runner.health.damage(runner.health.current)
	runner.call(&"_die")
	assert_int(_coin_amount(_director().pickups())).is_equal(0)


@warning_ignore("unused_parameter")
func test_bosses_and_mini_bosses_drop_no_coins(scene: String, quest: bool, test_parameters := [
		["tax_collector", false], ["sir_brassbottom", false], ["ame1", false],
		# These three only ever spawn marked as quest enemies.
		["lamp_warden", true], ["tithe_twin", true], ["brother_pungent", true]]) -> void:
	_field()
	_economy.coin_none_chance = 0.0
	var e: Enemy = auto_free((load("res://scenes/%s.tscn" % scene) as PackedScene).instantiate())
	e.quest_enemy = quest
	_region().add_child(e)
	_director().call(&"_on_enemy_died", e)
	assert_int(_gs.region(WorldMap.TEST_FIELD).kill_count).is_equal(0)
	assert_int(_coin_amount(_director().pickups())).is_equal(0)


func test_coins_never_shift_the_other_drops() -> void:
	_field()
	_loot.material_chance = 0.3
	var state: RegionState = _gs.region(WorldMap.TEST_FIELD)
	var runs: Array = []
	for none_chance: float in [1.0, 0.0]:
		_economy.coin_none_chance = none_chance
		_seed(77, 5)
		state.kill_count = 0
		state.shards_dropped = 0
		var kinds: Array = []
		for i: int in 130:  # past the cap: poop rolls too
			for p: Pickup in _kill():
				if p.kind != K.COIN:
					kinds.append(p.kind)
		runs.append(kinds)
	assert_array(runs[0]).contains([K.SHARD, K.HEALTH, K.POOP, K.BRASS_SCRAP])
	assert_array(runs[1]).is_equal(runs[0])


# --- collecting and the purse ---

func test_coins_fly_in_and_flash_the_wallet() -> void:
	_field()
	var c: Pickup = _drop(6, _p().global_position + Vector2(50, 0))
	_advance(0.5)
	assert_bool(c.done).is_true()
	assert_int(_coins()).is_equal(6)
	assert_str(_p().wallet_flash.text()).contains("Brass 6").not_contains("PURSE FULL")


## The counter sat 162 px left of the screen from Slice 2 until this chunk.
func test_the_wallet_flash_is_on_the_screen_in_its_right_corner() -> void:
	_field()
	var screen: Rect2 = _p().get_viewport().get_visible_rect()
	var shown: Rect2 = _p().wallet_flash.get_global_rect()
	assert_bool(screen.encloses(shown)).override_failure_message(str(shown)).is_true()
	assert_float(shown.end.x).is_equal(screen.end.x - WalletFlash.MARGIN.x)


func test_the_purse_takes_the_part_that_fits_and_leaves_the_rest() -> void:
	_field()
	_gs.add_coins(346)
	var c: Pickup = _drop(7, _p().global_position + Vector2(10, 0))
	_advance(0.2)
	assert_int(_coins()).is_equal(350)
	assert_bool(c.done).is_false()
	assert_int(c.amount).is_equal(3)
	assert_str(_p().wallet_flash.text()).contains("Brass 350").contains("PURSE FULL")
	# Room again: the rest comes along.
	_gs.wallet().spend({&"coins": 100})
	_advance(0.2)
	assert_bool(c.done).is_true()
	assert_int(_coins()).is_equal(253)


func test_an_exact_fit_is_no_full_purse() -> void:
	_field()
	_gs.add_coins(343)
	var c: Pickup = _drop(7, _p().global_position + Vector2(10, 0))
	_advance(0.2)
	assert_bool(c.done).is_true()
	assert_int(_coins()).is_equal(350)
	assert_str(_p().wallet_flash.text()).not_contains("PURSE FULL")


func test_a_full_purse_pulls_nothing_and_says_so_once_per_visit() -> void:
	_field()
	_gs.add_coins(350)
	var at: Vector2 = _p().global_position + Vector2(50, 0)
	var c: Pickup = _drop(5, at)
	var told: Array[int] = [0]
	c.refused.connect(func(_c: Pickup, _who: Player) -> void: told[0] += 1)
	_advance(1.0)
	assert_vector(c.global_position).is_equal(at)
	assert_bool(_p().wallet_flash.is_showing()).is_false()
	_p().global_position = at
	_advance(1.0)
	assert_int(told[0]).is_equal(1)
	assert_str(_p().wallet_flash.text()).contains("PURSE FULL")
	_p().global_position = at + Vector2(100, 0)
	_advance(0.1)
	_p().global_position = at
	_advance(0.1)
	assert_int(told[0]).is_equal(2)
	assert_int(c.amount).is_equal(5)
	assert_int(_coins()).is_equal(350)


func test_only_the_player_on_the_coins_sees_purse_full() -> void:
	_field(2)
	_gs.add_coins(350)
	_p(2).global_position = _p(1).global_position + Vector2(0, 300)
	_drop(5, _p(2).global_position)
	_advance(0.1)
	assert_str(_p(2).wallet_flash.text()).contains("PURSE FULL")
	assert_bool(_p(1).wallet_flash.is_showing()).is_false()


# --- sweeps ---

func test_rest_wipe_leaving_and_quitting_sweep_coins_and_save_them() -> void:
	var ways: Dictionary = {
		"rest": func() -> void: _region().campfire(&"field").rest(_p()),
		"wipe": func() -> void:
			_p().take_damage(99999.0)
			_p().party.tick(1.0)
			_p().take_damage(99999.0),
		"leaving": func() -> void: _router.go_to(WorldMap.CAMP, &"east_entry"),
		"quitting": func() -> void: _region().propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST),
	}
	for way: String in ways:
		_field()
		_drop(6, Vector2(2000, 300))
		_drop(9, Vector2(2100, 300))
		(ways[way] as Callable).call()
		await get_tree().process_frame
		await get_tree().physics_frame
		assert_int(_coins()).override_failure_message(way).is_equal(15)
		assert_int(_on_disk()).override_failure_message(way + " on disk").is_equal(15)


func test_a_sweep_past_the_limit_fills_the_purse_and_clears_the_ground() -> void:
	_field()
	_gs.add_coins(345)
	_drop(9, Vector2(2000, 300))
	_drop(9, Vector2(2100, 300))
	assert_bool(_director().sweep()).is_true()
	assert_int(_coins()).is_equal(350)
	assert_array(_director().pickups()).is_empty()
	assert_str(_p().wallet_flash.text()).contains("PURSE FULL")
	# Nothing fits: the ground is cleared, the wallet has not changed.
	_drop(9, Vector2(2000, 300))
	assert_bool(_director().sweep()).is_false()
	assert_array(_director().pickups()).is_empty()
