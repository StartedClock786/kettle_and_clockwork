extends GdUnitTestSuite
## Slice 4.5 chunk 4: the tonic action drinks from the player's own save, once
## per press, and one player's key never drinks for the other.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")

var _dir: String
var _gs: Node
var _region: Region


func before_test() -> void:
	Tuning.load_all()
	_dir = create_temp_dir("tonic_input_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	var host: Node2D = auto_free(Node2D.new())
	add_child(host)
	var router: Node = auto_free(SCENE_ROUTER.new())
	router.configure(_gs, host)
	add_child(router)
	_gs.player_count = 2
	_gs.new_game()
	_gs.data.tonics = 3
	_region = router.start_game()


func after_test() -> void:
	Input.action_release("p1_tonic")
	Tuning.load_all()
	SaveStoreTestHelper.remove_tree(_dir)


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func test_the_key_drinks_once_per_press_for_its_own_player() -> void:
	await _frames(2)
	for i: int in [1, 2]:
		_region.player(i).party.active_slot().health.current = 10.0
	Input.action_press("p1_tonic")
	await _frames(70)  # held past the gap
	Input.action_release("p1_tonic")
	assert_int(_gs.data.tonics).is_equal(2)
	assert_float(_region.player(1).party.active_slot().health.current).is_equal_approx(59.0, 0.001)
	assert_float(_region.player(2).party.active_slot().health.current).is_equal(10.0)
