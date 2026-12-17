extends GdUnitTestSuite
## Chunk 11: Slice 1 acceptance.
##
## Part 1 checks the 2P-readiness rules (plan section 3, rule 8): two
## PlayerRigs share the arena, each reads only its own input prefix, enemies
## pick the nearest of the two, every rig owns its camera and HUD, and no
## source file assumes a single player.
##
## Part 2 is the full-arena integration test: the 10-second combo from
## section 1, played in the real arena with simulated input actions only
## (move, aim, skill, swap, attack). Everything runs on its own physics
## processing, so it exercises the same paths as a real playthrough.
##
## Tests of 0.2 s or more (16 Dec 2026 timing) are in test/slow/slice1_acceptance_slow_test.gd;
## tools/test.sh dev leaves that folder out.

const RIG: String = "res://scenes/player_rig.tscn"
const ARENA: String = "res://scenes/test_arena.tscn"
const P1_START: Vector2 = Vector2(112, 368)
const P2_START: Vector2 = Vector2(112, 432)
func after_test() -> void:
	Tuning.load_all()
	_release_all()


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func _release_all() -> void:
	for prefix: String in [InputSetup.P1_PREFIX, InputSetup.P2_PREFIX]:
		for action_name: StringName in InputSetup.action_names(prefix):
			Input.action_release(action_name)


## The arena with a second rig (player 2) added before it enters the tree,
## the way a 2P session would build it.
func _two_player_arena() -> GdUnitSceneRunner:
	var arena: TestArena = (load(ARENA) as PackedScene).instantiate() as TestArena
	var p2: Player = (load(RIG) as PackedScene).instantiate() as Player
	p2.name = "PlayerRig2"
	p2.player_index = 2
	p2.position = P2_START
	arena.add_child(p2)
	return scene_runner(auto_free(arena))


func _p1(runner: GdUnitSceneRunner) -> Player:
	return runner.scene().get_node("PlayerRig") as Player


func _p2(runner: GdUnitSceneRunner) -> Player:
	return runner.scene().get_node("PlayerRig2") as Player


func test_each_rig_has_its_own_kits() -> void:
	var runner: GdUnitSceneRunner = _two_player_arena()
	var p1: Player = _p1(runner)
	var p2: Player = _p2(runner)
	await _frames(2)
	for i: int in 2:
		assert_object(p1.kits[i]).is_not_null()
		assert_object(p1.kits[i]).is_not_same(p2.kits[i])
		assert_object(p1.kits[i].get_parent()).is_same(p1)
		assert_object(p2.kits[i].get_parent()).is_same(p2)


# --- 2P readiness: enemies pick the nearest player ---

func test_awake_enemy_targets_the_nearer_of_two_players() -> void:
	var runner: GdUnitSceneRunner = _two_player_arena()
	var arena: TestArena = runner.scene() as TestArena
	var p1: Player = _p1(runner)
	var p2: Player = _p2(runner)
	var a: EncounterCluster = arena.cluster(&"A")
	a.aggro()
	var walker: Enemy = null
	for e: Enemy in a.members:
		if e is Walker:
			walker = e
			break
	p1.global_position = walker.global_position + Vector2(-150, 0)
	p2.global_position = walker.global_position + Vector2(-300, 0)
	await _frames(3)
	assert_object(walker.target).is_same(p1)
	# Player two steps in closer: the walker turns to them.
	p2.global_position = walker.global_position + Vector2(0, 90)
	await _frames(3)
	assert_object(walker.target).is_same(p2)


func test_either_player_can_wake_a_cluster() -> void:
	var runner: GdUnitSceneRunner = _two_player_arena()
	var arena: TestArena = runner.scene() as TestArena
	var p2: Player = _p2(runner)
	var a: EncounterCluster = arena.cluster(&"A")
	await _frames(3)
	assert_bool(a.is_aggroed()).is_false()
	p2.global_position = a.members[0].global_position + Vector2(-150, 0)
	await _frames(3)
	assert_bool(a.is_aggroed()).is_true()


# --- 2P readiness: own camera and HUD ---

