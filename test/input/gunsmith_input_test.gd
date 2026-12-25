extends GdUnitTestSuite
## Slice 2 chunk 9 (plan section 4.6): the Gunsmith stall and shop in the
## Camp Hub, the purchase flow, and the Gunslinger kit and Projectile reading
## max bounces, shot damage, volley count and volley fan through the
## StatResolver.
##
## Shop tests run the Camp Hub through their own SceneRouter and GameState on
## a temporary save directory (as world_test does). Kit tests use a bare rig,
## as gunslinger_kit_test does, with an injected UpgradeState.
##
## Input half: the tests here press real actions. The rest of this suite is
## in test/scene/gunsmith_test.gd; tools/test.sh dev leaves this folder out.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")

const R2: StringName = &"gs_ricochet_2"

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


## Cores, Gear Scrap and Wax Seals, with coins to spare: each move's coin
## price has its own tests in stall_level_test.gd.
func _give(cores: int, brass: int, wax: int, coins: int = 100) -> void:
	_gs.add_coins(coins)
	_gs.add_cores(cores)
	_gs.add_material(Wallet.BRASS_SCRAP, brass)
	_gs.add_material(Wallet.WAX_SEAL, wax)


func _on_disk() -> SaveData:
	return SaveStore.new(_dir).read().data


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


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
