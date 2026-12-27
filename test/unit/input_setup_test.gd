extends GdUnitTestSuite
## Chunk 0: every p1_* action must exist in InputMap with the planned key.

const InputSetupScript: GDScript = preload("res://src/autoload/input_setup.gd")

var _setup: Node


func before_test() -> void:
	# Fresh instance, so the test does not depend on the autoload's state.
	_setup = auto_free(InputSetupScript.new())
	_setup.register_all()


func _first_key(action_name: StringName) -> Key:
	for event: InputEvent in InputMap.action_get_events(action_name):
		if event is InputEventKey:
			return (event as InputEventKey).physical_keycode
	return KEY_NONE


func test_autoload_is_registered() -> void:
	assert_object(Engine.get_main_loop().root.get_node_or_null("InputSetup")).is_not_null()


func test_every_p1_action_exists() -> void:
	for action_name: StringName in InputSetupScript.action_names("p1"):
		assert_bool(InputMap.has_action(action_name)).override_failure_message(
			"Missing InputMap action: %s" % action_name).is_true()


func test_action_count_matches_plan() -> void:
	# 4 move + 4 aim + attack, skill, dash, interact, swap, tonic, quest_log, guide
	assert_int(InputSetupScript.ACTION_SUFFIXES.size()).is_equal(16)


func test_p1_bindings_match_plan(
		suffix: String, key_name: String,
		_test_parameters := [
			["move_up", "W"], ["move_left", "A"], ["move_down", "S"], ["move_right", "D"],
			["aim_up", "I"], ["aim_left", "J"], ["aim_down", "K"], ["aim_right", "L"],
			["attack", "Space"], ["skill", "E"], ["dash", "Shift"],
			["interact", "F"], ["swap", "Q"], ["tonic", "R"],
			["quest_log", "Tab"], ["guide", "G"],
		]) -> void:
	# Key names are strings because gdUnit4 evaluates parameter sets as text,
	# so Key constants like KEY_E would not resolve there.
	var expected: Key = OS.find_keycode_from_string(key_name)
	assert_int(expected).is_not_equal(KEY_NONE)
	assert_int(_first_key(InputSetupScript.action("p1", suffix))).is_equal(expected)


func test_register_all_is_idempotent() -> void:
	_setup.register_all()
	_setup.register_all()
	assert_int(InputMap.action_get_events(&"p1_attack").size()).is_equal(1)


func test_p2_actions_exist_but_are_not_bound_in_slice_1() -> void:
	for action_name: StringName in InputSetupScript.action_names("p2"):
		assert_bool(InputMap.has_action(action_name)).is_true()
		assert_int(InputMap.action_get_events(action_name).size()).is_equal(0)


func test_action_names_use_the_prefix() -> void:
	assert_str(String(InputSetupScript.action("p2", "dash"))).is_equal("p2_dash")


# --- chunk 10: debug actions ---

func test_f1_toggles_the_tuning_panel() -> void:
	assert_bool(InputMap.has_action(&"debug_tuning_panel")).is_true()
	assert_int(_first_key(&"debug_tuning_panel")).is_equal(KEY_F1)


func test_debug_registration_is_idempotent() -> void:
	_setup.register_all()
	_setup.register_all()
	assert_int(InputMap.action_get_events(&"debug_tuning_panel").size()).is_equal(1)