func test_each_rig_has_its_own_camera_and_hud_layer() -> void:
	var runner: GdUnitSceneRunner = _two_player_arena()
	var p1: Player = _p1(runner)
	var p2: Player = _p2(runner)
	await _frames(2)
	var cam1: Camera2D = p1.get_node("Camera2D") as Camera2D
	var cam2: Camera2D = p2.get_node("Camera2D") as Camera2D
	assert_object(cam1).is_not_null()
	assert_object(cam2).is_not_null()
	assert_object(cam1).is_not_same(cam2)
	var hud1: CanvasLayer = p1.get_node("HUD") as CanvasLayer
	var hud2: CanvasLayer = p2.get_node("HUD") as CanvasLayer
	assert_object(hud1).is_not_same(hud2)
	assert_object(p1.hud_view).is_not_same(p2.hud_view)
	assert_object(p1.hud_view.get_parent()).is_same(hud1)
	assert_object(p2.hud_view.get_parent()).is_same(hud2)
	assert_object(p1.wipe_fade).is_not_same(p2.wipe_fade)


func test_arena_sets_camera_limits_on_both_rigs() -> void:
	var runner: GdUnitSceneRunner = _two_player_arena()
	var arena: TestArena = runner.scene() as TestArena
	await _frames(1)
	var size: Vector2 = arena.world_size()
	for p: Player in [_p1(runner), _p2(runner)]:
		var cam: Camera2D = p.get_node("Camera2D") as Camera2D
		assert_int(cam.limit_right).is_equal(int(size.x))
		assert_int(cam.limit_bottom).is_equal(int(size.y))


# --- 2P readiness: no single-player assumptions in the source ---

## Every .gd file under [param dir], recursively.
func _scripts(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for sub: String in DirAccess.get_directories_at(dir):
		out.append_array(_scripts(dir.path_join(sub)))
	for file: String in DirAccess.get_files_at(dir):
		if file.ends_with(".gd"):
			out.append(dir.path_join(file))
	return out


func test_source_never_calls_get_first_node_in_group() -> void:
	var files: PackedStringArray = _scripts("res://src")
	assert_int(files.size()).is_greater(40)
	var offenders: Array[String] = []
	for path: String in files:
		var text: String = FileAccess.get_file_as_string(path)
		if text.contains("get_first_node_in_group"):
			offenders.append(path)
	assert_array(offenders).is_empty()


func test_source_never_indexes_the_players_group() -> void:
	# Taking element 0 (or the front) of the players group is the same
	# single-player assumption in another form.
	var regex := RegEx.create_from_string(
		"get_nodes_in_group\\(\\s*&?\"players\"\\s*\\)\\s*(\\[|\\.front\\(|\\.back\\(|\\.pick_random\\()")
	var offenders: Array[String] = []
	for path: String in _scripts("res://src"):
		if regex.search(FileAccess.get_file_as_string(path)) != null:
			offenders.append(path)
	assert_array(offenders).is_empty()


func test_only_input_setup_names_a_player_prefix() -> void:
	# Rule 5: actions are built from the player's prefix, never "p1_..." literals.
	var regex := RegEx.create_from_string("\"p[12]_")
	var offenders: Array[String] = []
	for path: String in _scripts("res://src"):
		if path.ends_with("autoload/input_setup.gd"):
			continue
		if regex.search(FileAccess.get_file_as_string(path)) != null:
			offenders.append(path)
	assert_array(offenders).is_empty()


func test_source_scan_detects_an_offender() -> void:
	# Guards the scans above against passing vacuously.
	var regex := RegEx.create_from_string(
		"get_nodes_in_group\\(\\s*&?\"players\"\\s*\\)\\s*(\\[|\\.front\\(|\\.back\\(|\\.pick_random\\()")
	assert_object(regex.search("var p = get_tree().get_nodes_in_group(&\"players\")[0]")).is_not_null()
	assert_object(regex.search("for n in get_tree().get_nodes_in_group(&\"players\"):")).is_null()
	assert_bool("x.get_first_node_in_group(&\"players\")".contains("get_first_node_in_group")).is_true()
