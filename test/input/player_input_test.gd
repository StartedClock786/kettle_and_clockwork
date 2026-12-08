extends GdUnitTestSuite
## Chunk 2 scene tests. Per-tick logic is driven through Player.step() with an
## injected delta, so nothing here depends on real time. The input tests press
## real actions and count physics frames instead of waiting on a clock.
##
## Input half: the tests here press real actions. The rest of this suite is
## in test/scene/player_test.gd; tools/test.sh dev leaves this folder out.

const RIG: String = "res://scenes/player_rig.tscn"


func after_test() -> void:
	# Tuning is a live autoload shared by every test; never let edits leak.
	Tuning.load_all()


func _physics_frames(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


# --- real input through the scene runner ---

func test_move_action_moves_the_player() -> void:
	var runner: GdUnitSceneRunner = scene_runner(RIG)
	var p: Player = runner.scene() as Player
	p.global_position = Vector2.ZERO
	await _physics_frames(2)
	runner.simulate_action_press("p1_move_right")
	await _physics_frames(30)
	runner.simulate_action_release("p1_move_right")
	# About 30 ticks at 150 px/s = 75 px; allow a couple of ticks of slack.
	assert_float(p.global_position.x).is_between(65.0, 85.0)
	assert_float(p.global_position.y).is_equal_approx(0.0, 0.001)


func test_each_move_action_goes_the_right_way() -> void:
	var directions := {
		"p1_move_left": Vector2.LEFT, "p1_move_right": Vector2.RIGHT,
		"p1_move_up": Vector2.UP, "p1_move_down": Vector2.DOWN,
	}
	for action: String in directions:
		var runner: GdUnitSceneRunner = scene_runner(RIG)
		var p: Player = runner.scene() as Player
		p.global_position = Vector2.ZERO
		await _physics_frames(2)
		runner.simulate_action_press(action)
		await _physics_frames(20)
		runner.simulate_action_release(action)
		var moved: Vector2 = p.global_position
		assert_float(moved.dot(directions[action] as Vector2)).override_failure_message(
			"%s did not move toward %s (moved %s)" % [action, directions[action], moved]).is_greater(40.0)


func test_dash_action_dashes() -> void:
	var runner: GdUnitSceneRunner = scene_runner(RIG)
	var p: Player = runner.scene() as Player
	p.global_position = Vector2.ZERO
	await _physics_frames(2)
	runner.simulate_action_press("p1_move_right")
	runner.simulate_action_press("p1_dash")
	# physics_frame fires before nodes process that tick, so hold the key for
	# two frames (like a real press) and the player has processed tick one.
	await _physics_frames(2)
	assert_bool(p.is_invulnerable()).is_true()
	runner.simulate_action_release("p1_dash")
	await _physics_frames(15)
	runner.simulate_action_release("p1_move_right")
	# Dash (90) plus a few ticks of walking after it ends.
	assert_float(p.global_position.x).is_between(88.0, 115.0)


func test_aim_action_sets_aim_direction() -> void:
	var runner: GdUnitSceneRunner = scene_runner(RIG)
	var p: Player = runner.scene() as Player
	await _physics_frames(2)
	runner.simulate_action_press("p1_aim_up")
	await _physics_frames(2)
	runner.simulate_action_release("p1_aim_up")
	assert_vector(p.aim_direction()).is_equal(Vector2.UP)


func test_player_two_ignores_player_one_input() -> void:
	var runner: GdUnitSceneRunner = scene_runner(RIG)
	var p: Player = runner.scene() as Player
	p.player_index = 2
	p.global_position = Vector2.ZERO
	await _physics_frames(2)
	runner.simulate_action_press("p1_move_right")
	await _physics_frames(20)
	runner.simulate_action_release("p1_move_right")
	assert_str(p.input_prefix()).is_equal("p2")
	assert_vector(p.global_position).is_equal(Vector2.ZERO)
