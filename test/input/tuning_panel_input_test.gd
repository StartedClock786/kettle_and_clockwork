extends GdUnitTestSuite
## Chunk 10: the F1 tuning panel. Hidden by default, toggled with F1; every
## slider writes through to the live Tuning values and gameplay follows on the
## next use; "Print values" outputs every tuned key.
##
## Input half: the tests here press real actions. The rest of this suite is
## in test/scene/tuning_panel_test.gd; tools/test.sh dev leaves this folder out.

const MAIN: String = "res://scenes/main.tscn"


func after_test() -> void:
	Tuning.load_all()


func test_f1_action_toggles_the_panel_in_the_main_scene() -> void:
	var runner: GdUnitSceneRunner = scene_runner(MAIN)
	var panel: TuningPanel = runner.scene().get_node("TuningPanel") as TuningPanel
	runner.simulate_action_pressed(InputSetup.DEBUG_TUNING_PANEL)
	await runner.simulate_frames(2)
	assert_bool(panel.is_open()).is_true()
	runner.simulate_action_pressed(InputSetup.DEBUG_TUNING_PANEL)
	await runner.simulate_frames(2)
	assert_bool(panel.is_open()).is_false()
