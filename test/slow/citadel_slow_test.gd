extends GdUnitTestSuite
## Slice 3 chunk 17, the Citadel's slow checks (plan section 5, the fast test
## loop: tests of 1 s or more live in test/slow):
## - the scripted thorough clear (plan chunk 17 "Tests (layout)"): from a New
##   Game, every cluster and patrol of the Citadel woken and killed through
##   the real death path, the Loot Runner caught, every valuable pickup
##   walked onto; it must reach the kill-count target (80 to 100) and pay
##   enough Cores and Gear Scrap for the Gunsmith's three required upgrades.
##   Quests are not counted, and every Audit Notice is failed on purpose (the
##   worst case: notices pay Shards and a Wax Seal). Luck smoothing makes the
##   Shard total the same band for every seed; five seeds are run.
## - every door to an interior and back (moved from test/scene/citadel_test.gd
##   in chunk 17: with the combat content the walk through the gaol's door
##   and back takes over 1 s).

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const DT: float = 1.0 / 60.0
const CS := ChallengeRules.State
const SEEDS: Array[int] = [11, 2024, 31337, 4242, 90001]
## Slice 2 section 4.6: Ricochet II, Heavier Rounds, Ricochet III.
const REQUIRED: Array[StringName] = [&"gs_ricochet_2", &"gs_heavy_rounds", &"gs_ricochet_3"]

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D
var _rng: RandomNumberGenerator


func before_test() -> void:
	_dir = create_temp_dir("citadel_slow_%d" % Time.get_ticks_usec())
	_rng = RandomNumberGenerator.new()
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	_gs.set_rng(_rng)
	add_child(_gs)
	_host = auto_free(Node2D.new())
	add_child(_host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, _host)
	add_child(_router)


func after_test() -> void:
	SaveStoreTestHelper.remove_tree(_dir)


func _region() -> Region:
	return _router.current_region()


func _p() -> Player:
	return _region().player(1)


## A New Game's Citadel as it stands after the Vampire's rescue (chunk 18):
## the Garlic Keepers have arrived (they are withheld before, so a clear would
## miss them) and the ledge to the water gaol is open (the falls block its
## door before).
func _citadel() -> Region:
	_gs.new_game()
	_gs.data.set_flag(VampireRescue.ARRIVED_FLAG, true)
	_gs.data.set_flag(FallsCurtain.LEDGE_FLAG, true)
	_router.start_game()
	_router.go_to(WorldMap.CITADEL, WorldMap.CITADEL_ENTRY_SPAWN)
	return _region()


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


# --- the thorough clear ---

## Hands the region's clocks to the test: the director, the notices and the
## Runner wait for [method _tick].
func _take_clocks(r: Region) -> void:
	for p: Player in r.players():
		p.set_physics_process(false)
		p.speech_bubble.auto_step = false
	r.loot_director().auto_step = false
	for ch: AuditChallenge in r.challenges():
		ch.auto_step = false
	r.runner_spawner().auto_step = false


## One tick of the group in play: its aggro check, its notice and the loot.
## (Every other group is out of reach; ticking them all costs about 4 ms.)
func _tick(c: EncounterCluster, delta: float) -> void:
	for ch: AuditChallenge in _region().challenges():
		if ch.cluster == c:
			ch.step(delta)
	c.step()
	_region().loot_director().step(delta)


## Walks player 1 up to the group's nearest living member, from 260 px (its
## notice range) in 4 px steps, until it wakes.
func _wake(c: EncounterCluster) -> void:
	var to: Vector2 = c.living_positions()[0]
	var from: Vector2 = to + Vector2(0, 260)
	for s: int in 66:
		_p().global_position = from.lerp(to, s / 65.0)
		_tick(c, 0.0)
		if c.is_aggroed():
			return
	fail("%s never woke" % c.cluster_id())


## Kills every living member (the siege's later waves too) through the real
## death path, credited to player 1.
func _kill_all(c: EncounterCluster) -> int:
	var kills: int = 0
	while not c.living_members().is_empty():
		var e: Enemy = c.living_members()[0]
		e.last_hit_source = _p()
		e.health.damage(e.health.current)
		e.call(&"_die")
		kills += 1
		_tick(c, DT)
	return kills


## Lets the drops land, then walks onto every Shard, Core and Gear Scrap.
func _collect() -> void:
	var director: LootDirector = _region().loot_director()
	for i: int in 15:
		director.step(DT)
	for pickup: Pickup in director.pickups():
		if not pickup.is_valuable():
			continue
		_p().global_position = pickup.global_position
		for i: int in 3:
			director.step(DT)
	for pickup: Pickup in director.pickups():
		# One clear without buying pays more than the purse holds (Slice 4.5).
		if pickup.kind == PickupRules.Kind.COIN and _gs.wallet().coin_room() == 0:
			continue
		assert_bool(pickup.is_valuable()).override_failure_message(
				"a valuable pickup was left on the ground").is_false()


## Fails the group's Audit Notice the way a player would, before the kills.
func _fail_notice(c: EncounterCluster) -> void:
	for ch: AuditChallenge in _region().challenges():
		if ch.cluster != c:
			continue
		match ch.def.template:
			ChallengeDef.Template.TIME_LIMIT:
				for i: int in ceili((ch.def.seconds + 1.0) / 0.5):
					ch.step(0.5)
			ChallengeDef.Template.NO_DAMAGE:
				_p().hurt.emit(5.0)
			ChallengeDef.Template.HERO_ONLY:
				pass  # the Brute is active from the start
		assert_int(ch.state()).override_failure_message(String(ch.def.challenge_id)) \
			.is_equal(CS.FAILED)


