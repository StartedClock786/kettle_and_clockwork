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
## Tests of 0.2 s or more (16 Dec 2026 timing) are in test/slow/loot_runner_slow_test.gd;
## tools/test.sh dev leaves that folder out.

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


func test_walkers_ignore_him() -> void:
	var w: Walker = _walker(Vector2(100, 0))
	_lone_runner(Vector2(130, 0))
	w.step(DT)
	assert_object(w.target).is_null()  # no players: he is not a target for enemies
