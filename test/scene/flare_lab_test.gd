extends GdUnitTestSuite
## Slice 4 chunk 5 (plan sections 4.6, 4.7 and 4.11) in the real Camp Hub
## and Lab: Gus's shelf with the Lamplighter's Formula, the Flare Round
## bought and fired from the kit, the Lab's alley brazier and its flare spot,
## the Lab's lamp row, the three stand-in hero spots, and the F1 buttons.
##
## Tests of 0.2 s or more (16 Dec 2026 timing) are in test/slow/flare_lab_slow_test.gd;
## tools/test.sh dev leaves that folder out.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const DT: float = 1.0 / 60.0

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	_dir = create_temp_dir("flare_lab_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	_host = auto_free(Node2D.new())
	add_child(_host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, _host)
	add_child(_router)


func after_test() -> void:
	Tuning.load_all()
	SaveStoreTestHelper.remove_tree(_dir)


func _region() -> Region:
	return _router.current_region()


func _camp() -> Region:
	_gs.new_game()
	return _router.start_game()


func _lab() -> Region:
	_gs.new_game()
	_router.start_game()
	_router.go_to(WorldMap.LAB, WorldMap.LAB_START_SPAWN)
	return _region()


func _panel() -> TuningPanel:
	return _region().get_node("TuningPanel") as TuningPanel


func _p1() -> Player:
	return _region().player(1)


func _own_flare() -> void:
	_gs.data.upgrades_owned.append(&"gs_flare_round")


func _burst_at(at: Vector2) -> FlareBurst:
	var b := FlareBurst.new()
	b.source = _p1()
	b.auto_step = false
	_region().add_child(b)
	b.global_position = at
	b.explode()
	return b


func _node(path: String) -> Node:
	return _region().get_node(path)


# --- Gus's shelf ---

func test_the_flare_round_is_on_gus_shelf_only_with_the_formula_and_four_upgrades() -> void:
	_camp()
	var stall: GunsmithStall = _region().gunsmith_stall()
	var shop: GunsmithShop = stall.interact(_p1())
	assert_array(shop.ids()).not_contains([&"gs_flare_round"])
	shop.close()
	assert_int(_panel().buy_all_gunsmith()).is_equal(4)
	shop = stall.interact(_p1())
	assert_array(shop.ids()).not_contains([&"gs_flare_round"])
	shop.close()
	assert_bool(_panel().give_formula()).is_true()
	assert_bool(_panel().give_formula()).is_false()
	shop = stall.interact(_p1())
	assert_array(shop.ids()).contains([&"gs_flare_round"])
	# Three Cores, three Gear Scrap and 20 brass buy it, off a level 3 stall.
	_gs.raise_stall(&"gunsmith")
	_gs.add_cores(3)
	_gs.add_material(Wallet.BRASS_SCRAP, 3)
	_gs.add_coins(20)
	assert_bool(shop.select_id(&"gs_flare_round")).is_true()
	assert_bool(shop.choose()).is_true()
	assert_bool(_gs.data.upgrades_owned.has(&"gs_flare_round")).is_true()
	assert_int(_gs.wallet().cores).is_equal(0)
	assert_bool(SaveStore.new(_dir).read().data.upgrades_owned.has(&"gs_flare_round")).is_true()
	shop.close()


func test_f1_buttons_exist() -> void:
	_camp()
	assert_str(_panel().give_formula_button.text).is_equal("Give Lamplighter's Formula")
	assert_str(_panel().buy_gunsmith_button.text).is_equal("Buy all Gunsmith upgrades")
	assert_bool(_gs.has_key_item(GameState.LAMPLIGHTERS_FORMULA)).is_false()
	_panel().give_formula()
	assert_bool(SaveStore.new(_dir).read().data.key_items.has(&"lamplighters_formula")).is_true()
	assert_int(_panel().buy_all_gunsmith()).is_equal(4)
	assert_int(_panel().buy_all_gunsmith()).is_equal(0)
	assert_bool(_gs.data.upgrades_owned.has(&"gs_flare_round")).is_false()
