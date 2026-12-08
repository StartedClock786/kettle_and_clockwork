extends GdUnitTestSuite
## Chunk 5: the Brute kit. Punch arc and timing, Shockwave tap/hold, shield
## break on a stub target, charge slow, cooldowns, swap, and input.
##
## The player and the Walkers have their own physics processing switched off,
## so only the ticks the test drives happen. Hitboxes still poll in their own
## physics step, so every driven tick also waits one physics frame.
##
## Input half: the tests here press real actions. The rest of this suite is
## in test/scene/brute_kit_test.gd; tools/test.sh dev leaves this folder out.

const RIG: String = "res://scenes/player_rig.tscn"


func after_test() -> void:
	Tuning.load_all()


func _kit(p: Player) -> BruteKit:
	return p.kits[0] as BruteKit


func _count(sig: Signal) -> Array:
	var got: Array = []
	sig.connect(func(arg: Variant) -> void: got.append(arg))
	return got


# --- input actions ---

func test_attack_action_punches() -> void:
	var runner: GdUnitSceneRunner = scene_runner(RIG)
	var p: Player = runner.scene() as Player
	var punches: Array = _count(_kit(p).punched)
	runner.simulate_action_press("p1_attack")
	await runner.simulate_frames(2)
	runner.simulate_action_release("p1_attack")
	await runner.simulate_frames(1)
	assert_int(punches.size()).is_equal(1)


func test_skill_action_hold_and_release_fires_a_charged_wave() -> void:
	var runner: GdUnitSceneRunner = scene_runner(RIG)
	var p: Player = runner.scene() as Player
	var waves: Array = _count(_kit(p).shockwave_released)
	runner.simulate_action_press("p1_skill")
	for i: int in 60:
		await get_tree().physics_frame
	assert_bool(_kit(p).charge.is_charging()).is_true()
	runner.simulate_action_release("p1_skill")
	for i: int in 3:
		await get_tree().physics_frame
	assert_array(waves).is_equal([true])


func test_skill_action_tap_fires_a_small_wave() -> void:
	var runner: GdUnitSceneRunner = scene_runner(RIG)
	var p: Player = runner.scene() as Player
	var waves: Array = _count(_kit(p).shockwave_released)
	runner.simulate_action_press("p1_skill")
	for i: int in 3:
		await get_tree().physics_frame
	runner.simulate_action_release("p1_skill")
	for i: int in 3:
		await get_tree().physics_frame
	assert_array(waves).is_equal([false])
