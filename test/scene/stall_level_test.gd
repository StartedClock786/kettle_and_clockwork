extends GdUnitTestSuite
## Slice 4.5 chunk 2 (plan sections 2 and 4.2): the Gunsmith's stall levels.
## The stall's row and its price, the tier gate on Ricochet III and the Flare
## Round, what a locked row says, and that a move once owned is never locked
## again. Shop tests run the Camp Hub as gunsmith_test does.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const GUS: StringName = &"gunsmith"
const STALL: StringName = GunsmithShop.STALL_ROW
const R2: StringName = &"gs_ricochet_2"
const R3: StringName = &"gs_ricochet_3"
const HEAVY: StringName = &"gs_heavy_rounds"
const WIDE: StringName = &"gs_wide_volley"
const FLARE: StringName = &"gs_flare_round"
const FORMULA: StringName = &"lamplighters_formula"
const S := ShopRules.RowState

var _dir: String
var _gs: Node
var _router: Node


func before_test() -> void:
	Tuning.load_all()
	_dir = create_temp_dir("stall_level_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	var host: Node2D = auto_free(Node2D.new())
	add_child(host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, host)
	add_child(_router)
	_gs.new_game()
	_router.start_game()


func after_test() -> void:
	Tuning.load_all()
	SaveStoreTestHelper.remove_tree(_dir)


func _shop() -> GunsmithShop:
	var region: Region = _router.current_region()
	return region.gunsmith_stall().interact(region.player(1))


func _choose(shop: GunsmithShop, id: StringName) -> bool:
	assert_bool(shop.select_id(id)).override_failure_message(String(id)).is_true()
	return shop.choose()


## Everything but coins, in plenty.
func _rich() -> void:
	_gs.add_cores(20)
	_gs.add_material(Wallet.BRASS_SCRAP, 20)
	_gs.add_material(Wallet.WAX_SEAL, 5)


func _on_disk() -> SaveData:
	return SaveStore.new(_dir).read().data


# --- the stall's row ---

func test_the_stall_row_is_on_top_and_names_the_next_level_and_its_price() -> void:
	var shop: GunsmithShop = _shop()
	assert_array(shop.row_ids()).is_equal([STALL, R2, R3, HEAVY, WIDE])
	assert_str(shop.rows()[0]).starts_with("Stall level 2  [40 Brass]  can't afford")
	_gs.add_coins(40)
	assert_str(shop.rows()[0]).contains("available")
	_gs.raise_stall(GUS)
	assert_str(shop.rows()[0]).starts_with("Stall level 3  [60 Brass]  can't afford")
	_gs.raise_stall(GUS)
	assert_str(shop.rows()[0]).starts_with("Stall level 3  owned")


func test_buying_levels_spends_exactly_their_price_and_saves() -> void:
	_gs.add_coins(110)
	var shop: GunsmithShop = _shop()
	assert_bool(_choose(shop, STALL)).is_true()
	assert_int(_gs.wallet().coins).is_equal(70)
	assert_int(_on_disk().stall_level(GUS)).is_equal(2)
	assert_int(_on_disk().wallet.coins).is_equal(70)
	assert_bool(_choose(shop, STALL)).is_true()
	assert_int(_gs.wallet().coins).is_equal(10)
	assert_int(_on_disk().stall_level(GUS)).is_equal(3)


func test_one_brass_short_or_at_the_last_level_nothing_changes() -> void:
	_gs.add_coins(39)
	assert_bool(_gs.buy_stall_level(GUS)).is_false()
	assert_int(_gs.data.stall_level(GUS)).is_equal(1)
	assert_int(_gs.wallet().coins).is_equal(39)
	_gs.data.set_stall_level(GUS, 3)
	_gs.add_coins(300)
	assert_bool(_gs.buy_stall_level(GUS)).is_false()
	assert_int(_gs.stall_price(GUS)).is_equal(0)
	assert_int(_gs.wallet().coins).is_equal(339)


func test_the_prices_are_read_live_from_the_tuning() -> void:
	Tuning.economy.stall_2_price = 25
	_gs.add_coins(25)
	var shop: GunsmithShop = _shop()
	assert_str(shop.rows()[0]).contains("[25 Brass]").contains("available")
	assert_bool(_choose(shop, STALL)).is_true()
	assert_int(_gs.wallet().coins).is_equal(0)


## Chunk 8: a move's price moved on F1 counts at once, in a game under way.
func test_a_moves_price_moved_on_the_panel_is_what_gus_asks() -> void:
	_rich()
	_gs.add_coins(20)
	var shop: GunsmithShop = _shop()
	var panel: TuningPanel = auto_free(TuningPanel.new())
	add_child(panel)
	assert_bool(panel.set_value("upgrade/gs_ricochet_2/cost:coins", 21.0)).is_true()
	assert_str(shop.row_text(R2)).contains("21 Brass").contains("can't afford")
	assert_bool(_choose(shop, R2)).is_false()
	panel.set_value("upgrade/gs_ricochet_2/cost:coins", 5.0)
	assert_bool(_choose(shop, R2)).is_true()
	assert_int(_gs.wallet().coins).is_equal(15)


func test_an_open_shop_shows_a_level_raised_elsewhere_at_once() -> void:
	var shop: GunsmithShop = _shop()
	_gs.raise_stall(GUS)
	var shown: Label = shop._lines.get_child(0) as Label
	assert_str(shown.text).contains("Stall level 3")


func test_the_wallet_line_shows_brass_and_the_purse() -> void:
	_gs.add_coins(24)
	assert_str(_shop()._wallet.text).contains("Brass 24/350")


# --- the gate ---

func test_ricochet_iii_is_refused_at_level_1_and_sold_at_2() -> void:
	_rich()
	_gs.add_coins(100)
	var shop: GunsmithShop = _shop()
	assert_str(shop.row_text(R3)).contains("locked: needs Ricochet II, stall level 2")
	assert_bool(_choose(shop, R2)).is_true()
	assert_int(shop.row_state(R3)).is_equal(S.LOCKED)
	assert_str(shop.row_text(R3)).contains("locked: needs stall level 2")
	assert_bool(_choose(shop, R3)).is_false()
	assert_bool(_choose(shop, STALL)).is_true()
	assert_int(shop.row_state(R3)).is_equal(S.AVAILABLE)
	assert_bool(_choose(shop, R3)).is_true()
	assert_int(_gs.wallet().coins).is_equal(100 - 8 - 40 - 12)


func test_the_flare_round_is_refused_at_level_2_and_sold_at_3() -> void:
	_gs.own_all_gunsmith_upgrades()
	_gs.give_key_item(FORMULA)
	_gs.add_cores(3)
	_gs.add_material(Wallet.BRASS_SCRAP, 3)
	_gs.add_coins(80)
	assert_int(_gs.data.stall_level(GUS)).is_equal(2)
	var shop: GunsmithShop = _shop()
	assert_str(shop.row_text(FLARE)).contains("3 Cores, 3 Gear Scrap, 20 Brass") \
		.contains("locked: needs stall level 3")
	assert_bool(_choose(shop, FLARE)).is_false()
	assert_bool(_choose(shop, STALL)).is_true()
	assert_bool(_choose(shop, FLARE)).is_true()
	assert_int(_gs.wallet().cores).is_equal(0)
	assert_int(_gs.wallet().material(Wallet.BRASS_SCRAP)).is_equal(0)
	assert_int(_gs.wallet().coins).is_equal(0)


func test_a_move_short_only_of_coins_is_not_sold() -> void:
	_rich()
	_gs.add_coins(7)
	assert_int(_shop().row_state(R2)).is_equal(S.CANT_AFFORD)
	assert_bool(_gs.buy_upgrade(R2)).is_false()
	_gs.add_coins(1)
	assert_bool(_gs.buy_upgrade(R2)).is_true()


func test_an_owned_move_above_the_stall_level_still_works() -> void:
	var d := SaveData.new()
	d.upgrades_owned = [R2, R3, HEAVY, WIDE, FLARE]
	SaveStore.new(_dir).write(d)
	assert_bool(_gs.continue_game()).is_true()
	_gs.data.key_items.append(FORMULA)
	_router.start_game()
	assert_int(_gs.data.stall_level(GUS)).is_equal(1)
	var shop: GunsmithShop = _shop()
	for id: StringName in [R3, FLARE]:
		assert_int(shop.row_state(id)).override_failure_message(String(id)).is_equal(S.OWNED)
		assert_int(_gs.upgrades.missing_stall_level(id)).override_failure_message(String(id)).is_equal(0)
	var kit: GunslingerKit = _router.current_region().player(1).kits[1] as GunslingerKit
	assert_int(kit.resolver().int_value(UpgradeStats.MAX_BOUNCES)).is_equal(3)
	assert_int(kit.resolver().int_value(UpgradeStats.FLARE_ROUND)).is_equal(1)


func test_the_gate_survives_quit_and_continue() -> void:
	_rich()
	_gs.add_coins(60)
	assert_bool(_gs.buy_upgrade(R2)).is_true()
	_gs.save()
	assert_bool(_gs.continue_game()).is_true()
	assert_bool(_gs.buy_upgrade(R3)).is_false()
	assert_bool(_gs.buy_stall_level(GUS)).is_true()
	assert_bool(_gs.buy_upgrade(R3)).is_true()


# --- Light Tax, and the stall itself ---

func test_light_tax_starts_only_after_stall_level_2_sold_ricochet_iii() -> void:
	_rich()
	_gs.add_coins(76)  # plan section 4.3: what the quest needs, exactly
	for id: StringName in [R2, HEAVY, WIDE]:
		assert_bool(_gs.buy_upgrade(id)).is_true()
	assert_bool(_gs.buy_upgrade(R3)).is_false()
	assert_bool(_gs.can_start_quest(LightTax.QUEST)).is_false()
	assert_bool(_gs.buy_stall_level(GUS)).is_true()
	assert_bool(_gs.buy_upgrade(R3)).is_true()
	assert_bool(_gs.can_start_quest(LightTax.QUEST)).is_true()
	assert_int(_gs.wallet().coins).is_equal(0)


func test_the_stall_is_drawn_at_its_level_and_plain_when_empty() -> void:
	var stall: GunsmithStall = _router.current_region().gunsmith_stall()
	for level: int in [1, 2, 3]:
		_gs.data.set_stall_level(GUS, level)
		assert_int(stall.level()).is_equal(level)
	_gs.data.set_flag(SaveData.FLAG_GUNSMITH_RECRUITED, false)
	assert_int(stall.level()).is_equal(1)


func test_the_full_shop_with_the_flare_round_fits_the_screen() -> void:
	_gs.give_key_item(FORMULA)
	var shop: GunsmithShop = _shop()
	assert_int(shop.row_ids().size()).is_equal(6)
	await get_tree().process_frame
	var screen := Rect2(Vector2.ZERO, Vector2(960, 540)).grow(-20.0)
	assert_bool(screen.encloses(shop.get_global_rect())).override_failure_message(
		"shop %s" % shop.get_global_rect()).is_true()
