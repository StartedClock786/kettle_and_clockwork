extends GdUnitTestSuite
## Slice 3 chunk 6 (plan section 4.6), in the Test Field with a real
## GameState: patrol kills count but the patrol pays no first-clear base
## material, a patrol resets on a rest, and a cluster that leashes home
## completely fails its running Audit Notice (VOID).

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const WALKER: String = "res://scenes/walker.tscn"
const C4: StringName = &"test_field_c4"
const DT: float = 1.0 / 60.0

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D
var _loot: LootTuning


func before_test() -> void:
	_dir = create_temp_dir("patrol_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	var rng := RandomNumberGenerator.new()
	rng.seed = 606
	_gs.set_rng(rng)
	add_child(_gs)
	_host = auto_free(Node2D.new())
	add_child(_host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, _host)
	add_child(_router)
	_loot = (load("res://src/data/loot_tuning.tres") as LootTuning).duplicate()
	_loot.material_chance = 0.0


func after_test() -> void:
	SaveStoreTestHelper.remove_tree(_dir)
	Tuning.load_all()


func _field() -> Region:
	_gs.player_count = 1
	_gs.new_game()
	_router.start_game()
	_router.go_to(WorldMap.TEST_FIELD, &"field_fire")
	var director: LootDirector = _region().loot_director()
	director.auto_step = false
	director.loot = _loot
	for ch: AuditChallenge in _region().challenges():
		ch.auto_step = false
	for p: Player in _region().players():
		p.set_physics_process(false)
	return _region()


func _region() -> Region:
	return _router.current_region()


## A two-Walker patrol group added to the Test Field next to player 1,
## wired to the region the way a placed cluster is.
func _patrol() -> EncounterCluster:
	var c := EncounterCluster.new()
	c.cluster_name = &"patrol_a"
	c.position = _region().player(1).global_position + Vector2(0, 400)
	var line := Line2D.new()
	line.points = PackedVector2Array([Vector2.ZERO, Vector2(300, 0)])
	c.add_child(line)
	for o: Vector2 in [Vector2.ZERO, Vector2(-40, 0)]:
		var e: Enemy = (load(WALKER) as PackedScene).instantiate() as Enemy
		e.position = o
		c.add_child(e)
	_region().add_child(c)
	c.cluster_cleared.connect(_region()._on_cluster_cleared)
	return c


func _hit(damage: float) -> Hitbox:
	var hb: Hitbox = auto_free(Hitbox.new())
	hb.damage = damage
	hb.source_id = &"brute"
	return hb


func test_patrol_kills_count_but_its_clear_pays_no_base_material() -> void:
	_field()
	var c: EncounterCluster = _patrol()
	var state: RegionState = _gs.region(WorldMap.TEST_FIELD)
	var kills: int = state.kill_count
	var scrap: int = _gs.wallet().material(Wallet.BRASS_SCRAP)
	for e: Enemy in c.members.duplicate():
		e.receive_hit(_hit(10000.0))
	assert_bool(c.is_cleared()).is_true()
	assert_int(state.kill_count).is_equal(kills + 2)
	assert_int(_gs.wallet().material(Wallet.BRASS_SCRAP)).is_equal(scrap)
	assert_bool(state.clusters_first_cleared.has(&"patrol_a")).is_false()
	# Cleared for the session, like any cluster.
	assert_bool(_gs.is_cluster_cleared(WorldMap.TEST_FIELD, &"patrol_a")).is_true()


func test_a_patrol_resets_on_a_rest() -> void:
	var region: Region = _field()
	var c: EncounterCluster = _patrol()
	for e: Enemy in c.members.duplicate():
		e.receive_hit(_hit(10000.0))
	region.rest_at(region.campfires()[0])
	assert_bool(c.is_cleared()).is_false()
	assert_int(c.living_members().size()).is_equal(2)
	for e: Enemy in c.members:
		assert_object(e.patrol).is_same(c.patrol)
		assert_bool(e.dormant).is_true()


func test_a_plain_cluster_still_pays_its_first_clear() -> void:
	_field()
	var scrap: int = _gs.wallet().material(Wallet.BRASS_SCRAP)
	for e: Enemy in _region().cluster(&"1").members.duplicate():
		if e is Digger:
			(e as Digger).burrow.state = BurrowCycle.State.SURFACED
		e.receive_hit(_hit(10000.0))
	assert_int(_gs.wallet().material(Wallet.BRASS_SCRAP)).is_equal(scrap + 1)


func test_a_fully_leashed_cluster_fails_its_running_audit_notice() -> void:
	_field()
	Tuning.globals.sim_radius = 100000.0  # the members walk far from the player
	var ch: AuditChallenge = _region().challenge(C4)
	var c: EncounterCluster = ch.cluster
	c.aggro()
	assert_int(ch.state()).is_equal(ChallengeRules.State.RUNNING)
	for e: Enemy in c.members:
		e.global_position = e.home_position + Vector2(0, -1000)
		e.process_tick(DT)
		assert_bool(e.is_returning()).is_true()
	for i: int in 2000:
		for e: Enemy in c.members:
			e.process_tick(DT)
		if not c.is_aggroed():
			break
	assert_bool(c.is_aggroed()).is_false()
	assert_int(ch.state()).is_equal(ChallengeRules.State.FAILED)
	assert_str(ch.post_mark()).is_equal(AuditChallenge.VOID)
	assert_int(c.living_members().size()).is_equal(c.members.size())
