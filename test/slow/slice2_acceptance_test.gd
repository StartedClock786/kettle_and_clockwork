extends GdUnitTestSuite
## Slice 2 chunk 11: acceptance (plan section 6, chunk 11).
##
## Part 1, the economy loop: from a New Game, the scripted play clears all 8
## Test Field clusters, plays both Audit Notices, catches the Loot Runner,
## walks back to camp and buys at the Gunsmith. It runs for 20 loot seeds
## with the challenges won (all three required upgrades plus Wide Volley)
## and for the same 20 without them (the three required upgrades), and
## checks the final wallet against the loot actually dropped.
##
## Part 2, persistence: the same run, quitting and continuing between every
## step, ends in exactly the save of the uninterrupted run, and every
## Continue restores exactly what the quit saved.
##
## Part 3, the cap: kill count 95, ten kills; the bark (at 90) is already
## fired, the phase turns at 101, kills 101-105 pay no Shard and no
## material, and OVER QUOTA slams down once.
##
## Part 4, 2P-readiness: two rigs share one wallet, one kill count and one
## Shard tally; source scans for single-player assumptions in src/economy
## and src/world, for cluster centres, and for held-button attack repeats.
##
## The loop runs in the real region scenes through SceneRouter (gates,
## Campfire menu, Audit posts, Runner spawner, Gunsmith shop) with time
## stepped by hand: no real-time waits. Kills go through each enemy's real
## death path, credited to the player; the one-press-per-attack combat that
## lands them is proven per cluster type by the chunk 0b, 7 and 8 scripted
## fights. The loot RNG is reseeded from (seed, step) at the start of every
## step, so a run with quits draws exactly what the uninterrupted run draws
## (RNG state is not saved, plan section 3 rule 5).

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const DT: float = 1.0 / 60.0
const K := PickupRules.Kind
const CS := ChallengeRules.State

const CLUSTERS: Array[StringName] = [&"1", &"2", &"3", &"4", &"5", &"6", &"7", &"8"]
const C4: StringName = &"test_field_c4"
const C6: StringName = &"test_field_c6"
const R2: StringName = &"gs_ricochet_2"
const R3: StringName = &"gs_ricochet_3"
const HEAVY: StringName = &"gs_heavy_rounds"
const WIDE: StringName = &"gs_wide_volley"
const REQUIRED: Array[StringName] = [R2, HEAVY, R3]

## 20 loot seeds (plan: "at least 20 different loot seeds").
const SEEDS: Array[int] = [
	1, 2, 3, 5, 8, 13, 21, 34, 55, 89,
	144, 233, 377, 610, 987, 1597, 2584, 4181, 6765, 10946,
]
## Seed for the cap test: kills 101-105 drop four poops with it, so
## "OVER QUOTA once" is a real check (asserted as a precondition).
const CAP_SEED: int = 1111

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D
var _rng: RandomNumberGenerator
## The coins' own generator (Slice 4.5), seeded with the other one.
var _coin_rng: RandomNumberGenerator
var _seed: int = 0
var _step_no: int = 0
## Run options: persist = quit and continue between steps.
var _persist: bool = false
## Gear Scrap dropped by kills, counted from the directors' kill_recorded.
var _material_drops: int = 0
## Every Continue: [state saved at the quit, state after Continue].
var _reloads: Array = []


func before_test() -> void:
	_dir = create_temp_dir("slice2_acc_%d" % Time.get_ticks_usec())
	_host = auto_free(Node2D.new())
	add_child(_host)
	_rng = RandomNumberGenerator.new()
	_coin_rng = RandomNumberGenerator.new()
	_coin_rng.seed = 1
	_gs = _new_game_state()
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, _host)
	add_child(_router)
	_router.scene_changed.connect(_on_scene_changed)
	_material_drops = 0
	_reloads = []
	_step_no = 0


func after_test() -> void:
	SaveStoreTestHelper.remove_tree(_dir)
	Tuning.load_all()
	# These tests load hundreds of scenes without letting a frame pass. One
	# frame between tests frees them and empties the engine's message queue,
	# which otherwise fills up over the file and aborts the run.
	await get_tree().process_frame


# --- world helpers ---

func _new_game_state() -> Node:
	var gs: Node = GAME_STATE.new()
	gs.configure(SaveStore.new(_dir))
	gs.set_rng(_rng)
	gs.set_coin_rng(_coin_rng)
	add_child(gs)
	return gs


