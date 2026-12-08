extends GdUnitTestSuite
const ARENA: String = "res://scenes/test_arena.tscn"


func after_test() -> void:
	Tuning.load_all()


func _physics_frames(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func _hit(damage: float, source: StringName = &"brute") -> Hitbox:
	var hb: Hitbox = auto_free(Hitbox.new())
	hb.damage = damage
	hb.source_id = source
	return hb


# --- arena layout ---

func _arena() -> TestArena:
	var runner: GdUnitSceneRunner = scene_runner(ARENA)
	return runner.scene() as TestArena


func test_dummy_never_moves_or_attacks() -> void:
	var arena: TestArena = _arena()
	var d: TrainingDummy = arena.get_node("TrainingDummy") as TrainingDummy
	var p: Player = arena.get_node("PlayerRig") as Player
	var at: Vector2 = d.global_position
	p.global_position = at + Vector2(20, 0)
	var hb: Hitbox = _hit(10.0)
	hb.knockback = 120.0
	hb.source = p
	d.receive_hit(hb)
	await _physics_frames(60)
	assert_vector(d.global_position).is_equal(at)
	assert_float(p.party.active_slot().health.current).is_equal(140.0)
