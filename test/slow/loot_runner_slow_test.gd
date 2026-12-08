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
	# A rest at camp does not bring back the field's Runner (chunk 3, veto 2).
	_router.go_to(WorldMap.CAMP, &"east_entry")
	_region().rest_at(_region().campfire(&"camp"))
	_enter(&"west_entry")
	assert_object(_runner()).is_null()
	_rest_in_field()
	assert_object(_runner()).is_not_null()
	assert_bool(_gs.is_runner_escaped(WorldMap.TEST_FIELD)).is_false()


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