func _region() -> Region:
	return _router.current_region()


func _p(index: int = 1) -> Player:
	return _region().player(index)


func _field_state() -> RegionState:
	return _gs.region(WorldMap.TEST_FIELD)


func _director() -> LootDirector:
	return _region().loot_director()


## Every scene the router shows is stepped by hand, and its kills counted.
func _on_scene_changed(scene: Node) -> void:
	var region: Region = scene as Region
	if region == null:
		return
	for p: Player in region.players():
		p.set_physics_process(false)
		p.speech_bubble.auto_step = false
	var director: LootDirector = region.loot_director()
	if director != null:
		director.auto_step = false
		director.kill_recorded.connect(_on_kill_recorded)
	for ch: AuditChallenge in region.challenges():
		ch.auto_step = false
	if region.runner_spawner() != null:
		region.runner_spawner().auto_step = false
	var beats: CapBeats = region.get_node_or_null(^"CapBeats") as CapBeats
	if beats != null:
		beats.auto_step = false


func _on_kill_recorded(_k: int, _drop: LootCurve.Drop, material: bool) -> void:
	if material:
		_material_drops += 1


## Starts a step: with persist on, quit and Continue first; then reseed the
## loot RNG from (seed, step).
func _begin_step() -> void:
	if _persist and _step_no > 0:
		_quit_and_continue()
	_step_no += 1
	_rng.seed = hash([_seed, _step_no])
	_coin_rng.seed = hash([_seed, _step_no, "coins"])


## Quit (the window's close request: GameState saves, the director sweeps
## and saves again), then a fresh GameState continues from the file and the
## router starts the game at the respawn Campfire.
func _quit_and_continue() -> void:
	_gs.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	_region().propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
	var saved: Dictionary = SaveCodec.to_dict(_gs.data)
	var on_disk: Dictionary = SaveCodec.to_dict(SaveStore.new(_dir).read().data)
	_gs.end_game()
	_gs.queue_free()
	_gs = _new_game_state()
	assert_bool(_gs.continue_game()).is_true()
	_router.configure(_gs, _host)
	_router.start_game()
	_reloads.append([saved, on_disk, SaveCodec.to_dict(_gs.data)])


## Interact at a Campfire and pick [param item] in its menu.
func _campfire(campfire_id: StringName, item: String) -> void:
	var fire: Campfire = _region().campfire(campfire_id)
	_p().global_position = fire.global_position + Vector2(0, 24)
	fire.interact(_p())
	var menu: CampfireMenu = _p().modal as CampfireMenu
	assert_object(menu).is_not_null()
	assert_bool(menu.select_item(item)).is_true()
	menu.choose()
	if item == "Rest":
		menu.choose()  # Wake at: the current phase (Slice 4 section 2)


## To a Campfire the way a player gets there: in the same scene by walking
## (a placement), otherwise through the gate between the two regions.
func _go_to_campfire(campfire_id: StringName) -> void:
	var scene_id: StringName = WorldMap.campfire_scene(campfire_id)
	if _router.current_scene_id != scene_id:
		var spawn: StringName = &"west_entry" if scene_id == WorldMap.TEST_FIELD else &"east_entry"
		_router.go_to(scene_id, spawn)
	_router.travel_to_campfire(campfire_id)


func _tick(delta: float) -> void:
	for ch: AuditChallenge in _region().challenges():
		ch.step(delta)
	for c: EncounterCluster in _region().clusters():
		c.step()
	_director().step(delta)


## Challenge time passing while nobody moves or kills.
func _dither(seconds: float) -> void:
	var t: float = 0.0
	while t < seconds - 1e-9:
		for ch: AuditChallenge in _region().challenges():
			ch.step(DT)
		t += DT


func _make_active(p: Player, hero_id: StringName) -> void:
	if p.active_hero_id() != hero_id:
		p.party.request_swap()
	p.party.tick(10.0)
	assert_str(String(p.active_hero_id())).is_equal(String(hero_id))


func _nearest_member(c: EncounterCluster, from: Vector2) -> Vector2:
	var best: Vector2 = Vector2.INF
	for q: Vector2 in c.living_positions():
		if best == Vector2.INF or from.distance_to(q) < from.distance_to(best):
			best = q
	return best


