extends GdUnitTestSuite
## Chunk 9: encounter clusters, the arena layout, the training dummy and the
## wipe fade.

const DT: float = 1.0 / 60.0
const RIG: String = "res://scenes/player_rig.tscn"
const WALKER: String = "res://scenes/walker.tscn"
const SHIELDED: String = "res://scenes/shielded.tscn"
const ARENA: String = "res://scenes/test_arena.tscn"


func after_test() -> void:
	Tuning.load_all()


func _physics_frames(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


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


func _hit(damage: float, source: StringName = &"brute") -> Hitbox:
	var hb: Hitbox = auto_free(Hitbox.new())
	hb.damage = damage
	hb.source_id = source
	return hb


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


# --- cluster behaviour ---

func test_members_start_dormant() -> void:
	var c: EncounterCluster = _cluster([Vector2(0, 0), Vector2(40, 0)])
	assert_int(c.members.size()).is_equal(2)
	for e: Enemy in c.members:
		assert_bool(e.dormant).is_true()
	assert_bool(c.is_aggroed()).is_false()


func test_dormant_member_does_not_chase_or_attack() -> void:
	var c: EncounterCluster = _cluster([Vector2(1000, 0)])
	var w: Enemy = c.members[0]
	_player(Vector2(1020, 0))  # in attack range, but nobody checked aggro yet
	for i: int in 120:
		w.step(DT)
	assert_vector(w.global_position).is_equal(Vector2(1000, 0))
	assert_int(w.cycle.state).is_equal(MeleeCycle.State.CHASE)
	assert_object(w.target).is_null()


func test_one_member_noticing_wakes_the_whole_cluster() -> void:
	var c: EncounterCluster = _cluster([Vector2(0, 0), Vector2(150, 0), Vector2(300, 0)], Vector2(2000, 0))
	var count: Array = _counter(c.cluster_aggroed)
	_player(Vector2(2000 - 190, 0))  # only the first member is within 200 px
	c.step()
	assert_bool(c.is_aggroed()).is_true()
	assert_int(count[0]).is_equal(1)
	for e: Enemy in c.members:
		assert_bool(e.dormant).is_false()


func test_player_outside_the_radius_does_not_wake_it() -> void:
	var c: EncounterCluster = _cluster([Vector2(0, 0), Vector2(40, 0)], Vector2(2000, 0))
	_player(Vector2(2000 - 201, 0))
	for i: int in 10:
		c.step()
	assert_bool(c.is_aggroed()).is_false()


func test_awake_members_chase() -> void:
	var c: EncounterCluster = _cluster([Vector2(0, 0)], Vector2(2000, 0))
	_player(Vector2(1850, 0))
	c.step()
	var w: Enemy = c.members[0]
	for i: int in 30:
		w.step(DT)
	assert_float(w.global_position.x).is_less(2000.0 - 30.0)


func test_noticing_works_through_physics_frames() -> void:
	var c: EncounterCluster = _cluster([Vector2(0, 0)], Vector2(3000, 0))
	var p: Player = _player(Vector2(0, 0))
	await _physics_frames(3)
	assert_bool(c.is_aggroed()).is_false()
	p.global_position = Vector2(3000 - 100, 0)
	await _physics_frames(3)
	assert_bool(c.is_aggroed()).is_true()


func test_aggro_radius_follows_live_tuning() -> void:
	var c: EncounterCluster = _cluster([Vector2(0, 0)], Vector2(2000, 0))
	_player(Vector2(2000 - 150, 0))
	Tuning.globals.cluster_aggro_radius = 100.0
	c.step()
	assert_bool(c.is_aggroed()).is_false()
	Tuning.globals.cluster_aggro_radius = 160.0
	c.step()
	assert_bool(c.is_aggroed()).is_true()


func test_a_second_player_can_wake_it() -> void:
	var c: EncounterCluster = _cluster([Vector2(0, 0)], Vector2(2000, 0))
	_player(Vector2(-2000, 0))
	_player(Vector2(2000, 120))
	c.step()
	assert_bool(c.is_aggroed()).is_true()


func test_damage_wakes_the_whole_cluster() -> void:
	var c: EncounterCluster = _cluster([Vector2(0, 0), Vector2(60, 0), Vector2(120, 0)], Vector2(5000, 0))
	var count: Array = _counter(c.cluster_aggroed)
	c.members[2].receive_hit(_hit(5.0, &"gunslinger"))  # sniped from far away
	assert_bool(c.is_aggroed()).is_true()
	assert_int(count[0]).is_equal(1)
	for e: Enemy in c.members:
		assert_bool(e.dormant).is_false()


func test_cluster_cleared_emits_exactly_once() -> void:
	var c: EncounterCluster = _cluster([Vector2(0, 0), Vector2(60, 0), Vector2(120, 0)], Vector2(5000, 0))
	var count: Array = _counter(c.cluster_cleared)
	var all: Array[Enemy] = c.members.duplicate()
	_kill(all[0])
	_kill(all[1])
	assert_int(count[0]).is_equal(0)
	_kill(all[2])
	assert_int(count[0]).is_equal(1)
	assert_bool(c.is_cleared()).is_true()
	_kill(all[2])  # hitting a corpse again changes nothing
	await _physics_frames(2)
	c.step()
	assert_int(count[0]).is_equal(1)


func test_dead_members_are_removed() -> void:
	var c: EncounterCluster = _cluster([Vector2(0, 0), Vector2(60, 0)], Vector2(5000, 0))
	var w: Enemy = c.members[0]
	_kill(w)
	assert_int(c.members.size()).is_equal(1)
	assert_int(c.living_members().size()).is_equal(1)
	await _physics_frames(2)
	assert_bool(is_instance_valid(w)).is_false()


func test_reset_respawns_every_member_dormant_and_rearms() -> void:
	var c: EncounterCluster = _cluster([Vector2(0, 0), Vector2(60, 0), Vector2(0, 60)], Vector2(5000, 0))
	var clears: Array = _counter(c.cluster_cleared)
	var aggros: Array = _counter(c.cluster_aggroed)
	var old: Array[Enemy] = c.members.duplicate()
	old[0].receive_hit(_hit(10.0))  # wake it
	old[1].global_position += Vector2(30, 30)  # one moved
	_kill(old[2])
	c.reset()
	assert_int(c.members.size()).is_equal(3)
	assert_bool(c.is_aggroed()).is_false()
	assert_bool(c.is_cleared()).is_false()
	var positions: Array[Vector2] = []
	for e: Enemy in c.members:
		assert_bool(old.has(e)).is_false()
		assert_bool(e.dormant).is_true()
		assert_bool(e.alive).is_true()
		assert_float(e.health.current).is_equal(e.stats.max_hp)
		positions.append(e.position)
	assert_array(positions).contains_exactly([Vector2(0, 0), Vector2(60, 0), Vector2(0, 60)])
	await _physics_frames(2)
	for e: Enemy in old:
		assert_bool(is_instance_valid(e)).is_false()
	# Re-armed: it can wake and be cleared again, each once.
	c.members[0].receive_hit(_hit(1.0))
	for e: Enemy in c.members.duplicate():
		_kill(e)
	assert_int(aggros[0]).is_equal(2)
	assert_int(clears[0]).is_equal(1)  # the first arming was never cleared


func test_reset_after_clear_brings_everything_back() -> void:
	var c: EncounterCluster = _cluster([Vector2(0, 0), Vector2(60, 0)], Vector2(5000, 0))
	for e: Enemy in c.members.duplicate():
		_kill(e)
	assert_int(c.members.size()).is_equal(0)
	c.reset()
	assert_int(c.members.size()).is_equal(2)
	assert_int(c.living_members().size()).is_equal(2)


func test_reset_restores_a_shielded_member_as_placed() -> void:
	var c: EncounterCluster = auto_free(EncounterCluster.new())
	var s: Shielded = (load(SHIELDED) as PackedScene).instantiate() as Shielded
	s.initial_facing = Vector2.UP
	c.add_child(s)
	c.position = Vector2(5000, 0)
	add_child(c)
	s.shield.break_shield(6.0)
	s.shield.facing = Vector2.RIGHT
	c.reset()
	var fresh: Shielded = c.members[0] as Shielded
	assert_bool(fresh == s).is_false()
	assert_vector(fresh.initial_facing).is_equal(Vector2.UP)
	assert_vector(fresh.shield.facing).is_equal(Vector2.UP)
	assert_bool(fresh.shield.is_broken()).is_false()


func test_reset_member_is_y_sorted_with_the_world() -> void:
	var c: EncounterCluster = _cluster([Vector2(0, 0)])
	assert_bool(c.y_sort_enabled).is_true()


# --- arena layout ---

func _arena() -> TestArena:
	var runner: GdUnitSceneRunner = scene_runner(ARENA)
	return runner.scene() as TestArena


func _composition(c: EncounterCluster) -> Dictionary:
	var out: Dictionary = {}
	for e: Enemy in c.members:
		var key: String = String(e.enemy_id)
		out[key] = int(out.get(key, 0)) + 1
	return out


func test_arena_has_three_clusters_left_to_right() -> void:
	var arena: TestArena = _arena()
	var cs: Array[EncounterCluster] = arena.clusters()
	assert_int(cs.size()).is_equal(3)
	assert_str(String(cs[0].cluster_name)).is_equal("A")
	assert_str(String(cs[1].cluster_name)).is_equal("B")
	assert_str(String(cs[2].cluster_name)).is_equal("C")
	assert_float(cs[0].global_position.x).is_less(cs[1].global_position.x)
	assert_float(cs[1].global_position.x).is_less(cs[2].global_position.x)
	assert_float((arena.get_node("Campfire") as Node2D).global_position.x).is_less(cs[0].global_position.x)
	assert_float((arena.get_node("TrainingDummy") as Node2D).global_position.x).is_less(cs[0].global_position.x)


func test_arena_cluster_compositions() -> void:
	var arena: TestArena = _arena()
	assert_dict(_composition(arena.cluster(&"A"))).is_equal({"walker": 3, "shielded": 1})
	assert_dict(_composition(arena.cluster(&"B"))).is_equal({"walker": 2, "flyer": 2})
	assert_dict(_composition(arena.cluster(&"C"))).is_equal({"shielded": 1, "digger": 2, "walker": 1})


func test_no_spot_is_inside_two_clusters_aggro_radii() -> void:
	var arena: TestArena = _arena()
	var radius: float = Tuning.globals.cluster_aggro_radius
	var cs: Array[EncounterCluster] = arena.clusters()
	for i: int in cs.size():
		for j: int in range(i + 1, cs.size()):
			for a: Enemy in cs[i].members:
				for b: Enemy in cs[j].members:
					assert_float(a.global_position.distance_to(b.global_position)).is_greater(2.0 * radius)


func test_start_area_is_outside_every_aggro_radius() -> void:
	var arena: TestArena = _arena()
	var radius: float = Tuning.globals.cluster_aggro_radius
	var spots: Array[Vector2] = [
		(arena.get_node("PlayerRig") as Node2D).global_position,
		(arena.get_node("Campfire") as Node2D).global_position,
		# Standing just right of the dummy to punch it.
		(arena.get_node("TrainingDummy") as Node2D).global_position + Vector2(40, 0),
	]
	for c: EncounterCluster in arena.clusters():
		for e: Enemy in c.members:
			for spot: Vector2 in spots:
				assert_float(e.global_position.distance_to(spot)).is_greater(radius)


func test_every_member_stands_on_floor() -> void:
	var arena: TestArena = _arena()
	for c: EncounterCluster in arena.clusters():
		for e: Enemy in c.members:
			var cell: Vector2i = arena.ground.local_to_map(arena.ground.to_local(e.global_position))
			assert_vector(arena.ground.get_cell_atlas_coords(cell)).is_equal(PlaceholderTileset.FLOOR)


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


func test_walking_up_to_cluster_a_wakes_only_a() -> void:
	var arena: TestArena = _arena()
	await _physics_frames(2)
	var p: Player = arena.get_node("PlayerRig") as Player
	var shielded: Enemy = arena.get_node("ClusterA/Shielded") as Enemy
	p.global_position = shielded.global_position - Vector2(180, 0)
	await _physics_frames(3)
	assert_bool(arena.cluster(&"A").is_aggroed()).is_true()
	assert_bool(arena.cluster(&"B").is_aggroed()).is_false()
	assert_bool(arena.cluster(&"C").is_aggroed()).is_false()


func test_wipe_resets_every_cluster() -> void:
	var arena: TestArena = _arena()
	await _physics_frames(2)
	var p: Player = arena.get_node("PlayerRig") as Player
	var a: EncounterCluster = arena.cluster(&"A")
	var b: EncounterCluster = arena.cluster(&"B")
	a.aggro()
	_kill(a.members[0])
	for e: Enemy in b.members.duplicate():
		_kill(e)
	assert_bool(b.is_cleared()).is_true()
	_wipe(p)
	assert_vector(p.global_position).is_equal(p.spawn_position)
	for c: EncounterCluster in arena.clusters():
		assert_bool(c.is_aggroed()).is_false()
		assert_bool(c.is_cleared()).is_false()
		for e: Enemy in c.members:
			assert_bool(e.dormant).is_true()
	assert_int(a.living_members().size()).is_equal(4)
	assert_int(b.living_members().size()).is_equal(4)


func test_campfire_rest_resets_every_cluster() -> void:
	var arena: TestArena = _arena()
	await _physics_frames(3)
	var p: Player = arena.get_node("PlayerRig") as Player
	var c: EncounterCluster = arena.cluster(&"C")
	for e: Enemy in c.members.duplicate():
		_kill(e)
	assert_bool(c.is_cleared()).is_true()
	p.global_position = (arena.get_node("Campfire") as Node2D).global_position + Vector2(20, 0)
	await _physics_frames(3)
	assert_bool(p.try_interact()).is_true()
	assert_bool(c.is_cleared()).is_false()
	assert_int(c.living_members().size()).is_equal(4)


func test_a_reset_cluster_can_be_cleared_again() -> void:
	var arena: TestArena = _arena()
	var a: EncounterCluster = arena.cluster(&"A")
	var count: Array = _counter(a.cluster_cleared)
	for e: Enemy in a.members.duplicate():
		_kill(e)
	arena.reset_encounters()
	for e: Enemy in a.members.duplicate():
		_kill(e)
	assert_int(count[0]).is_equal(2)


# --- training dummy ---

func test_dummy_takes_hits_and_never_dies() -> void:
	var arena: TestArena = _arena()
	var d: TrainingDummy = arena.get_node("TrainingDummy") as TrainingDummy
	var results: Array = []
	d.damaged.connect(func(r: DamageResult) -> void: results.append(r))
	d.receive_hit(_hit(18.0))
	assert_float(results[0].final_damage).is_equal(18.0)
	assert_float(results[0].matchup_mult).is_equal(1.0)
	d.receive_hit(_hit(5000.0))
	assert_bool(d.alive).is_true()
	assert_bool(d.is_targetable()).is_true()
	assert_float(d.health.current).is_equal(d.health.max_hp)
	await _physics_frames(2)
	assert_bool(is_instance_valid(d)).is_true()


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


func test_dummy_is_in_no_cluster() -> void:
	var arena: TestArena = _arena()
	var d: TrainingDummy = arena.get_node("TrainingDummy") as TrainingDummy
	assert_bool(d.is_in_group(&"enemies")).is_true()
	for c: EncounterCluster in arena.clusters():
		assert_bool(c.members.has(d)).is_false()


# --- wipe fade ---

func test_wipe_fades_from_black() -> void:
	var p: Player = _player(Vector2.ZERO)
	assert_object(p.wipe_fade).is_not_null()
	assert_bool(p.wipe_fade.get_parent() == p.get_node("HUD")).is_true()
	assert_bool(p.wipe_fade.visible).is_false()
	_wipe(p)
	assert_bool(p.wipe_fade.visible).is_true()
	assert_float(p.wipe_fade.modulate.a).is_equal(1.0)
	_run_player(p, 18)  # 0.3 s
	assert_float(p.wipe_fade.modulate.a).is_equal_approx(0.5, 0.02)
	_run_player(p, 20)
	assert_bool(p.wipe_fade.visible).is_false()
	assert_bool(p.wipe_fade.is_playing()).is_false()


func test_each_player_has_its_own_fade() -> void:
	var p1: Player = _player(Vector2.ZERO)
	var p2: Player = _player(Vector2(100, 0))
	p2.player_index = 2
	_wipe(p1)
	assert_bool(p1.wipe_fade.visible).is_true()
	assert_bool(p2.wipe_fade.visible).is_false()
