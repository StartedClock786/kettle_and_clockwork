extends GdUnitTestSuite
## The carriage's travel menu under real actions: left/right turns the region
## page, up/down moves on it, and none of it moves the player.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")

var _dir: String


func before_test() -> void:
	_dir = create_temp_dir("carriage_input_%d" % Time.get_ticks_usec())


func after_test() -> void:
	for action: String in ["move_left", "move_right", "move_up", "move_down"]:
		Input.action_release(InputSetup.action("p1", action))
	SaveStoreTestHelper.remove_tree(_dir)


func _tap(action: String) -> void:
	Input.action_press(InputSetup.action("p1", action))
	for i: int in 3:
		await get_tree().physics_frame
	Input.action_release(InputSetup.action("p1", action))
	for i: int in 2:
		await get_tree().physics_frame


func test_left_and_right_turn_the_page_and_up_and_down_stay_on_it() -> void:
	var gs: Node = auto_free(GAME_STATE.new())
	gs.configure(SaveStore.new(_dir))
	add_child(gs)
	var host: Node2D = auto_free(Node2D.new())
	add_child(host)
	var router: Node = auto_free(SCENE_ROUTER.new())
	router.configure(gs, host)
	add_child(router)
	gs.new_game()
	router.start_game()
	router.go_to(WorldMap.LAB, WorldMap.LAB_START_SPAWN)
	gs.unlock_all_carriage_stops()
	var region: Region = router.current_region()
	var p: Player = region.player(1)
	region.carriage_stop(WorldMap.LAB_WEST_STOP).coachman().interact(p)
	var menu: CarriageMenu = p.modal as CarriageMenu
	var at: Vector2 = p.global_position
	assert_str(menu.page_heading()).is_equal("Lab")
	await _tap("move_right")
	assert_str(menu.page_heading()).is_equal("Gilded Citadel")
	assert_str(menu.selected_row().text).is_equal("The Keep")
	await _tap("move_down")
	assert_str(menu.selected_row().text).is_equal("The Outer Ward")
	await _tap("move_up")
	assert_str(menu.selected_row().text).is_equal("The Keep")
	await _tap("move_left")
	assert_str(menu.page_heading()).is_equal("Lab")
	assert_vector(p.global_position).is_equal(at)
	menu.close()