## Walks player 1 from the middle lane (above or below the cluster) toward
## its nearest member in 4 px steps, checking notices and aggro every step,
## until it wakes. [param hero_for_notice]: the hero the player swaps to
## when the notice card shows (empty: no swap).
func _approach(id: StringName, hero_for_notice: StringName = &"") -> void:
	var c: EncounterCluster = _region().cluster(id)
	var p: Player = _p()
	var mid: float = _region().world_size().y / 2.0
	var from := Vector2(c.global_position.x, mid)
	var to: Vector2 = _nearest_member(c, from)
	var steps: int = ceili(from.distance_to(to) / 4.0)
	for s: int in range(0, steps + 1):
		p.global_position = from.lerp(to, float(s) / steps)
		_tick(0.0)
		if hero_for_notice != &"" and p.notice_card.is_card_showing():
			_make_active(p, hero_for_notice)
		if c.is_aggroed():
			return
	fail("cluster %s never woke" % id)


## Kills every living member of the cluster as player 1, one after the
## other through the real death path.
func _fight(id: StringName) -> void:
	for e: Enemy in _region().cluster(id).living_members():
		e.last_hit_source = _p()
		e.health.damage(e.health.current)
		e.call(&"_die")
		_tick(DT)


## Lets the drops land, then walks onto every Shard, Core and Gear Scrap.
## Health at full HP stays on the ground (section 4.3) and goes on leaving.
func _collect() -> void:
	for i: int in 15:
		_director().step(DT)
	for pickup: Pickup in _director().pickups():
		if not pickup.is_valuable():
			continue
		_p().global_position = pickup.global_position
		for i: int in 3:
			_director().step(DT)
	for pickup: Pickup in _director().pickups():
		assert_bool(pickup.is_valuable()).override_failure_message(
				"a valuable pickup was left on the ground").is_false()


# --- the scripted run ---

## The whole loop from a New Game. Returns the GameState it ends with.
func _play(seed_value: int, win_challenges: bool, persist: bool) -> Node:
	_seed = seed_value
	_persist = persist
	_step_no = 0
	_gs.new_game()
	_router.start_game()
	assert_str(String(_router.current_scene_id)).is_equal(String(WorldMap.CAMP))

	# Camp -> east gate -> Test Field, discover the Field Campfire and rest.
	_begin_step()
	_router.go_to(WorldMap.TEST_FIELD, &"west_entry")
	_campfire(WorldMap.FIELD_CAMPFIRE, "Rest")
	assert_str(String(_gs.data.respawn_campfire)).is_equal("field")

	# The eight clusters, left to right.
	for id: StringName in CLUSTERS:
		_begin_step()
		_go_to_campfire(WorldMap.FIELD_CAMPFIRE)
		var hero: StringName = &""
		if id == &"6" and win_challenges:
			hero = &"gunslinger"
		_approach(id, hero)
		if id == &"4" and not win_challenges:
			_dither(26.0)  # stands and dithers past the 25 s limit
		_fight(id)
		_collect()
		if win_challenges:
			if id == &"4":
				assert_int(_region().challenge(C4).state()).is_equal(CS.SUCCEEDED)
			elif id == &"6":
				assert_int(_region().challenge(C6).state()).is_equal(CS.SUCCEEDED)
		elif id == &"4" or id == &"6":
			assert_int(_region().challenge(C4 if id == &"4" else C6).state()).is_equal(CS.FAILED)
		if id == &"6":
			_make_active(_p(), &"brute")

	# The Loot Runner: run him down and pick up his Core.
	_begin_step()
	_go_to_campfire(WorldMap.FIELD_CAMPFIRE)
	var runner: LootRunner = _region().loot_runner()
	assert_object(runner).is_not_null()
	_p().global_position = runner.global_position + Vector2(20, 0)
	runner.last_hit_source = _p()
	runner.health.damage(runner.health.current)
	runner.call(&"_die")
	_collect()
	assert_bool(_field_state().runner_caught).is_true()

	# Back to camp and the Gunsmith, one purchase per step.
	# Slice 4.5: stall level 2 before Ricochet III, from the run's own purse.
	var wish: Array[StringName] = [R2, HEAVY, GunsmithShop.STALL_ROW, R3]
	wish.append(WIDE)
	for id: StringName in wish:
		_begin_step()
		_go_to_campfire(WorldMap.CAMP_CAMPFIRE)
		var stall: GunsmithStall = _region().gunsmith_stall()
		_p().global_position = stall.global_position + Vector2(0, 30)
		var shop: GunsmithShop = stall.interact(_p())
		assert_object(shop).is_not_null()
		assert_bool(shop.select_id(id)).is_true()
		var can: bool = shop.row_state(id) == ShopRules.RowState.AVAILABLE
		assert_bool(shop.choose()).is_equal(can)
		shop.back()
	return _gs


