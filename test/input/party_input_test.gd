extends GdUnitTestSuite
## Chunk 3 scene tests: the Player owns a party, Quick-Swap, auto-tag, wipe
## respawn and the Campfire stub.
##
## Input half: the tests here press real actions. The rest of this suite is
## in test/scene/party_test.gd; tools/test.sh dev leaves this folder out.

const RIG: String = "res://scenes/player_rig.tscn"
const ARENA: String = "res://scenes/test_arena.tscn"


func after_test() -> void:
	Tuning.load_all()


func _physics_frames(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


# --- campfire ---

func _arena_player() -> Array:
	var runner: GdUnitSceneRunner = scene_runner(ARENA)
	var arena: TestArena = runner.scene() as TestArena
	await _physics_frames(3)
	return [runner, arena, arena.get_node("PlayerRig") as Player, arena.get_node("Campfire") as Campfire]


# --- real input ---

func test_swap_action_swaps_and_the_cooldown_blocks_a_second_press() -> void:
	var runner: GdUnitSceneRunner = scene_runner(RIG)
	var p: Player = runner.scene() as Player
	await _physics_frames(2)
	runner.simulate_action_press("p1_swap")
	await _physics_frames(2)
	runner.simulate_action_release("p1_swap")
	assert_str(String(p.active_hero_id())).is_equal("gunslinger")
	runner.simulate_action_press("p1_swap")  # a few ticks later: still on cooldown
	await _physics_frames(2)
	runner.simulate_action_release("p1_swap")
	assert_str(String(p.active_hero_id())).is_equal("gunslinger")


func test_swap_action_works_again_after_two_seconds() -> void:
	var runner: GdUnitSceneRunner = scene_runner(RIG)
	var p: Player = runner.scene() as Player
	await _physics_frames(2)
	runner.simulate_action_press("p1_swap")
	await _physics_frames(2)
	runner.simulate_action_release("p1_swap")
	await _physics_frames(125)
	runner.simulate_action_press("p1_swap")
	await _physics_frames(2)
	runner.simulate_action_release("p1_swap")
	assert_str(String(p.active_hero_id())).is_equal("brute")


func test_interact_action_uses_the_campfire() -> void:
	var got: Array = await _arena_player()
	var runner: GdUnitSceneRunner = got[0]
	var p: Player = got[2]
	var fire: Campfire = got[3]
	p.take_damage(50.0)
	p.global_position = fire.global_position + Vector2(20, 0)
	await _physics_frames(3)
	runner.simulate_action_press("p1_interact")
	await _physics_frames(2)
	runner.simulate_action_release("p1_interact")
	assert_float(p.party.slots[0].health.current).is_equal(140.0)


func test_player_two_does_not_swap_on_player_one_input() -> void:
	var runner: GdUnitSceneRunner = scene_runner(RIG)
	var p: Player = runner.scene() as Player
	p.player_index = 2
	await _physics_frames(2)
	runner.simulate_action_press("p1_swap")
	await _physics_frames(2)
	runner.simulate_action_release("p1_swap")
	assert_str(String(p.active_hero_id())).is_equal("brute")
