extends GdUnitTestSuite
## Slice 2 chunk 4 (plan sections 4.2 and 4.3): the LootDirector turns
## counted kills into drops (kill count, luck-smoothed primary drop, Shard
## tally, Brass Scrap roll), pickups hop, are pulled in and collected,
## Health heals and despawns, poop despawns, Shards never do and are swept
## into the wallet on rest, wipe, region exit and quit, and the wallet
## flashes on the triggering rig only.
##
## Every test uses its own GameState on a temporary save directory, its own
## SceneRouter (loading under a host node), its own seeded loot RNG and its
## own copy of the loot tuning. Pickups do not step themselves: tests drive
## time through [method LootDirector.step].
##
## Input half: the tests here press real actions. The rest of this suite is
## in test/scene/loot_test.gd; tools/test.sh dev leaves this folder out.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const WALKER: PackedScene = preload("res://scenes/walker.tscn")
const TICK: float = 1.0 / 60.0

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D
var _loot: LootTuning


func before_test() -> void:
	_dir = create_temp_dir("loot_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	_gs.set_rng(rng)
	add_child(_gs)
	_host = auto_free(Node2D.new())
	add_child(_host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, _host)
	add_child(_router)
	_loot = (load("res://src/data/loot_tuning.tres") as LootTuning).duplicate()


func after_test() -> void:
	SaveStoreTestHelper.remove_tree(_dir)


# --- helpers ---

## New Game, then into the Test Field at its Campfire, with this test's
## loot tuning and pickups that wait for [method _advance].
func _field(players: int = 1) -> Region:
	_gs.player_count = players
	_gs.new_game()
	_router.start_game()
	_router.go_to(WorldMap.TEST_FIELD, &"field_fire")
	var director: LootDirector = _director()
	director.loot = _loot
	director.auto_step = false
	return _region()


func _region() -> Region:
	return _router.current_region()


func _director() -> LootDirector:
	return _region().loot_director()


func _state() -> RegionState:
	return _gs.region(WorldMap.TEST_FIELD)


func _p(index: int = 1) -> Player:
	return _region().player(index)


## A Walker added to the region at [param at] (awake, outside any cluster).
func _walker(at: Vector2, counts: bool = true) -> Enemy:
	var w: Enemy = WALKER.instantiate() as Enemy
	w.counts_for_loot = counts
	_region().add_child(w)
	w.global_position = at
	return w


func _advance(seconds: float) -> void:
	var t: float = 0.0
	while t < seconds - 1e-9:
		_director().step(TICK)
		t += TICK


## Forces every primary drop to be a Shard (no smoothing, no material).
func _all_shards() -> void:
	_loot.luck_band = 0.0
	_loot.shard_chance_early = 1.0
	_loot.shard_chance_late = 1.0
	_loot.material_chance = 0.0


func test_a_real_punch_kill_drops_loot_that_flies_into_the_brute() -> void:
	_field()
	_all_shards()
	_director().auto_step = true
	var p: Player = _p()
	var w: Enemy = _walker(p.global_position + Vector2(30, 0))
	w.health.current = 1.0
	w.dormant = true  # stands still so the punch lands where aimed
	# One press of attack, then let physics run: the punch kills inside a
	# physics callback, and the Shard drops, lands and flies into the Brute.
	Input.action_press("p1_attack")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release("p1_attack")
	for i: int in 40:
		await get_tree().physics_frame
	assert_bool(w.alive).is_false()
	assert_int(_state().kill_count).is_equal(1)
	for i: int in 30:
		await get_tree().physics_frame
	assert_int(_gs.wallet().shards).is_equal(1)
	assert_array(_director().pickups()).is_empty()