## Checks the end state of a run against what the loot actually paid.
## Returns a failure description, or "" if all is well.
func _check_end_state(gs: Node, win_challenges: bool) -> String:
	var problems: Array[String] = []
	var state: RegionState = gs.region(WorldMap.TEST_FIELD)
	var w: Wallet = gs.wallet()
	if state.kill_count != 42:
		problems.append("kill count %d" % state.kill_count)
	if state.shards_dropped < 26 or state.shards_dropped > 32:
		problems.append("kills paid %d Shards (smoothing says 26 to 32)" % state.shards_dropped)
	if state.clusters_first_cleared.size() != 8:
		problems.append("first clears %s" % [state.clusters_first_cleared])
	if not state.runner_caught:
		problems.append("Runner not caught")
	var won: int = 2 if win_challenges else 0
	if state.challenges_completed.size() != won:
		problems.append("challenges %s" % [state.challenges_completed])
	for id: StringName in REQUIRED:
		if not gs.upgrades.is_owned(id):
			problems.append("%s not bought" % id)
	if gs.data.stall_level(&"gunsmith") != 2:
		problems.append("stall level %d" % gs.data.stall_level(&"gunsmith"))
	var wide: bool = gs.upgrades.is_owned(WIDE)
	if wide != win_challenges:
		problems.append("Wide Volley owned: %s" % wide)
	var shards_in: int = state.shards_dropped + won * Tuning.loot.challenge_shards
	var cores_in: int = shards_in / 10 + 1  # + the Runner's Core
	var bought: int = 3 + (1 if wide else 0)
	if w.cores != cores_in - bought:
		problems.append("Cores %d, expected %d" % [w.cores, cores_in - bought])
	if w.shards != shards_in % 10:
		problems.append("Shards %d, expected %d" % [w.shards, shards_in % 10])
	if w.material(Wallet.BRASS_SCRAP) != 8 + _material_drops - 7:
		problems.append("Gear Scrap %d, expected %d" % [
			w.material(Wallet.BRASS_SCRAP), 8 + _material_drops - 7])
	if w.material(Wallet.WAX_SEAL) != won - (1 if wide else 0):
		problems.append("Wax Seal %d" % w.material(Wallet.WAX_SEAL))
	# Everything above is also what is on disk.
	if SaveCodec.to_dict(SaveStore.new(_dir).read().data) != SaveCodec.to_dict(gs.data):
		problems.append("the save on disk differs from the live state")
	return "" if problems.is_empty() else ", ".join(problems)


## Runs the loop for every seed in [constant SEEDS] and collects failures.
func _play_every_seed(win_challenges: bool) -> void:
	var failures: Array[String] = []
	var cores_before_shop: Array[int] = []
	for seed_value: int in SEEDS:
		before_test()
		_play(seed_value, win_challenges, false)
		var problem: String = _check_end_state(_gs, win_challenges)
		if problem != "":
			failures.append("seed %d: %s" % [seed_value, problem])
		var state: RegionState = _field_state()
		var won: int = 2 if win_challenges else 0
		cores_before_shop.append((state.shards_dropped + won * Tuning.loot.challenge_shards) / 10 + 1)
		after_test()
	assert_array(failures).override_failure_message("\n".join(failures)).is_empty()
	prints("Cores before the shop, challenges %s:" % win_challenges, cores_before_shop)


# --- part 1: the economy loop ---

func test_economy_loop_buys_every_upgrade_for_20_seeds_with_both_challenges() -> void:
	_play_every_seed(true)


func test_economy_loop_buys_the_three_required_upgrades_for_20_seeds_without_challenges() -> void:
	_play_every_seed(false)


