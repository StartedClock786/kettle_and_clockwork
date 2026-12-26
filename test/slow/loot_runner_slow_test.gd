extends GdUnitTestSuite
## Slice 2 chunk 8 (plan section 4.7): the Loot Runner, the Panicked Tax
## Auditor, in the Test Field and as a target.
##
## Covered: three spawn points, each at least 400 px from every cluster
## member; a seeded pick at region load and again on every rest (one Runner
## at a time); spotting at 220 px and not 221; fleeing from the nearest of
## two players; the 2.2 s / 0.9 s rhythm and the 14 s escape in the scene;
## gone after an escape until a rest (also across leaving and coming back);
## never touching the kill count or the Shard tally, never waking a cluster;
## the first catch dropping a Core pickup and saving runner_caught, later
## catches dropping Health + Poop; the glint; a valid aim-assist, punch and
## ricochet target; he never fights back; and a solo Brute catching him from
## every spawn point within 30 s of simulated time with one press per punch.
##
## Field tests use their own GameState on a temporary save directory, a
## seeded loot RNG and their own SceneRouter under a host node, like the
## chunk 7 suite. The spawner, the Runner and the players are stepped by hand.
##
## Slow half: tests here take 1 s or more each. The rest of this suite is
## in test/scene/loot_runner_test.gd; tools/test.sh dev leaves this folder out.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const RIG: String = "res://scenes/player_rig.tscn"
const WALKER: String = "res://scenes/walker.tscn"
const RUNNER: String = "res://scenes/loot_runner.tscn"
const DT: float = 1.0 / 60.0
const SEED: int = 808
const S := RunnerBrain.State
const K := PickupRules.Kind
const ORIGIN: Vector2 = Vector2(400, 400)

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D
var _loot: LootTuning


