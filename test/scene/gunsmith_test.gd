extends GdUnitTestSuite
## Slice 2 chunk 9 (plan section 4.6): the Gunsmith stall and shop in the
## Camp Hub, the purchase flow, and the Gunslinger kit and Projectile reading
## max bounces, shot damage, volley count and volley fan through the
## StatResolver.
##
## Shop tests run the Camp Hub through their own SceneRouter and GameState on
## a temporary save directory (as world_test does). Kit tests use a bare rig,
## as gunslinger_kit_test does, with an injected UpgradeState.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const DT: float = 1.0 / 60.0
const RIG: String = "res://scenes/player_rig.tscn"
const WALKER: String = "res://scenes/walker.tscn"
const ORIGIN: Vector2 = Vector2(400, 400)
const WALKER_HP: float = 40.0

const R2: StringName = &"gs_ricochet_2"
const R3: StringName = &"gs_ricochet_3"
const HEAVY: StringName = &"gs_heavy_rounds"
const WIDE: StringName = &"gs_wide_volley"

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	_dir = create_temp_dir("gunsmith_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	_host = auto_free(Node2D.new())
	add_child(_host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, _host)
	add_child(_router)


func after_test() -> void:
	Input.action_release("p1_interact")
	Tuning.load_all()
	SaveStoreTestHelper.remove_tree(_dir)


# --- helpers ---

func _camp() -> Region:
	_gs.new_game()
	return _router.start_game()


func _p1() -> Player:
	return _router.current_region().player(1)


func _stall() -> GunsmithStall:
	return _router.current_region().gunsmith_stall()


func _shop() -> GunsmithShop:
	return _stall().interact(_p1())


func _give(cores: int, brass: int, wax: int) -> void:
	_gs.add_cores(cores)
	_gs.add_material(Wallet.BRASS_SCRAP, brass)
	_gs.add_material(Wallet.WAX_SEAL, wax)


func _on_disk() -> SaveData:
	return SaveStore.new(_dir).read().data


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


# --- stall and shop ---

func test_the_camp_hub_has_a_gunsmith_stall_and_the_field_has_none() -> void:
	_camp()
	assert_object(_stall()).is_not_null()
	assert_bool(_stall().is_in_group(&"interactables")).is_true()
	_router.go_to(&"test_field", &"field_fire")
	assert_object(_router.current_region().gunsmith_stall()).is_null()


func test_stall_stands_clear_of_the_campfire_and_kettle_interact_spots() -> void:
	var camp: Region = _camp()
	var at: Vector2 = _stall().global_position
	assert_float(at.distance_to(camp.campfire(&"camp").global_position)).is_greater(120.0)
	for node: Node in camp.get_children():
		if node is KettleSpot:
			assert_float(at.distance_to((node as KettleSpot).global_position)).is_greater(120.0)


func test_interact_opens_the_shop_in_that_players_hud_and_holds_the_player() -> void:
	_camp()
	var shop: GunsmithShop = _shop()
	assert_object(shop).is_not_null()
	assert_bool(shop.is_open()).is_true()
	assert_object(_p1().modal).is_same(shop)
	assert_object(shop.get_parent()).is_same(_p1().get_node(^"HUD"))


func test_shop_lists_the_four_gunsmith_upgrades_in_catalog_order() -> void:
	_camp()
	assert_array(_shop().ids()).is_equal([R2, R3, HEAVY, WIDE])


func test_rows_show_name_cost_state_and_effect() -> void:
	_camp()
	var rows: Array[String] = _shop().rows()
	assert_str(rows[0]).contains("Ricochet II").contains("1 Core, 2 Brass Scrap") \
		.contains("can't afford").contains("Bullets bounce twice.")
	assert_str(rows[1]).contains("Ricochet III").contains("locked: needs Ricochet II")
	assert_str(rows[3]).contains("Wide Volley").contains("1 Core, 1 Wax Seal")


func test_row_states_follow_wallet_and_ownership() -> void:
	_camp()
	var shop: GunsmithShop = _shop()
	_give(1, 2, 0)
	assert_int(shop.row_state(R2)).is_equal(ShopRules.RowState.AVAILABLE)
	assert_int(shop.row_state(R3)).is_equal(ShopRules.RowState.LOCKED)
	assert_int(shop.row_state(HEAVY)).is_equal(ShopRules.RowState.AVAILABLE)
	assert_int(shop.row_state(WIDE)).is_equal(ShopRules.RowState.CANT_AFFORD)
	shop.select_id(R2)
	assert_bool(shop.choose()).is_true()
	assert_int(shop.row_state(R2)).is_equal(ShopRules.RowState.OWNED)
	assert_int(shop.row_state(R3)).is_equal(ShopRules.RowState.CANT_AFFORD)
	assert_int(shop.row_state(HEAVY)).is_equal(ShopRules.RowState.CANT_AFFORD)
	assert_str(shop.rows()[0]).contains("owned")


func test_buying_spends_exactly_the_cost_and_saves() -> void:
	_camp()
	_give(3, 5, 2)
	_gs.add_shards(7)
	var shop: GunsmithShop = _shop()
	shop.select_id(R2)
	assert_bool(shop.choose()).is_true()
	var w: Wallet = _gs.wallet()
	assert_int(w.cores).is_equal(2)
	assert_int(w.material(Wallet.BRASS_SCRAP)).is_equal(3)
	assert_int(w.material(Wallet.WAX_SEAL)).is_equal(2)
	assert_int(w.shards).is_equal(7)
	var disk: SaveData = _on_disk()
	assert_array(disk.upgrades_owned).is_equal([R2])
	assert_int(disk.wallet.cores).is_equal(2)
	assert_int(disk.wallet.material(Wallet.BRASS_SCRAP)).is_equal(3)


func test_buying_applies_at_once_to_the_gunslinger_in_camp() -> void:
	_camp()
	var kit: GunslingerKit = _p1().kits[1] as GunslingerKit
	assert_int(kit.resolver().int_value(UpgradeStats.MAX_BOUNCES)).is_equal(1)
	_give(2, 4, 0)
	var shop: GunsmithShop = _shop()
	shop.select_id(R2)
	shop.choose()
	assert_int(kit.resolver().int_value(UpgradeStats.MAX_BOUNCES)).is_equal(2)
	shop.select_id(HEAVY)
	shop.choose()
	assert_float(kit.resolver().value(UpgradeStats.SHOT_DAMAGE)).is_equal_approx(12.0, 0.0001)


func test_buying_flashes_the_buyers_wallet() -> void:
	_camp()
	_give(1, 2, 0)
	var shop: GunsmithShop = _shop()
	assert_bool(_p1().wallet_flash.is_showing()).is_false()
	shop.select_id(R2)
	shop.choose()
	assert_bool(_p1().wallet_flash.is_showing()).is_true()


@warning_ignore("unused_parameter")
func test_cannot_buy_what_is_not_available(case: String, test_parameters := [
		["cant_afford"], ["locked"], ["owned"]]) -> void:
	_camp()
	var shop: GunsmithShop = _shop()
	var target: StringName = R2
	match case:
		"cant_afford":
			_give(1, 1, 0)
		"locked":
			_give(5, 9, 0)
			target = R3
		"owned":
			_give(5, 9, 0)
			shop.select_id(R2)
			shop.choose()
	var before: Dictionary = {
		"cores": _gs.wallet().cores, "brass": _gs.wallet().material(Wallet.BRASS_SCRAP)}
	var owned_before: int = _gs.upgrades.owned.size()
	shop.select_id(target)
	assert_bool(shop.choose()).is_false()
	assert_int(_gs.wallet().cores).is_equal(before["cores"])
	assert_int(_gs.wallet().material(Wallet.BRASS_SCRAP)).is_equal(before["brass"])
	assert_int(_gs.upgrades.owned.size()).is_equal(owned_before)


func test_purchases_survive_continue() -> void:
	_camp()
	_give(1, 2, 0)
	var shop: GunsmithShop = _shop()
	shop.select_id(R2)
	shop.choose()
	var gs2: Node = auto_free(GAME_STATE.new())
	gs2.configure(SaveStore.new(_dir))
	add_child(gs2)
	assert_bool(gs2.continue_game()).is_true()
	assert_bool(gs2.upgrades.is_owned(R2)).is_true()
	assert_int(gs2.wallet().cores).is_equal(0)


func test_move_wraps_and_back_closes() -> void:
	_camp()
	var shop: GunsmithShop = _shop()
	assert_int(shop.selected).is_equal(0)
	shop.move(-1)
	assert_int(shop.selected).is_equal(3)
	shop.move(1)
	assert_int(shop.selected).is_equal(0)
	shop.back()
	assert_bool(_p1().has_modal()).is_false()


func test_an_empty_stall_opens_no_shop() -> void:
	_camp()
	_gs.data.set_flag(SaveData.FLAG_GUNSMITH_RECRUITED, false)
	assert_bool(_stall().is_open()).is_false()
	assert_object(_stall().interact(_p1())).is_null()
	assert_bool(_p1().has_modal()).is_false()


func test_the_press_that_opens_the_shop_never_buys() -> void:
	_camp()
	_give(1, 2, 0)
	Input.action_press("p1_interact")
	var shop: GunsmithShop = _shop()
	# Same frame: the opening press is still "just pressed".
	shop.handle_input("p1")
	assert_bool(_gs.upgrades.is_owned(R2)).is_false()
	Input.action_release("p1_interact")
	shop.handle_input("p1")
	Input.action_press("p1_interact")
	shop.handle_input("p1")
	assert_bool(_gs.upgrades.is_owned(R2)).is_true()


func test_buys_with_simulated_interact_presses() -> void:
	_camp()
	_give(1, 2, 0)
	var p: Player = _p1()
	p.global_position = _stall().global_position + Vector2(0, 30)
	await _frames(3)
	# First press opens the shop; it must not also buy.
	Input.action_press("p1_interact")
	await _frames(3)
	Input.action_release("p1_interact")
	await _frames(2)
	var shop: GunsmithShop = p.modal as GunsmithShop
	assert_object(shop).is_not_null()
	assert_bool(_gs.upgrades.is_owned(R2)).is_false()
	assert_str(String(shop.selected_id())).is_equal(String(R2))
	# Second press buys the selected row (Ricochet II).
	Input.action_press("p1_interact")
	await _frames(3)
	Input.action_release("p1_interact")
	await _frames(2)
	assert_bool(_gs.upgrades.is_owned(R2)).is_true()
	assert_int(_gs.wallet().cores).is_equal(0)
	assert_array(_on_disk().upgrades_owned).is_equal([R2])
	# Dash closes.
	Input.action_press("p1_dash")
	await _frames(2)
	Input.action_release("p1_dash")
	await _frames(1)
	assert_bool(p.has_modal()).is_false()


# --- kit: upgrades in the field (bare rig, injected upgrades) ---

func _rig(owned: Array[StringName]) -> Player:
	var p: Player = scene_runner(RIG).scene() as Player
	p.set_physics_process(false)
	p.global_position = ORIGIN
	p.step(DT, Vector2.ZERO, Vector2.ZERO, false, true)  # Quick-Swap
	var u := UpgradeState.new(Tuning.upgrades.to_specs())
	u.owned.append_array(owned)
	(p.kits[1] as GunslingerKit).upgrades = u
	return p


func _walker(offset: Vector2) -> Walker:
	var w: Walker = auto_free(load(WALKER).instantiate()) as Walker
	add_child(w)
	w.set_physics_process(false)
	w.global_position = ORIGIN + offset
	return w


func _drive(p: Player, ticks: int, attack: bool = false, skill: bool = false) -> void:
	for i: int in ticks:
		p.step(DT, Vector2.ZERO, Vector2.ZERO, false, false, attack, skill)
		await get_tree().physics_frame


func _shots(p: Player) -> Array:
	var got: Array = []
	(p.kits[1] as GunslingerKit).shot_fired.connect(func(b: Projectile) -> void: got.append(b))
	return got


## Fires one shot down a column of five Walkers 100 px apart; returns the
## bounce count.
func _bounces_down_a_column(p: Player) -> int:
	for i: int in 5:
		_walker(Vector2(120, 100 * i))
	var shots: Array = _shots(p)
	await _drive(p, 1, true)
	var got: Array = []
	(shots[0] as Projectile).bounced.connect(func(t: Node2D, _d: float) -> void: got.append(t))
	await _drive(p, 70)
	return got.size()


@warning_ignore("unused_parameter")
func test_bullet_bounces_by_ricochet_level(owned: Array, expected: int, test_parameters := [
		[[], 1], [["gs_ricochet_2"], 2], [["gs_ricochet_2", "gs_ricochet_3"], 3]]) -> void:
	var ids: Array[StringName] = []
	for id: Variant in owned:
		ids.append(StringName(id))
	var p: Player = _rig(ids)
	assert_int(await _bounces_down_a_column(p)).is_equal(expected)


func test_heavier_rounds_shot_deals_12() -> void:
	var p: Player = _rig([HEAVY])
	var w: Walker = _walker(Vector2(120, 0))
	var shots: Array = _shots(p)
	await _drive(p, 1, true)
	assert_float((shots[0] as Projectile).damage).is_equal_approx(12.0, 0.0001)
	await _drive(p, 40)
	assert_float(w.health.current).is_equal_approx(WALKER_HP - 12.0, 0.0001)


func test_heavier_rounds_does_not_change_the_volley_damage() -> void:
	var p: Player = _rig([HEAVY])
	var shots: Array = _shots(p)
	await _drive(p, 1, false, true)
	for b: Variant in shots:
		assert_float((b as Projectile).damage).is_equal(8.0)
	await _drive(p, 70)


func test_wide_volley_fires_7_bullets_across_80_degrees() -> void:
	var p: Player = _rig([WIDE])
	var shots: Array = _shots(p)
	await _drive(p, 1, false, true)
	assert_int(shots.size()).is_equal(7)
	var first: float = rad_to_deg((shots[0] as Projectile).flight.direction.angle())
	var last: float = rad_to_deg((shots[6] as Projectile).flight.direction.angle())
	assert_float(first).is_equal_approx(-40.0, 0.001)
	assert_float(last).is_equal_approx(40.0, 0.001)
	await _drive(p, 70)


func test_volley_bullets_also_use_the_upgraded_bounces() -> void:
	var p: Player = _rig([R2])
	var shots: Array = _shots(p)
	await _drive(p, 1, false, true)
	for b: Variant in shots:
		assert_int((b as Projectile).chain.max_bounces).is_equal(2)
	await _drive(p, 70)


func test_f1_base_edits_still_apply_under_owned_upgrades() -> void:
	var p: Player = _rig([R2, HEAVY, WIDE])
	Tuning.globals.max_bounces = 2
	Tuning.hero(&"gunslinger").attack_damage = 20.0
	Tuning.hero(&"gunslinger").fan_count = 3
	Tuning.hero(&"gunslinger").fan_spread_deg = 40.0
	var shots: Array = _shots(p)
	await _drive(p, 1, true)
	var shot: Projectile = shots[0] as Projectile
	assert_float(shot.damage).is_equal_approx(24.0, 0.0001)
	assert_int(shot.chain.max_bounces).is_equal(3)
	await _drive(p, 1, false, true)
	assert_int(shots.size()).is_equal(1 + 5)
	assert_float(rad_to_deg((shots[1] as Projectile).flight.direction.angle())) \
		.is_equal_approx(-30.0, 0.001)
	await _drive(p, 70)


func test_without_upgrades_the_slice1_values_hold() -> void:
	var p: Player = _rig([])
	var shots: Array = _shots(p)
	await _drive(p, 1, true)
	assert_float((shots[0] as Projectile).damage).is_equal(10.0)
	assert_int((shots[0] as Projectile).chain.max_bounces).is_equal(1)
	await _drive(p, 70)


func test_kit_with_no_region_reads_the_game_state_autoload() -> void:
	var p: Player = scene_runner(RIG).scene() as Player
	var kit: GunslingerKit = p.kits[1] as GunslingerKit
	assert_object(kit.owned_upgrades()).is_same(GameState.upgrades)


func test_projectile_launch_without_override_uses_globals() -> void:
	var b: Projectile = auto_free(Projectile.new())
	var g: GlobalTuning = Tuning.globals
	g.max_bounces = 2
	b.launch(Vector2.ZERO, Vector2.RIGHT, 420.0, 360.0, 10.0, null, &"gunslinger", g)
	assert_int(b.chain.max_bounces).is_equal(2)
	var c: Projectile = auto_free(Projectile.new())
	c.launch(Vector2.ZERO, Vector2.RIGHT, 420.0, 360.0, 10.0, null, &"gunslinger", g, 0)
	assert_int(c.chain.max_bounces).is_equal(0)
