extends GdUnitTestSuite
## Slow half of test/scene/slice1_acceptance_test.gd: tests that took 0.2 s or more each
## in the 16 Dec 2026 timing. tools/test.sh dev leaves this folder out.
##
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


# --- 2P readiness: two rigs in one scene ---

func test_two_rigs_run_side_by_side_in_the_arena() -> void:
	var runner: GdUnitSceneRunner = _two_player_arena()
	var p1: Player = _p1(runner)
	var p2: Player = _p2(runner)
	await _frames(30)
	assert_int(get_tree().get_nodes_in_group(&"players").size()).is_equal(2)
	assert_str(p1.input_prefix()).is_equal("p1")
	assert_str(p2.input_prefix()).is_equal("p2")
	# Both have a full party of their own, and neither moved without input.
	assert_object(p1.party).is_not_same(p2.party)
	assert_str(String(p1.active_hero_id())).is_equal("brute")
	assert_str(String(p2.active_hero_id())).is_equal("brute")
	assert_vector(p1.global_position).is_equal(P1_START)
	assert_vector(p2.global_position).is_equal(P2_START)


func test_wipe_fades_only_the_wiping_players_screen() -> void:
	var runner: GdUnitSceneRunner = _two_player_arena()
	var p1: Player = _p1(runner)
	var p2: Player = _p2(runner)
	await _frames(2)
	p2.take_damage(10000.0)
	await _frames(15)  # past the tag-in invulnerability
	p2.take_damage(10000.0)
	assert_bool(p2.wipe_fade.is_playing()).is_true()
	assert_bool(p1.wipe_fade.is_playing()).is_false()
	assert_float(p1.party.active_slot().health.current).is_equal(140.0)


func test_either_players_wipe_resets_the_clusters() -> void:
	var runner: GdUnitSceneRunner = _two_player_arena()
	var arena: TestArena = runner.scene() as TestArena
	var p2: Player = _p2(runner)
	var a: EncounterCluster = arena.cluster(&"A")
	await _frames(2)
	a.aggro()
	assert_bool(a.is_aggroed()).is_true()
	p2.take_damage(10000.0)
	await _frames(15)
	p2.take_damage(10000.0)
	await _frames(2)
	assert_bool(arena.cluster(&"A").is_aggroed()).is_false()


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