func before_test() -> void:
	_dir = create_temp_dir("runner_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	_gs.set_rng(_seeded(SEED))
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


# --- helpers ---

static func _seeded(value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = value
	return rng


func _field(players: int = 1) -> Region:
	_gs.player_count = players
	_gs.new_game()
	_router.start_game()
	_enter(&"field_fire")
	return _region()


## Into the Test Field at [param spawn_id], everything stepped by hand.
func _enter(spawn_id: StringName) -> void:
	_router.go_to(WorldMap.TEST_FIELD, spawn_id)
	_quiet()


func _quiet() -> void:
	var director: LootDirector = _region().loot_director()
	director.auto_step = false
	director.loot = _loot
	for ch: AuditChallenge in _region().challenges():
		ch.auto_step = false
	_spawner().auto_step = false
	for p: Player in _region().players():
		p.set_physics_process(false)


func _region() -> Region:
	return _router.current_region()


func _spawner() -> RunnerSpawner:
	return _region().runner_spawner()


func _runner() -> LootRunner:
	return _region().loot_runner()


func _p(index: int = 1) -> Player:
	return _region().player(index)


func _state() -> RegionState:
	return _gs.region(WorldMap.TEST_FIELD)


func _rest_in_field() -> void:
	_region().rest_at(_region().campfire(&"field"))


func _counter(sig: Signal) -> Array:
	var calls: Array = []
	sig.connect(func(a: Variant = null, b: Variant = null) -> void: calls.append([a, b]))
	return calls


## Every Runner node in the field that is still about.
func _runner_nodes() -> Array[LootRunner]:
	var out: Array[LootRunner] = []
	for child: Node in _spawner().get_children():
		if child is LootRunner and not child.is_queued_for_deletion():
			out.append(child as LootRunner)
	return out


## Moves the Runner to [param at] (and makes it his home).
func _put_runner(at: Vector2) -> LootRunner:
	var r: LootRunner = _runner()
	r.place_at(at)
	return r


## Steps the spawner (the Runner) for [param seconds], players standing still.
func _wait(seconds: float) -> void:
	var t: float = 0.0
	while t < seconds - 1e-9:
		_spawner().step(DT)
		await get_tree().physics_frame
		t += DT


func _kill_runner() -> Vector2:
	var r: LootRunner = _runner()
	var at: Vector2 = r.global_position
	r.health.damage(r.health.current)
	r.call(&"_die")
	return at


func _kinds() -> Array:
	return _region().loot_director().pickups().map(func(p: Pickup) -> K: return p.kind)


# --- spotting and fleeing in the scene ---

func test_spotted_at_220_px_not_at_221() -> void:
	_field()
	var r: LootRunner = _put_runner(Vector2(1900, 640))
	r.runner_stats = Tuning.runner.duplicate() as RunnerStats
	r.runner_stats.wander_radius = 0.0  # stands on his spawn point
	_p().global_position = Vector2(1900, 640 + 221)
	await _wait(1.0)
	assert_vector(r.global_position).is_equal(Vector2(1900, 640))
	assert_int(r.state()).is_equal(S.IDLE)
	_p().global_position = r.global_position + Vector2(0, 220)
	await _wait(DT)
	assert_int(r.state()).is_equal(S.FLEEING)


func test_runs_2_2_s_at_175_then_stumbles_0_9_s_in_place() -> void:
	_field()
	var r: LootRunner = _put_runner(Vector2(1900, 640))
	_p().global_position = Vector2(1700, 640)
	await _wait(DT)  # spotted on this tick, ran one tick
	var start: Vector2 = r.global_position
	await _wait(1.0)
	assert_float(r.global_position.distance_to(start)).is_equal_approx(175.0, 0.5)
	await _wait(1.2 - DT)  # 2.2 s since spotted
	assert_int(r.state()).is_equal(S.STUMBLING)
	var stumble_at: Vector2 = r.global_position
	await _wait(0.85)
	assert_vector(r.global_position).is_equal(stumble_at)
	assert_int(r.state()).is_equal(S.STUMBLING)
	await _wait(0.05)  # 3.1 s
	assert_int(r.state()).is_equal(S.FLEEING)


func test_walls_stop_him_in_a_corner() -> void:
	_field()
	var r: LootRunner = _put_runner(_spawner().spawn_points()[0])  # (280, 160)
	_p().global_position = r.global_position + Vector2(120, 120)
	await _wait(2.0)
	# Fled up and left into the corner: inside the walls, near the corner.
	assert_float(r.global_position.x).is_less(80.0)
	assert_float(r.global_position.y).is_less(80.0)
	assert_float(r.global_position.x).is_greater(float(Region.TILE))
	assert_float(r.global_position.y).is_greater(float(Region.TILE))


# --- escaping ---

func test_escapes_at_14_s_with_no_drop_and_a_puff() -> void:
	_field()
	var r: LootRunner = _put_runner(Vector2(1900, 640))
	var escaped: Array = _counter(_spawner().runner_escaped)
	var kills: Array = _counter(_region().loot_director().kill_recorded)
	var at_escape: Array = []
	_spawner().runner_escaped.connect(func(gone: LootRunner) -> void:
		at_escape.append([gone.is_targetable(), gone.target_info().alive, gone.visible]))
	_p().global_position = Vector2(1900, 840)
	await _wait(13.9)
	assert_bool(r.brain.is_active()).is_true()
	assert_array(escaped).is_empty()
	await _wait(0.1 + DT)
	assert_int(escaped.size()).is_equal(1)
	assert_object(_runner()).is_null()
	assert_array(at_escape).is_equal([[false, false, false]])
	assert_bool(_gs.is_runner_escaped(WorldMap.TEST_FIELD)).is_true()
	assert_array(_kinds()).is_empty()
	assert_array(kills).is_empty()
	assert_int(_spawner().stamps().size()).is_equal(1)
	assert_bool(_state().runner_caught).is_false()


func test_after_escaping_he_stays_gone_across_leaving_and_coming_back_until_a_rest() -> void:
	_field()
	_put_runner(Vector2(1900, 640))
	_p().global_position = Vector2(1900, 840)
	await _wait(14.1)
	assert_object(_runner()).is_null()
	_router.go_to(WorldMap.CAMP, &"east_entry")
	_enter(&"west_entry")
	assert_object(_runner()).is_null()
	assert_array(_runner_nodes()).is_empty()
	_rest_in_field()
	assert_object(_runner()).is_not_null()
	assert_bool(_gs.is_runner_escaped(WorldMap.TEST_FIELD)).is_false()
	# A rest in camp brings him back too (user, 26 Dec 2026).
	_gs.runner_escaped[WorldMap.TEST_FIELD] = true
	_enter(&"west_entry")
	assert_object(_runner()).is_null()
	_router.go_to(WorldMap.CAMP, &"east_entry")
	_region().rest_at(_region().campfire(&"camp"))
	_enter(&"west_entry")
	assert_object(_runner()).is_not_null()


func test_he_never_wakes_a_cluster_even_fleeing_through_it_or_dying_in_it() -> void:
	_field()
	var c: EncounterCluster = _region().cluster(&"1")  # members around (760, 240)
	var r: LootRunner = _put_runner(Vector2(760, 420))
	_p().global_position = Vector2(760, 580)  # 160 px from him, 300 px from the cluster
	assert_float(c.distance_to_nearest_member(_p().global_position)).is_greater(200.0)
	for i: int in 60:
		_spawner().step(DT)
		c.step()
		await get_tree().physics_frame
	assert_float(c.distance_to_nearest_member(r.global_position)).is_less(200.0)
	assert_bool(c.is_aggroed()).is_false()
	_kill_runner()
	c.step()
	assert_bool(c.is_aggroed()).is_false()
	for m: Enemy in c.living_members():
		assert_bool(m.dormant).is_true()


# --- a valid target (outside the field) ---

func _rig(gunslinger: bool = false) -> Player:
	var p: Player = scene_runner(RIG).scene() as Player
	p.set_physics_process(false)
	p.global_position = ORIGIN
	if gunslinger:
		p.step(DT, Vector2.ZERO, Vector2.ZERO, false, true)
		p.party.swap_cd.reset()
	return p


func _lone_runner(offset: Vector2) -> LootRunner:
	var r: LootRunner = auto_free(load(RUNNER).instantiate()) as LootRunner
	r.auto_step = false
	add_child(r)
	r.place_at(ORIGIN + offset)
	return r


func _walker(offset: Vector2) -> Walker:
	var w: Walker = auto_free(load(WALKER).instantiate()) as Walker
	add_child(w)
	w.set_physics_process(false)
	w.global_position = ORIGIN + offset
	return w


func _drive(p: Player, ticks: int, attack: bool = false, aim: Vector2 = Vector2.ZERO) -> void:
	for i: int in ticks:
		p.step(DT, Vector2.ZERO, aim, false, false, attack, false)
		await get_tree().physics_frame


func test_a_ricochet_bounces_onto_him() -> void:
	var p: Player = _rig(true)
	var w: Walker = _walker(Vector2(120, 0))
	var r: LootRunner = _lone_runner(Vector2(120, 100))  # 100 px from the Walker
	await _drive(p, 1, true)
	await _drive(p, 70)
	assert_float(w.health.current).is_equal(30.0)
	assert_float(r.health.current).is_equal_approx(22.0, 0.0001)


func test_he_never_fights_back() -> void:
	var p: Player = _rig()
	var r: LootRunner = _lone_runner(Vector2(20, 0))
	var hp: float = p.party.active_slot().health.current
	for i: int in 300:
		r.step(DT)
		p.step(DT, Vector2.ZERO, Vector2.ZERO, false)
		await get_tree().physics_frame
	assert_float(p.party.active_slot().health.current).is_equal(hp)


# --- a solo Brute catches him, one press per punch ---

## The Brute chases from 300 px below the spawn point and punches (one press
## every other tick) whenever he is in reach, dashing when the gap is
## 60 to 160 px. Returns the seconds it took, or -1 if he got away.
func _chase_from(index: int, open_field: bool = false) -> float:
	_field()
	_rest_in_field()
	var r: LootRunner = _spawner().spawn(index)
	var p: Player = _p()
	var home: Vector2 = r.global_position
	var down: float = 300.0 if home.y < 640.0 else -300.0
	p.global_position = home + Vector2(0, down)
	if open_field:
		# Mid-field in the middle lane, the Brute 200 px west: he runs east
		# along the lane with nothing to trap him for 1500 px.
		r.place_at(Vector2(1300, 640))
		p.global_position = Vector2(1100, 640)
	var caught: Array = _counter(_spawner().runner_caught)
	var ticks: int = 0
	var press: int = 0
	while caught.is_empty() and ticks < 30 * 60 and _runner() != null:
		var to: Vector2 = r.global_position - p.global_position
		var dist: float = to.length()
		var attack: bool = false
		var dash: bool = false
		if dist <= 48.0:
			attack = press % 2 == 0
			press += 1
		elif dist <= 160.0 and dist >= 60.0:
			dash = true
		p.step(DT, to if dist > 30.0 else Vector2.ZERO, to, dash, false, attack, false)
		_spawner().step(DT)
		await get_tree().physics_frame
		ticks += 1
	return ticks / 60.0 if not caught.is_empty() else -1.0


func test_a_solo_brute_catches_him_from_the_west_spawn_within_30_s() -> void:
	var t: float = await _chase_from(0)
	prints("solo Brute catch from spawn 0:", t, "s")
	assert_float(t).is_between(0.0, 30.0)


func test_a_solo_brute_catches_him_from_the_east_top_spawn_within_30_s() -> void:
	var t: float = await _chase_from(1)
	prints("solo Brute catch from spawn 1:", t, "s")
	assert_float(t).is_between(0.0, 30.0)


func test_a_solo_brute_catches_him_from_the_east_bottom_spawn_within_30_s() -> void:
	var t: float = await _chase_from(2)
	prints("solo Brute catch from spawn 2:", t, "s")
	assert_float(t).is_between(0.0, 30.0)


func test_a_solo_brute_catches_him_in_the_open_middle_lane_within_14_s() -> void:
	var t: float = await _chase_from(0, true)
	prints("solo Brute catch in the open middle lane:", t, "s")
	assert_float(t).is_between(0.0, 14.0)


# --- spawn points ---

func test_the_field_has_three_spawn_points() -> void:
	_field()
	assert_int(_spawner().spawn_points().size()).is_equal(3)


func test_every_spawn_point_is_at_least_400_px_from_every_cluster_member() -> void:
	_field()
	var checked: int = 0
	for point: Vector2 in _spawner().spawn_points():
		for c: EncounterCluster in _region().clusters():
			for m: Enemy in c.living_members():
				assert_float(point.distance_to(m.global_position)) \
						.override_failure_message("spawn %s is %.1f px from a member of cluster %s"
							% [point, point.distance_to(m.global_position), c.cluster_id()]) \
						.is_greater_equal(400.0)
				checked += 1
	assert_int(checked).is_equal(3 * 42)


func test_every_spawn_point_is_inside_the_field_walls() -> void:
	_field()
	var size: Vector2 = _region().world_size()
	var tile: float = float(Region.TILE)
	for point: Vector2 in _spawner().spawn_points():
		assert_bool(point.x > tile and point.y > tile).is_true()
		assert_bool(point.x < size.x - tile and point.y < size.y - tile).is_true()


func test_no_spawn_point_is_spotted_from_the_main_path() -> void:
	_field()
	var path: Line2D = _region().get_node("MainPath") as Line2D
	var radius: float = Tuning.runner.spot_radius
	for i: int in path.points.size() - 1:
		var a: Vector2 = path.points[i]
		var b: Vector2 = path.points[i + 1]
		for point: Vector2 in _spawner().spawn_points():
			var nearest: Vector2 = Geometry2D.get_closest_point_to_segment(point, a, b)
			assert_float(point.distance_to(nearest)).is_greater(radius)


func test_the_camp_has_no_runner() -> void:
	_gs.new_game()
	_router.start_game()
	assert_object(_region().runner_spawner()).is_null()
	assert_object(_region().loot_runner()).is_null()


# --- spawning (seeded) ---

func test_he_spawns_at_region_load_at_the_seeded_spawn_point() -> void:
	_field()
	var expected: int = _seeded(SEED).randi_range(0, 2)
	var r: LootRunner = _runner()
	assert_object(r).is_not_null()
	assert_int(_spawner().spawn_index()).is_equal(expected)
	assert_vector(r.global_position).is_equal(_spawner().spawn_points()[expected])
	assert_int(r.state()).is_equal(S.IDLE)


func test_the_spawn_pick_follows_the_seed() -> void:
	var seen: Dictionary = {}
	for s: int in [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]:
		_gs.set_rng(_seeded(s))
		_field()
		var expected: int = _seeded(s).randi_range(0, 2)
		assert_int(_spawner().spawn_index()).is_equal(expected)
		seen[expected] = true
	assert_int(seen.size()).is_equal(3)  # every point gets used


func test_a_rest_respawns_him_at_the_next_seeded_point_and_only_one_is_about() -> void:
	_field()
	var mirror: RandomNumberGenerator = _seeded(SEED)
	mirror.randi_range(0, 2)  # the region-load pick
	var old: LootRunner = _runner()
	_rest_in_field()
	var expected: int = mirror.randi_range(0, 2)
	assert_object(_runner()).is_not_same(old)
	assert_int(_spawner().spawn_index()).is_equal(expected)
	assert_int(_runner_nodes().size()).is_equal(1)
	assert_int(_runner().state()).is_equal(S.IDLE)


func test_a_rest_brings_him_back_after_a_catch() -> void:
	_field()
	_kill_runner()
	assert_object(_runner()).is_null()
	_rest_in_field()
	assert_object(_runner()).is_not_null()
	assert_bool(_runner().alive).is_true()


func test_a_rest_brings_back_a_spotted_runner_idle_at_a_spawn_point() -> void:
	_field()
	_put_runner(Vector2(1900, 640))
	_p().global_position = Vector2(1900, 740)
	await _wait(0.5)
	assert_bool(_runner().brain.is_active()).is_true()
	_rest_in_field()
	assert_int(_runner().state()).is_equal(S.IDLE)
	assert_bool(_spawner().spawn_points().has(_runner().global_position)).is_true()


func test_leaving_and_coming_back_spawns_him_again_if_he_did_not_escape() -> void:
	_field()
	_router.go_to(WorldMap.CAMP, &"east_entry")
	_enter(&"west_entry")
	assert_object(_runner()).is_not_null()


func test_a_wipe_in_the_field_after_resting_there_respawns_him() -> void:
	_field()
	_rest_in_field()
	_kill_runner()
	assert_object(_runner()).is_null()
	_router.respawn_after_wipe()
	_quiet()
	assert_object(_runner()).is_not_null()


func test_flees_away_from_the_nearest_of_two_players() -> void:
	_field(2)
	var r: LootRunner = _put_runner(Vector2(1900, 640))
	_p(1).global_position = Vector2(1900, 640 - 200)  # above, farther
	_p(2).global_position = Vector2(1900 - 120, 640)  # left, nearer
	await _wait(0.5)
	var moved: Vector2 = r.global_position - Vector2(1900, 640)
	assert_float(moved.x).is_greater(80.0)  # ran right, away from player 2
	assert_float(absf(moved.y)).is_less(1.0)


func test_an_escape_is_session_only() -> void:
	_field()
	_gs.escape_runner(WorldMap.TEST_FIELD)
	_gs.save()
	_gs.continue_game()
	_router.start_game()
	_enter(&"west_entry")
	assert_object(_runner()).is_not_null()


# --- not loot, not a cluster ---

func test_catching_him_never_counts_a_kill_or_a_shard() -> void:
	_field()
	var kills: Array = _counter(_region().loot_director().kill_recorded)
	_kill_runner()
	_rest_in_field()
	_kill_runner()
	assert_int(_state().kill_count).is_equal(0)
	assert_int(_state().shards_dropped).is_equal(0)
	assert_array(kills).is_empty()


func test_he_is_in_no_cluster_and_does_not_count_for_loot() -> void:
	_field()
	var r: LootRunner = _runner()
	assert_bool(r.counts_for_loot).is_false()
	for c: EncounterCluster in _region().clusters():
		assert_bool(c.members.has(r)).is_false()
	assert_bool(r.is_in_group(&"enemies")).is_true()
	assert_int(r.collision_layer).is_equal(CollisionLayers.ENEMIES)


# --- drops ---

func test_the_first_catch_drops_one_core_and_saves_runner_caught() -> void:
	_field()
	var caught: Array = _counter(_spawner().runner_caught)
	assert_bool(_runner().glint).is_true()
	_kill_runner()
	assert_array(_kinds()).is_equal([K.CORE])
	assert_bool(_state().runner_caught).is_true()
	assert_bool(caught[0][1]).is_true()
	var on_disk: SaveDecodeResult = SaveStore.new(_dir).read()
	assert_bool(on_disk.data.region(WorldMap.TEST_FIELD).runner_caught).is_true()


func test_the_core_pickup_goes_into_the_wallet() -> void:
	_field()
	_kill_runner()
	assert_int(_gs.wallet().cores).is_equal(0)
	_region().sweep_loot()
	assert_int(_gs.wallet().cores).is_equal(1)
	assert_int(_gs.wallet().shards).is_equal(0)


func test_the_core_is_collected_by_walking_onto_it() -> void:
	_field()
	var at: Vector2 = _kill_runner()
	_p().global_position = at
	for i: int in 30:
		_region().loot_director().step(DT)
	assert_int(_gs.wallet().cores).is_equal(1)


func test_later_catches_drop_health_and_poop_and_no_core() -> void:
	_field()
	_kill_runner()
	_region().loot_director().sweep()
	_rest_in_field()
	var caught: Array = _counter(_spawner().runner_caught)
	assert_bool(_runner().glint).is_false()
	_kill_runner()
	var kinds: Array = _kinds()
	kinds.sort()
	var want: Array = [K.HEALTH, K.POOP]
	want.sort()
	assert_array(kinds).is_equal(want)
	assert_bool(caught[0][1]).is_false()
	assert_bool(_state().runner_caught).is_true()
	assert_int(_gs.wallet().cores).is_equal(1)


func test_the_first_catch_is_saved_across_a_reload() -> void:
	_field()
	_kill_runner()
	_gs.continue_game()
	_router.start_game()
	_enter(&"west_entry")
	assert_bool(_runner().glint).is_false()
	_kill_runner()
	assert_bool(_kinds().has(K.CORE)).is_false()


func test_the_ledger_reads_apprehended_after_the_first_catch() -> void:
	_field()
	var before: Array[String] = AuditLedger.lines(_gs.data, LootCurve.new(), {}, {})
	assert_bool("\n".join(before).contains("at large")).is_true()
	_kill_runner()
	var after: Array[String] = AuditLedger.lines(_gs.data, LootCurve.new(), {}, {})
	assert_bool("\n".join(after).contains("apprehended")).is_true()


func test_game_state_catch_runner_is_true_only_the_first_time() -> void:
	_gs.new_game()
	assert_bool(_gs.catch_runner(&"test_field")).is_true()
	assert_bool(_gs.catch_runner(&"test_field")).is_false()
	assert_bool(_gs.is_runner_caught(&"test_field")).is_true()
	assert_bool(_gs.is_runner_caught(&"elsewhere")).is_false()


func test_new_game_forgets_the_catch() -> void:
	_field()
	_kill_runner()
	_gs.new_game()
	assert_bool(_gs.is_runner_caught(WorldMap.TEST_FIELD)).is_false()


func test_a_lone_runner_has_30_hp_and_does_not_count() -> void:
	var r: LootRunner = _lone_runner(Vector2(100, 0))
	assert_float(r.health.current).is_equal(30.0)
	assert_bool(r.counts_for_loot).is_false()
	assert_str(String(r.enemy_id)).is_equal("runner")


func test_he_is_an_aim_assist_target() -> void:
	var p: Player = _rig()
	var r: LootRunner = _lone_runner(Vector2.from_angle(deg_to_rad(10)) * 120.0)
	var ids: Array = p.active_kit().enemy_targets().map(func(t: TargetInfo) -> int: return t.id)
	assert_bool(ids.has(r.get_instance_id())).is_true()
	var bent: Vector2 = p.active_kit().assisted(Vector2.RIGHT)
	assert_vector(bent).is_equal_approx((r.global_position - ORIGIN).normalized(),
			Vector2(0.001, 0.001))


func test_a_punch_picks_him_and_deals_18() -> void:
	Tuning.globals.aim_cone_half_angle = 0.0
	var p: Player = _rig()
	var r: LootRunner = _lone_runner(Vector2(36, 0))
	var brute: BruteKit = p.kits[0] as BruteKit
	assert_array(brute.punch_targets().map(func(t: TargetInfo) -> int: return t.id)) \
			.is_equal([r.get_instance_id()])
	await _drive(p, 1, true)
	await _drive(p, 20)
	assert_float(r.health.current).is_equal(12.0)
	assert_bool(r.alive).is_true()


func test_two_punches_catch_him() -> void:
	Tuning.globals.aim_cone_half_angle = 0.0
	var p: Player = _rig()
	var r: LootRunner = _lone_runner(Vector2(36, 0))
	r.set_physics_process(false)
	await _drive(p, 1, true)
	await _drive(p, 30)
	r.place_at(ORIGIN + Vector2(36, 0))  # undo the knockback
	await _drive(p, 1, true)
	await _drive(p, 20)
	assert_bool(r.alive).is_false()
	assert_int(r.state()).is_equal(S.CAUGHT)