func test_one_run_in_detail() -> void:
	var gs: Node = _play(SEEDS[0], true, false)
	assert_str(_check_end_state(gs, true)).is_empty()
	# Ends in camp, owning the four upgrades in the order bought, and the
	# Gunslinger's stats show them.
	assert_str(String(_router.current_scene_id)).is_equal(String(WorldMap.CAMP))
	assert_array(gs.upgrades.owned).is_equal([R2, HEAVY, R3, WIDE])
	var kit: GunslingerKit = _p().kits[1] as GunslingerKit
	assert_int(kit.resolver().int_value(UpgradeStats.MAX_BOUNCES)).is_equal(3)
	assert_float(kit.resolver().value(UpgradeStats.SHOT_DAMAGE)).is_equal_approx(12.0, 0.0001)
	assert_int(kit.resolver().int_value(UpgradeStats.VOLLEY_COUNT)).is_equal(7)
	# The ledger tells the story without a number.
	var ledger: Array[String] = CampfireMenu.ledger_lines(gs.data)
	var text: String = "\n".join(ledger)
	assert_str(text).contains("Test Field").contains("Plentiful") \
			.contains("apprehended").contains("2 of 2")
	assert_str(text).not_contains("42")


# --- part 2: persistence ---

func _persistence_matches(seed_value: int, win_challenges: bool) -> void:
	_play(seed_value, win_challenges, false)
	var straight: Dictionary = SaveCodec.to_dict(_gs.data)
	var straight_drops: int = _material_drops
	after_test()
	before_test()
	_play(seed_value, win_challenges, true)
	assert_str(_check_end_state(_gs, win_challenges)).is_empty()
	# One quit-and-continue before every step after the first.
	assert_int(_reloads.size()).is_equal(_step_no - 1)
	for r: Array in _reloads:
		assert_dict(r[1] as Dictionary).override_failure_message(
				"the file differs from the state at the quit").is_equal(r[0] as Dictionary)
		assert_dict(r[2] as Dictionary).override_failure_message(
				"Continue did not restore the save").is_equal(r[0] as Dictionary)
	assert_int(_material_drops).is_equal(straight_drops)
	assert_dict(SaveCodec.to_dict(_gs.data)).is_equal(straight)


func test_quitting_and_continuing_between_every_step_ends_in_the_identical_state() -> void:
	_persistence_matches(SEEDS[1], true)


func test_persistence_also_holds_without_challenges() -> void:
	_persistence_matches(SEEDS[2], false)


func test_a_continue_lands_at_the_last_rested_campfire_with_full_hp_and_clusters_back() -> void:
	_seed = SEEDS[3]
	_gs.new_game()
	_router.start_game()
	_router.go_to(WorldMap.TEST_FIELD, &"west_entry")
	_campfire(WorldMap.FIELD_CAMPFIRE, "Rest")
	_approach(&"1")
	_fight(&"1")
	_p().take_damage(30.0)
	_quit_and_continue()
	assert_str(String(_router.current_scene_id)).is_equal(String(WorldMap.TEST_FIELD))
	var fire: Vector2 = _region().spawn_marker(&"field_fire").global_position
	assert_vector(_p().global_position).is_equal(fire)
	var slot: HeroSlot = _p().party.active_slot()
	assert_float(slot.health.current).is_equal(slot.health.max_hp)
	assert_int(_region().cluster(&"1").living_members().size()).is_equal(3)
	assert_int(_field_state().kill_count).is_equal(3)
	assert_array(_field_state().clusters_first_cleared).contains_exactly([&"1"])


# --- part 3: the cap ---