## One thorough clear from a New Game. Returns the kills made.
func _thorough_clear(seed_value: int) -> int:
	_rng.seed = seed_value
	var r: Region = _citadel()
	_take_clocks(r)
	assert_str(String(_p().active_hero_id())).is_equal("brute")
	var kills: int = 0
	for c: EncounterCluster in r.clusters():
		_wake(c)
		_fail_notice(c)
		kills += _kill_all(c)
		assert_bool(c.is_cleared()).is_true()
		_collect()
	# The Loot Runner, run down wherever he spawned.
	var runner: LootRunner = r.loot_runner()
	assert_object(runner).is_not_null()
	_p().global_position = runner.global_position + Vector2(20, 0)
	runner.last_hit_source = _p()
	runner.health.damage(runner.health.current)
	runner.call(&"_die")
	_collect()
	return kills


func test_a_thorough_clear_reaches_the_kill_target_and_pays_for_the_required_upgrades() -> void:
	for seed_value: int in SEEDS:
		var kills: int = _thorough_clear(seed_value)
		var state: RegionState = _gs.region(WorldMap.CITADEL)
		assert_int(kills).is_equal(91)
		assert_int(state.kill_count).is_equal(kills)
		assert_int(state.kill_count).is_between(80, 100)
		assert_bool(state.runner_caught).is_true()
		# 12 clusters pay their first-clear Gear Scrap; patrols pay none.
		assert_int(state.clusters_first_cleared.size()).is_equal(12)
		assert_int(state.challenges_completed.size()).is_equal(0)
		# Smoothing: kills 1 to 91 pay the expected 53.4 Shards within 3.
		assert_int(state.shards_dropped).is_between(51, 56)
		var w: Wallet = _gs.wallet()
		prints("chunk 17 thorough clear, seed", seed_value, ": kills", kills, "Cores", w.cores,
			"Shards", w.shards, "Gear Scrap", w.material(Wallet.BRASS_SCRAP))
		assert_int(w.cores).is_greater_equal(3)
		assert_int(w.material(Wallet.BRASS_SCRAP)).is_greater_equal(7)
		# Ricochet III waits for stall level 2, bought from the same purse.
		assert_bool(_gs.buy_stall_level(&"gunsmith")).is_true()
		for id: StringName in REQUIRED:
			assert_bool(_gs.buy_upgrade(id)).override_failure_message(String(id)).is_true()
		assert_int(_gs.wallet().material(Wallet.WAX_SEAL)).is_equal(0)


# --- doors (moved from citadel_test.gd) ---

func test_every_door_leads_to_an_existing_interior_and_back() -> void:
	var r: Region = _citadel()
	var doors: Dictionary = {}  # interior id -> [door position, spawn position]
	for gate: RegionGate in r.gates():
		if gate.target_scene == WorldMap.CAMP:
			continue
		doors[gate.target_scene] = gate.global_position
	# 41 interiors from the area doc plus the Great Tally Works (42).
	assert_int(doors.size()).is_equal(42)
	var interiors: Dictionary = {}
	for id: StringName in doors:
		assert_bool(WorldMap.has_scene(id)).override_failure_message(String(id)).is_true()
		var node: Node = (load(WorldMap.scene_path(id)) as PackedScene).instantiate()
		assert_bool(node is Region).is_true()
		assert_str(String((node as Region).region_id)).is_equal(String(id))
		assert_bool((node as Region).is_combat_region).is_false()
		var exits: Array = []
		for g: Node in node.find_children("*", "Area2D", true, false):
			if g is RegionGate:
				exits.append([(g as RegionGate).target_scene, (g as RegionGate).target_spawn])
		node.free()
		# Slice 4 chunk 15: the Works' hatch is a second gate, up into the
		# bell train (its own scene, whose exit leads back to the Works).
		if id == WorldMap.GREAT_TALLY_WORKS:
			var up: Array = [WorldMap.BELL_TRAIN, WorldMap.BELL_TRAIN_DOOR_SPAWN]
			assert_bool(exits.has(up)).is_true()
			exits.erase(up)
		assert_int(exits.size()).override_failure_message(String(id)).is_equal(1)
		assert_str(String(exits[0][0])).is_equal("citadel")
		interiors[id] = exits[0][1]
	for id: StringName in interiors:
		var back: SpawnMarker = r.spawn_marker(interiors[id] as StringName)
		assert_object(back).override_failure_message(String(id)).is_not_null()
		# Back out by its own door.
		assert_float(back.global_position.distance_to(doors[id] as Vector2)) \
			.override_failure_message(String(id)).is_less(100.0)
	# Through one door and back on foot.
	var gaol: RegionGate = r.get_node("Doors/WaterGaolDoor") as RegionGate
	await _frames(1)  # the physics space sees the new scene's bodies first
	_p().global_position = gaol.global_position
	await _frames(3)
	assert_str(String(_router.current_scene_id)).is_equal("water_gaol")
	var exit: RegionGate = _region().get_node("ExitGate") as RegionGate
	_p().global_position = exit.global_position
	await _frames(3)
	assert_str(String(_router.current_scene_id)).is_equal("citadel")
	assert_vector(_p().global_position) \
		.is_equal(_region().spawn_marker(&"water_gaol_door").global_position)
