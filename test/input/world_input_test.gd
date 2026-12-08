extends GdUnitTestSuite
## Slice 2 chunk 3 (plan sections 3 and 4.1): SceneRouter, spawn markers,
## gates, the Camp Hub and Test Field shells, Campfires (discover, Rest,
## Travel, ledger), the kettle spot, wipe back to the last rested
## Campfire, party HP carried across scene changes, and the saves on rest and
## scene change.
##
## Every test uses its own GameState on a temporary save directory and its
## own SceneRouter, which loads scenes under a host node, so the real
## autoloads, user:// and the gdUnit runner's scene are never touched.
##
## Input half: the tests here press real actions. The rest of this suite is
## in test/scene/world_test.gd; tools/test.sh dev leaves this folder out.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	_dir = create_temp_dir("world_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	_host = auto_free(Node2D.new())
	add_child(_host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, _host)
	add_child(_router)


func after_test() -> void:
	SaveStoreTestHelper.remove_tree(_dir)


func _start() -> Region:
	_gs.new_game()
	return _router.start_game()


func _region() -> Region:
	return _router.current_region()


func _p1() -> Player:
	return _region().player(1)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _open_menu(fire_id: StringName) -> CampfireMenu:
	var p: Player = _p1()
	var fire: Campfire = _region().campfire(fire_id)
	fire.interact(p)
	return p.modal as CampfireMenu


func test_the_menu_holds_the_player_still() -> void:
	_start()
	var menu: CampfireMenu = _open_menu(&"camp")
	var before: Vector2 = _p1().global_position
	Input.action_press(&"p1_move_right")
	await _frames(10)
	Input.action_release(&"p1_move_right")
	assert_vector(_p1().global_position).is_equal(before)
	menu.back()
	Input.action_press(&"p1_move_right")
	await _frames(10)
	Input.action_release(&"p1_move_right")
	assert_float(_p1().global_position.x).is_greater(before.x)