func test_cap_from_kill_95_bark_already_fired_phase_turns_at_101_no_loot_after_over_quota_once() -> void:
	_rng.seed = CAP_SEED
	_gs.new_game()
	_router.start_game()
	_router.go_to(WorldMap.TEST_FIELD, &"field_fire")
	_rng.seed = CAP_SEED
	# F1: Set kill count 95.
	_gs.set_kill_count(WorldMap.TEST_FIELD, 95, Tuning.loot.apply_to(), Tuning.loot.bark_kill)
	assert_bool(_field_state().bark_fired).is_true()
	var beats: CapBeats = _region().get_node(^"CapBeats") as CapBeats
	var barks: Array = []
	beats.barked.connect(func(_p: Player, line: String) -> void: barks.append(line))
	var stamps: Array[String] = []
	beats.stamped.connect(func(s: WorldStamp) -> void: stamps.append(s.text))
	var log: Array = []
	_director().kill_recorded.connect(func(k: int, drop: LootCurve.Drop, material: bool) -> void:
		log.append([k, drop, material, _field_state().shards_dropped,
			"\n".join(CampfireMenu.ledger_lines(_gs.data))]))
	# Ten kills from the first clusters, as the player fighting through.
	var kills: int = 0
	for id: StringName in CLUSTERS:
		var c: EncounterCluster = _region().cluster(id)
		for e: Enemy in c.living_members():
			if kills == 10:
				break
			e.last_hit_source = _p()
			e.health.damage(e.health.current)
			e.call(&"_die")
			kills += 1
		if kills == 10:
			break
	assert_int(log.size()).is_equal(10)
	assert_int(_field_state().kill_count).is_equal(105)
	assert_array(barks).is_empty()
	var poops: int = 0
	var dropped_at_100: int = -1
	for entry: Array in log:
		var k: int = entry[0]
		var ledger: String = entry[4]
		if k <= 100:
			assert_str(ledger).contains("Thinning").not_contains("Picked Clean")
			if k == 100:
				dropped_at_100 = entry[3]
		else:
			assert_str(ledger).contains("Picked Clean")
			assert_int(entry[1]).override_failure_message("kill %d dropped a Shard" % k) \
					.is_not_equal(LootCurve.Drop.SHARD)
			assert_bool(entry[2]).override_failure_message("kill %d dropped a material" % k) \
					.is_false()
			assert_int(entry[3]).is_equal(dropped_at_100)
			if entry[1] == LootCurve.Drop.POOP:
				poops += 1
		assert_str(ledger).not_contains(str(k))
	assert_int(poops).override_failure_message(
			"precondition: CAP_SEED must give at least two poops in kills 101-105").is_greater_equal(2)
	assert_array(stamps).is_equal(["OVER QUOTA"])
	assert_bool(_gs.data.flag(SaveData.FLAG_FIRST_POOP_SEEN)).is_true()
	# The Shard tally froze at kill 100: kills 101-105 put no Shard down.
	assert_int(_field_state().shards_dropped).is_equal(dropped_at_100)


# --- part 4: 2P-readiness ---

func test_two_rigs_share_one_wallet_one_kill_count_and_one_shard_tally() -> void:
	_rng.seed = 2222
	_gs.player_count = 2
	_gs.new_game()
	_router.start_game()
	_router.go_to(WorldMap.TEST_FIELD, &"field_fire")
	var p1: Player = _p(1)
	var p2: Player = _p(2)
	assert_object(p2).is_not_null()
	var dropped: Array[int] = []
	for id: StringName in [&"1", &"2"]:
		var by: Player = p1 if id == &"1" else p2
		for e: Enemy in _region().cluster(id).living_members():
			e.last_hit_source = by
			e.health.damage(e.health.current)
			e.call(&"_die")
	# One count and one tally for both players' kills.
	assert_int(_field_state().kill_count).is_equal(8)
	assert_array(_gs.data.region_ids()).contains_exactly([WorldMap.TEST_FIELD])
	var shard_pickups: int = 0
	for pickup: Pickup in _director().pickups():
		if pickup.kind == K.SHARD:
			shard_pickups += 1
	assert_int(_field_state().shards_dropped).is_equal(shard_pickups)
	# Each player picks up half the valuables; they land in one wallet.
	for i: int in 15:
		_director().step(DT)
	var turn: int = 0
	var by_player: Dictionary = {1: 0, 2: 0}
	_director().pickup_collected.connect(func(_pk: Pickup, who: Player) -> void:
		by_player[who.player_index] = int(by_player[who.player_index]) + 1)
	for pickup: Pickup in _director().pickups():
		if not pickup.is_valuable():
			continue
		var who: Player = p1 if turn % 2 == 0 else p2
		var other: Player = p2 if who == p1 else p1
		other.global_position = Vector2(200, 200)
		who.global_position = pickup.global_position
		for i: int in 3:
			_director().step(DT)
		turn += 1
	assert_int(by_player[1]).is_greater(0)
	assert_int(by_player[2]).is_greater(0)
	var w: Wallet = _gs.wallet()
	assert_int(w.cores * 10 + w.shards).is_equal(_field_state().shards_dropped)
	# Players hold no wallet of their own.
	for prop: Dictionary in p1.get_property_list():
		assert_str(String(prop["name"])).not_contains("wallet_data")
		assert_bool(prop["name"] == "wallet" or prop["name"] == "shards" or prop["name"] == "cores") \
				.is_false()
	# Both see the same Gear Scrap for a first clear by either.
	assert_int(w.material(Wallet.BRASS_SCRAP)).is_greater_equal(2)


