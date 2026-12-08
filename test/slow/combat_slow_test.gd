extends GdUnitTestSuite
const RIG: String = "res://scenes/player_rig.tscn"
const WALKER: String = "res://scenes/walker.tscn"
func after_test() -> void:
	Tuning.load_all()


func _physics_frames(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


# --- Walker targeting and chasing ---

func _add_player(at: Vector2) -> Player:
	var p: Player = auto_free(load(RIG).instantiate()) as Player
	add_child(p)
	p.global_position = at
	return p


# --- damage timing ---

func test_walker_damages_a_player_only_after_the_windup() -> void:
	var runner: GdUnitSceneRunner = scene_runner(WALKER)
	var w: Walker = runner.scene() as Walker
	w.global_position = Vector2.ZERO
	var p: Player = _add_player(Vector2(28, 0))
	var hp: Health = p.party.slots[0].health
	await _physics_frames(15)
	assert_float(hp.current).is_equal(140.0)  # still winding up (0.4 s = 24 ticks)
	await _physics_frames(30)
	assert_float(hp.current).is_equal(131.5)  # 10 * 0.85 (Brute takes 15% less from Walkers)
	await _physics_frames(20)
	assert_float(hp.current).is_equal(131.5)  # the single strike window hit only once


func test_walker_attacks_again_after_its_interval() -> void:
	var runner: GdUnitSceneRunner = scene_runner(WALKER)
	var w: Walker = runner.scene() as Walker
	w.global_position = Vector2.ZERO
	var p: Player = _add_player(Vector2(28, 0))
	await _physics_frames(125)  # 1.2 s interval plus the second wind-up
	assert_float(p.party.slots[0].health.current).is_equal(123.0)
