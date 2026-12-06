extends GdUnitTestSuite
## Chunk 2 scene tests. Per-tick logic is driven through Player.step() with an
## injected delta, so nothing here depends on real time. The input tests press
## real actions and count physics frames instead of waiting on a clock.

const DT: float = 1.0 / 60.0
const RIG: String = "res://scenes/player_rig.tscn"
const ARENA: String = "res://scenes/test_arena.tscn"


func after_test() -> void:
	# Tuning is a live autoload shared by every test; never let edits leak.
	Tuning.load_all()


func _physics_frames(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func _rig() -> Player:
	var runner: GdUnitSceneRunner = scene_runner(RIG)
	return runner.scene() as Player


func _run_steps(p: Player, count: int, move: Vector2, aim: Vector2 = Vector2.ZERO) -> void:
	for i: int in count:
		p.step(DT, move, aim, false)


# --- movement ---

func test_rig_has_its_own_camera_and_hud() -> void:
	var p: Player = _rig()
	var camera: Camera2D = p.get_node("Camera2D") as Camera2D
	assert_object(camera).is_not_null()
	assert_bool(camera.position_smoothing_enabled).is_true()
	assert_object(p.get_node("HUD") as CanvasLayer).is_not_null()


func test_player_is_in_the_players_group_on_the_right_layers() -> void:
	var p: Player = _rig()
	assert_bool(p.is_in_group(&"players")).is_true()
	assert_int(p.collision_layer).is_equal(CollisionLayers.PLAYERS)
	assert_int(p.collision_mask).is_equal(CollisionLayers.WORLD)
	assert_int(p.motion_mode).is_equal(CharacterBody2D.MOTION_MODE_FLOATING)


func test_moves_at_brute_speed() -> void:
	var p: Player = _rig()
	p.global_position = Vector2.ZERO
	_run_steps(p, 60, Vector2.RIGHT)
	assert_float(p.global_position.x).is_equal_approx(150.0, 0.5)
	assert_float(p.global_position.y).is_equal_approx(0.0, 0.001)


func test_diagonal_is_not_faster_than_straight() -> void:
	var p: Player = _rig()
	p.global_position = Vector2.ZERO
	_run_steps(p, 60, Vector2(1, 1))
	assert_float(p.global_position.length()).is_equal_approx(150.0, 0.5)


func test_stationary_without_input() -> void:
	var p: Player = _rig()
	p.global_position = Vector2(50, 50)
	_run_steps(p, 30, Vector2.ZERO)
	assert_vector(p.global_position).is_equal(Vector2(50, 50))


func test_speed_comes_from_tuning_and_updates_live() -> void:
	var p: Player = _rig()
	p.global_position = Vector2.ZERO
	# The party reads the live Tuning resource; after_test resets it.
	Tuning.hero(&"brute").move_speed = 300.0
	_run_steps(p, 60, Vector2.RIGHT)
	assert_float(p.global_position.x).is_equal_approx(300.0, 0.5)


func test_gunslinger_stats_are_faster() -> void:
	var p: Player = _rig()
	p.step(DT, Vector2.ZERO, Vector2.ZERO, false, true)  # Quick-Swap to the Gunslinger
	assert_str(String(p.active_hero_id())).is_equal("gunslinger")
	p.global_position = Vector2.ZERO
	_run_steps(p, 60, Vector2.RIGHT)
	assert_float(p.global_position.x).is_equal_approx(190.0, 0.5)


# --- aim ---

func test_aim_falls_back_to_last_move_direction() -> void:
	var p: Player = _rig()
	p.step(DT, Vector2.LEFT, Vector2.ZERO, false)
	assert_vector(p.aim_direction()).is_equal(Vector2.LEFT)
	p.step(DT, Vector2.ZERO, Vector2.ZERO, false)
	assert_vector(p.aim_direction()).is_equal(Vector2.LEFT)


func test_aim_keys_override_move_direction() -> void:
	var p: Player = _rig()
	p.step(DT, Vector2.LEFT, Vector2.UP, false)
	assert_vector(p.aim_direction()).is_equal(Vector2.UP)


# --- dash ---

func test_dash_travels_ninety_pixels() -> void:
	var p: Player = _rig()
	p.global_position = Vector2.ZERO
	p.step(DT, Vector2.RIGHT, Vector2.ZERO, true)
	_run_steps(p, 20, Vector2.ZERO)
	assert_float(p.global_position.x).is_equal_approx(90.0, 2.0)


func test_dash_uses_last_move_direction_when_standing_still() -> void:
	var p: Player = _rig()
	p.global_position = Vector2.ZERO
	p.step(DT, Vector2.DOWN, Vector2.ZERO, false)
	var start: Vector2 = p.global_position
	p.step(DT, Vector2.ZERO, Vector2.ZERO, true)
	_run_steps(p, 20, Vector2.ZERO)
	assert_float(p.global_position.x).is_equal_approx(start.x, 0.01)
	assert_float(p.global_position.y - start.y).is_equal_approx(90.0, 2.0)


func test_invulnerable_during_dash_only() -> void:
	var p: Player = _rig()
	assert_bool(p.is_invulnerable()).is_false()
	p.step(DT, Vector2.RIGHT, Vector2.ZERO, true)
	assert_bool(p.is_invulnerable()).is_true()
	_run_steps(p, 8, Vector2.ZERO)
	assert_bool(p.is_invulnerable()).is_false()


func test_dash_cooldown_blocks_an_immediate_second_dash() -> void:
	var p: Player = _rig()
	p.global_position = Vector2.ZERO
	p.step(DT, Vector2.RIGHT, Vector2.ZERO, true)
	_run_steps(p, 20, Vector2.ZERO)
	var after_first: float = p.global_position.x
	# Dash pressed again with no walking input, so any movement would be a dash.
	p.step(DT, Vector2.ZERO, Vector2.ZERO, true)  # still on cooldown
	_run_steps(p, 20, Vector2.ZERO)
	assert_float(p.global_position.x).is_equal_approx(after_first, 0.01)
	assert_bool(p.is_invulnerable()).is_false()


func test_dash_is_available_again_after_the_cooldown() -> void:
	var p: Player = _rig()
	p.global_position = Vector2.ZERO
	p.step(DT, Vector2.RIGHT, Vector2.ZERO, true)
	_run_steps(p, 80, Vector2.ZERO)  # well past 1.2 s in total
	var before: float = p.global_position.x
	p.step(DT, Vector2.RIGHT, Vector2.ZERO, true)
	_run_steps(p, 20, Vector2.ZERO)
	assert_float(p.global_position.x - before).is_equal_approx(90.0, 2.0)


# --- walls ---

func test_player_is_blocked_by_the_arena_wall() -> void:
	var runner: GdUnitSceneRunner = scene_runner(ARENA)
	var arena: TestArena = runner.scene() as TestArena
	await _physics_frames(3)  # let the tilemap register its collision shapes
	var p: Player = arena.get_node("PlayerRig") as Player
	p.global_position = arena.tile_center(Vector2i(3, 10))
	_run_steps(p, 120, Vector2.LEFT)  # 300 px of walking into the left wall
	# Wall tile spans x 0..32; the player's radius is 10, so it stops near 42.
	assert_float(p.global_position.x).is_greater(41.0)
	assert_float(p.global_position.x).is_less(44.0)


func test_player_slides_along_a_wall() -> void:
	var runner: GdUnitSceneRunner = scene_runner(ARENA)
	var arena: TestArena = runner.scene() as TestArena
	await _physics_frames(3)
	var p: Player = arena.get_node("PlayerRig") as Player
	p.global_position = arena.tile_center(Vector2i(3, 10))
	var start_y: float = p.global_position.y
	_run_steps(p, 60, Vector2(-1, 1))  # diagonal into the left wall
	assert_float(p.global_position.x).is_greater(41.0)
	assert_float(p.global_position.y).is_greater(start_y + 50.0)


func test_dash_is_stopped_by_a_wall() -> void:
	var runner: GdUnitSceneRunner = scene_runner(ARENA)
	var arena: TestArena = runner.scene() as TestArena
	await _physics_frames(3)
	var p: Player = arena.get_node("PlayerRig") as Player
	p.global_position = arena.tile_center(Vector2i(2, 10))  # x = 80, wall edge at 32
	p.step(DT, Vector2.LEFT, Vector2.ZERO, true)
	_run_steps(p, 20, Vector2.ZERO)
	assert_float(p.global_position.x).is_greater(41.0)


func test_arena_walls_are_on_the_world_layer() -> void:
	var runner: GdUnitSceneRunner = scene_runner(ARENA)
	var arena: TestArena = runner.scene() as TestArena
	var tile_set: TileSet = arena.ground.tile_set
	assert_int(tile_set.get_physics_layers_count()).is_equal(1)
	assert_int(tile_set.get_physics_layer_collision_layer(0)).is_equal(CollisionLayers.WORLD)


func test_arena_root_is_y_sorted() -> void:
	var runner: GdUnitSceneRunner = scene_runner(ARENA)
	assert_bool((runner.scene() as Node2D).y_sort_enabled).is_true()


func test_arena_has_floor_and_walls() -> void:
	var runner: GdUnitSceneRunner = scene_runner(ARENA)
	var arena: TestArena = runner.scene() as TestArena
	assert_vector(arena.ground.get_cell_atlas_coords(Vector2i(0, 0))).is_equal(PlaceholderTileset.WALL)
	assert_vector(arena.ground.get_cell_atlas_coords(Vector2i(5, 5))).is_equal(PlaceholderTileset.FLOOR)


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