## Every .gd file under [param dir], recursively.
func _scripts(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for sub: String in DirAccess.get_directories_at(dir):
		out.append_array(_scripts(dir.path_join(sub)))
	for file: String in DirAccess.get_files_at(dir):
		if file.ends_with(".gd"):
			out.append(dir.path_join(file))
	return out


## The file without comments (from "#" to the end of each line; GDScript
## strings in this project never contain "#").
static func _code(text: String) -> String:
	var lines: PackedStringArray = text.split("\n")
	for i: int in lines.size():
		var hash_at: int = lines[i].find("#")
		if hash_at >= 0:
			lines[i] = lines[i].substr(0, hash_at)
	return "\n".join(lines)


## The Slice 1 single-player scans (slice1_acceptance_test.gd), extended to
## the Slice 2 folders.
const SINGLE_PLAYER_PATTERNS: Array[String] = [
	"get_first_node_in_group",
	"get_nodes_in_group\\(\\s*&?\"players\"\\s*\\)\\s*(\\[|\\.front\\(|\\.back\\(|\\.pick_random\\()",
	"\"p[12]_",
]


func _single_player_offenders(files: PackedStringArray) -> Array[String]:
	var offenders: Array[String] = []
	for pattern: String in SINGLE_PLAYER_PATTERNS:
		var regex := RegEx.create_from_string(pattern)
		for path: String in files:
			if regex.search(_code(FileAccess.get_file_as_string(path))) != null:
				offenders.append("%s: %s" % [path, pattern])
	return offenders


func test_slice2_folders_make_no_single_player_assumption() -> void:
	var files := PackedStringArray()
	for dir: String in ["res://src/economy", "res://src/world", "res://src/save"]:
		var found: PackedStringArray = _scripts(dir)
		assert_int(found.size()).override_failure_message("%s has no scripts" % dir).is_greater(0)
		files.append_array(found)
	assert_int(files.size()).is_greater_equal(10)
	assert_array(_single_player_offenders(files)).is_empty()


func test_single_player_scan_detects_an_offender() -> void:
	var dir: String = create_temp_dir("scan_%d" % Time.get_ticks_usec())
	var samples: Array[String] = [
		"var p = get_tree().get_first_node_in_group(&\"players\")",
		"var p = get_tree().get_nodes_in_group(&\"players\")[0]",
		"if Input.is_action_pressed(\"p1_attack\"):",
	]
	for i: int in samples.size():
		var path: String = dir.path_join("offender_%d.gd" % i)
		var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
		f.store_string(samples[i] + "\n")
		f.close()
		assert_array(_single_player_offenders(PackedStringArray([path]))).has_size(1)
	var clean: String = dir.path_join("clean.gd")
	var g: FileAccess = FileAccess.open(clean, FileAccess.WRITE)
	g.store_string("for p in get_tree().get_nodes_in_group(&\"players\"):\n\tp.flash_wallet(w)  # not \"p1_\"\n")
	g.close()
	assert_array(_single_player_offenders(PackedStringArray([clean]))).is_empty()
	SaveStoreTestHelper.remove_tree(dir)


## A cluster centre, in any form: a named centre or centroid, a cluster's own
## position used as the cluster's place, or member positions summed and
## divided by their count.
const CENTRE_PATTERNS: Array[String] = [
	"(?i)\\bcentroid",
	"(?i)cluster_?cent(er|re)",
	"(?i)(mean|average|avg)_?pos",
	"\\b\\w*cluster\\w*\\s*\\.\\s*(global_)?position\\b",
	"/\\s*(float\\()?\\s*\\w*(members|positions)\\w*\\s*\\.size\\(\\)",
]


func _centre_offenders(files: PackedStringArray) -> Array[String]:
	var offenders: Array[String] = []
	for pattern: String in CENTRE_PATTERNS:
		var regex := RegEx.create_from_string(pattern)
		for path: String in files:
			if regex.search(_code(FileAccess.get_file_as_string(path))) != null:
				offenders.append("%s: %s" % [path, pattern])
	return offenders


func test_no_source_file_computes_a_cluster_centre() -> void:
	var files: PackedStringArray = _scripts("res://src")
	assert_int(files.size()).is_greater(80)
	assert_array(_centre_offenders(files)).is_empty()
	# Every Slice 2 distance to a cluster goes through the per-member helper.
	var users: Array[String] = []
	for path: String in files:
		if _code(FileAccess.get_file_as_string(path)).contains("distance_to_nearest_member("):
			users.append(path.get_file())
	assert_array(users).contains(["audit_challenge.gd", "encounter_cluster.gd"])


func test_centre_scan_detects_an_offender() -> void:
	var dir: String = create_temp_dir("centre_%d" % Time.get_ticks_usec())
	var samples: Array[String] = [
		"var c = ClusterMath.centroid(points)",
		"var d = cluster_center.distance_to(p)",
		"var d = player.global_position.distance_to(cluster.global_position)",
		"var mid = sum / members.size()",
		"var mid = total / float(positions.size())",
		"var m = average_position(cluster)",
	]
	for i: int in samples.size():
		var path: String = dir.path_join("offender_%d.gd" % i)
		var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
		f.store_string(samples[i] + "\n")
		f.close()
		assert_array(_centre_offenders(PackedStringArray([path]))) \
				.override_failure_message("missed: %s" % samples[i]).is_not_empty()
	var clean: String = dir.path_join("clean.gd")
	var g: FileAccess = FileAccess.open(clean, FileAccess.WRITE)
	g.store_string("var d = cluster.distance_to_nearest_member(at)  # never a cluster centre\n")
	g.close()
	assert_array(_centre_offenders(PackedStringArray([clean]))).is_empty()
	SaveStoreTestHelper.remove_tree(dir)


## The kits (every HeroKit subclass under src/heroes). A basic attack may
## only start through AttackTrigger.update(attack_held, ...), which fires on
## a press edge (or a buffered press), never because the button is down.
func _kit_files() -> PackedStringArray:
	var out := PackedStringArray()
	for path: String in _scripts("res://src/heroes"):
		if FileAccess.get_file_as_string(path).contains("extends HeroKit"):
			out.append(path)
	return out


## What is wrong with [param code] as a kit: "" if every use of the held
## attack level goes into the trigger.
static func _held_attack_problem(code: String) -> String:
	var uses: int = RegEx.create_from_string("\\battack_held\\b").search_all(code).size()
	var signature: int = RegEx.create_from_string(
			"func\\s+step\\s*\\([^)]*\\battack_held\\b").search_all(code).size()
	var triggered: int = RegEx.create_from_string(
			"\\btrigger\\s*\\.\\s*update\\s*\\(\\s*attack_held\\b").search_all(code).size()
	if triggered == 0:
		return "no AttackTrigger.update(attack_held, ...)"
	if uses != signature + triggered:
		return "attack_held used outside the trigger (%d uses)" % uses
	if code.contains("is_action_pressed") or code.contains("Input."):
		return "reads input directly"
	return ""


func test_no_kit_repeats_a_basic_attack_while_the_button_is_held() -> void:
	var kits: PackedStringArray = _kit_files()
	# Every hero kit, however many the roster has (Brute and Gunslinger in
	# Slice 2, the Vampire from Slice 3 on).
	assert_int(kits.size()).is_greater_equal(2)
	for path: String in kits:
		var problem: String = _held_attack_problem(_code(FileAccess.get_file_as_string(path)))
		assert_str(problem).override_failure_message("%s: %s" % [path, problem]).is_empty()
	# The trigger itself fires on the edge: holding never fires twice.
	var trigger := AttackTrigger.new()
	var fired: int = 0
	var gap: float = 0.0
	for tick: int in 120:  # 2 s held
		if trigger.update(true, gap, 0.10):
			fired += 1
			gap = 0.45
		gap = maxf(0.0, gap - DT)
	assert_int(fired).is_equal(1)


func test_held_attack_scan_detects_an_offender() -> void:
	var ok: String = "func step(delta, aim, attack_held, skill_held):\n" \
			+ "\tif trigger.update(attack_held, slot.attack_cd.remaining, 0.1):\n\t\t_punch()\n"
	assert_str(_held_attack_problem(ok)).is_empty()
	var repeat: String = "func step(delta, aim, attack_held, skill_held):\n" \
			+ "\tif attack_held and slot.attack_cd.is_ready():\n\t\t_punch()\n"
	assert_str(_held_attack_problem(repeat)).is_not_empty()
	var both: String = ok + "\tif attack_held and slot.attack_cd.is_ready():\n\t\t_punch()\n"
	assert_str(_held_attack_problem(both)).is_not_empty()
	var direct: String = ok + "\tif Input.is_action_pressed(&\"x\"):\n\t\t_punch()\n"
	assert_str(_held_attack_problem(direct)).is_not_empty()
