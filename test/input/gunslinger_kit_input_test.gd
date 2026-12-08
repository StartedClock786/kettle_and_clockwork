extends GdUnitTestSuite
## Chunk 6: the Gunslinger kit. Shots, range, aim-assist, ricochet chains,
## Fan Volley, fire interval, swap, and input.
##
## The player and the Walkers have their own physics processing switched off,
## so only the ticks the test drives happen. Bullets fly in their own physics
## step (fixed 1/60 s), so every driven tick also waits one physics frame.
##
## Input half: the tests here press real actions. The rest of this suite is
## in test/scene/gunslinger_kit_test.gd; tools/test.sh dev leaves this folder out.

const DT: float = 1.0 / 60.0
const RIG: String = "res://scenes/player_rig.tscn"


func after_test() -> void:
	Tuning.load_all()


func _kit(p: Player) -> GunslingerKit:
	return p.kits[1] as GunslingerKit


func _count(sig: Signal) -> Array:
	var got: Array = []
	sig.connect(func(arg: Variant) -> void: got.append(arg))
	return got


# --- input actions ---

func test_attack_action_shoots() -> void:
	var runner: GdUnitSceneRunner = scene_runner(RIG)
	var p: Player = runner.scene() as Player
	p.step(DT, Vector2.ZERO, Vector2.ZERO, false, true)  # to the Gunslinger
	var shots: Array = _count(_kit(p).shot_fired)
	runner.simulate_action_press("p1_attack")
	await runner.simulate_frames(2)
	runner.simulate_action_release("p1_attack")
	await runner.simulate_frames(1)
	assert_int(shots.size()).is_equal(1)


func test_skill_action_fires_a_volley() -> void:
	var runner: GdUnitSceneRunner = scene_runner(RIG)
	var p: Player = runner.scene() as Player
	p.step(DT, Vector2.ZERO, Vector2.ZERO, false, true)  # to the Gunslinger
	var volleys: Array = _count(_kit(p).volley_fired)
	runner.simulate_action_press("p1_skill")
	for i: int in 3:
		await get_tree().physics_frame
	runner.simulate_action_release("p1_skill")
	await get_tree().physics_frame
	assert_int(volleys.size()).is_equal(1)
