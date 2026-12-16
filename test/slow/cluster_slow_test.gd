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
## Chunk 9: encounter clusters, the arena layout, the training dummy and the
## wipe fade.

const DT: float = 1.0 / 60.0
const RIG: String = "res://scenes/player_rig.tscn"
const WALKER: String = "res://scenes/walker.tscn"
const SHIELDED: String = "res://scenes/shielded.tscn"


## A cluster at [param at] with one Walker per offset, already in the tree.
func _cluster(offsets: Array[Vector2], at: Vector2 = Vector2.ZERO, scene: String = WALKER) -> EncounterCluster:
	var c: EncounterCluster = auto_free(EncounterCluster.new())
	c.position = at
	for o: Vector2 in offsets:
		var e: Enemy = (load(scene) as PackedScene).instantiate() as Enemy
		e.position = o
		c.add_child(e)
	add_child(c)
	return c


func _player(at: Vector2) -> Player:
	var p: Player = auto_free((load(RIG) as PackedScene).instantiate() as Player)
	add_child(p)
	p.global_position = at
	return p


func _kill(e: Enemy) -> void:
	if e is Digger:  # only a surfaced Digger can be hurt
		(e as Digger).burrow.state = BurrowCycle.State.SURFACED
	e.receive_hit(_hit(10000.0))


func _counter(sig: Signal) -> Array:
	var count: Array = [0]
	sig.connect(func(_c: EncounterCluster) -> void: count[0] += 1)
	return count


func _run_player(p: Player, ticks: int) -> void:
	for i: int in ticks:
		p.step(DT, Vector2.ZERO, Vector2.ZERO, false)


func _wipe(p: Player) -> void:
	p.take_damage(10000.0)  # first hero down, partner auto-tags in
	_run_player(p, 15)  # past the 0.15 s tag-in invulnerability
	p.take_damage(10000.0)


func _composition(c: EncounterCluster) -> Dictionary:
	var out: Dictionary = {}
	for e: Enemy in c.members:
		var key: String = String(e.enemy_id)
		out[key] = int(out.get(key, 0)) + 1
	return out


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


func test_arena_is_quiet_at_the_start() -> void:
	var arena: TestArena = _arena()
	var before: Dictionary = {}
	for c: EncounterCluster in arena.clusters():
		for e: Enemy in c.members:
			before[e] = e.global_position
	await _physics_frames(30)
	for c: EncounterCluster in arena.clusters():
		assert_bool(c.is_aggroed()).is_false()
		for e: Enemy in c.members:
			assert_vector(e.global_position).is_equal(before[e])
