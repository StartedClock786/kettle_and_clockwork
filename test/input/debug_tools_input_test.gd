extends GdUnitTestSuite
## Slice 2 chunk 10 (plan section 4.9): the F1 panel's Slice 2 sliders and
## debug buttons, and the F2 overlay, in the real region scenes.
##
## Sliders write into the live Tuning resources, so every test restores them
## with Tuning.load_all(). Region tests use their own GameState on a
## temporary save directory, their own SceneRouter under a host node and a
## seeded loot RNG; the region's panel and overlay find them through the
## region.
##
## Input half: the tests here press real actions. The rest of this suite is
## in test/scene/debug_tools_test.gd; tools/test.sh dev leaves this folder out.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const MAIN: String = "res://scenes/main.tscn"

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	_dir = create_temp_dir("debug_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	var rng := RandomNumberGenerator.new()
	rng.seed = 1010
	_gs.set_rng(rng)
	add_child(_gs)
	_host = auto_free(Node2D.new())
	add_child(_host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, _host)
	add_child(_router)


func after_test() -> void:
	Tuning.load_all()
	SaveStoreTestHelper.remove_tree(_dir)


func test_f2_toggles_the_overlay_and_not_the_panel() -> void:
	var runner: GdUnitSceneRunner = scene_runner(MAIN)
	var overlay: DebugOverlay = runner.scene().get_node("DebugOverlay") as DebugOverlay
	var panel: TuningPanel = runner.scene().get_node("TuningPanel") as TuningPanel
	runner.simulate_action_pressed(InputSetup.DEBUG_OVERLAY)
	await runner.simulate_frames(2)
	assert_bool(overlay.is_open()).is_true()
	assert_bool(panel.is_open()).is_false()
	runner.simulate_action_pressed(InputSetup.DEBUG_OVERLAY)
	await runner.simulate_frames(2)
	assert_bool(overlay.is_open()).is_false()


func test_f1_does_not_open_the_overlay() -> void:
	var runner: GdUnitSceneRunner = scene_runner(MAIN)
	var overlay: DebugOverlay = runner.scene().get_node("DebugOverlay") as DebugOverlay
	runner.simulate_action_pressed(InputSetup.DEBUG_TUNING_PANEL)
	await runner.simulate_frames(2)
	assert_bool(overlay.is_open()).is_false()
