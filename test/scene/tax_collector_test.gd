extends GdUnitTestSuite
## Slice 3 chunk 13 (plan section 4.11): the Clockwork Tax Collector in his
## arena, the Great Tally Works, with a real GameState and SceneRouter. The
## Lab Keep's door leads here and back; he waits dormant until a player walks
## in (or hits him), then the doors lock and the boss bar shows; phases at
## 66% and 33%; the 0.8 s slam for 24 in its circle; the coin fan; the ledger
## shield (60% from the front, broken for 6 s by a shield-breaking hit); the
## 2.0 s filing window at x1.5 without the shield; adds every 15 s, at most 4,
## never counted; the suction within 300 px only; FORECLOSED patches in phase
## 3 (10/s, at most 40% of the floor); a wipe resets everything; his death
## pays the Seal, 1 Core and the flag and is a DEFEAT quest event; re-entry
## shows only the ledger, with its gag line, and no rematch.
##
## The boss, the arena and the player have their own physics processing
## switched off, so only the ticks the test drives happen. A hit that must
## land waits a few physics frames for the hitbox to see its overlaps.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const DT: float = 1.0 / 60.0
const SETTLE: int = 3
const S := BossPhases.State

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	_dir = create_temp_dir("tax_collector_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	_host = auto_free(Node2D.new())
	add_child(_host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, _host)
	add_child(_router)


func after_test() -> void:
	SaveStoreTestHelper.remove_tree(_dir)
	Tuning.load_all()


# --- helpers ---

func _region() -> Region:
	return _router.current_region()


func _p1() -> Player:
	return _region().player(1)


func _boss() -> TaxCollector:
	return _region().get_node_or_null("TaxCollector") as TaxCollector


func _arena() -> BossArena:
	return _region().get_node("BossArena") as BossArena


## A New Game, then into the arena at its door, everything frozen.
func _enter(new_game: bool = true) -> Region:
	if new_game:
		_gs.new_game()
		_router.start_game()
	_router.go_to(WorldMap.GREAT_TALLY_WORKS, WorldMap.TALLY_WORKS_DOOR_SPAWN)
	var region: Region = _region()
	_arena()._setup()
	_arena().set_physics_process(false)
	for p: Player in region.players():
		p.set_physics_process(false)
	if _boss() != null:
		_boss().set_physics_process(false)
	return region


## Starts the fight with player 1 [param offset] from him, facing him.
func _fight(offset: Vector2 = Vector2(0, 150)) -> TaxCollector:
	var b: TaxCollector = _boss()
	_p1().global_position = b.global_position + offset
	_arena().start_fight()
	b.step(DT)
	return b


func _tick(ticks: int) -> void:
	for i: int in ticks:
		_boss().process_tick(DT)


## Ticks him until [param state]; returns the ticks it took (-1 if never).
func _until(state: S, limit: int = 2000) -> int:
	for i: int in limit:
		if _boss().phases.state == state:
			return i
		_boss().process_tick(DT)
	return -1


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _hp(p: Player) -> float:
	return p.party.active_slot().health.current


## A hit on him for [param damage] coming from [param from] (world).
func _hit(from: Vector2, damage: float, breaks: bool = false) -> Array[float]:
	var src: Node2D = auto_free(Node2D.new()) as Node2D
	_region().add_child(src)
	src.global_position = from
	var hb: Hitbox = auto_free(Hitbox.new()) as Hitbox
	hb.source = src
	hb.source_id = &"brute"
	hb.damage = damage
	hb.breaks_shield = breaks
	hb.shield_break_duration = 99.0
	var dealt: Array[float] = []
	var record: Callable = func(r: DamageResult) -> void: dealt.append(r.final_damage)
	_boss().damaged.connect(record)
	_boss().receive_hit(hb)
	_boss().damaged.disconnect(record)
	return dealt


func _wipe(p: Player) -> void:
	p.take_damage(99999.0)
	p.party.tick(1.0)
	p.take_damage(99999.0)


func _on_disk() -> SaveData:
	return SaveStore.new(_dir).read().data


func _point_blocked(at: Vector2) -> bool:
	var q := PhysicsPointQueryParameters2D.new()
	q.position = at
	q.collision_mask = CollisionLayers.WORLD
	q.collide_with_bodies = true
	return not _region().get_world_2d().direct_space_state.intersect_point(q, 1).is_empty()


# --- the arena and its door ---

## The Lab Keep keeps a door to the arena (Lab tests); since chunk 16 the
## arena's exit leads to the Citadel's Keep, by its own door to the arena.
func test_the_lab_keep_door_leads_to_the_arena_and_its_exit_to_the_citadel_keep() -> void:
	_gs.new_game()
	_router.start_game()
	_router.go_to(WorldMap.LAB, WorldMap.LAB_START_SPAWN)
	var door: RegionGate = _region().get_node("TallyWorksDoor") as RegionGate
	assert_str(String(door.target_scene)).is_equal("great_tally_works")
	assert_object(_region().spawn_marker(door.target_spawn)).is_null()
	# The Lab's arena door is behind the Lab's Tax Office gate.
	var keep_gate: TaxOfficeGate = _region().get_node("LabKeepGate") as TaxOfficeGate
	assert_float(door.global_position.y).is_less(keep_gate.global_position.y)
	_router.go_to(door.target_scene, door.target_spawn)
	assert_str(String(_region().region_id)).is_equal("great_tally_works")
	assert_bool(_region().is_combat_region).is_false()
	var exit: RegionGate = _region().get_node("ExitGate") as RegionGate
	assert_str(String(exit.target_scene)).is_equal("citadel")
	assert_str(String(exit.target_spawn)).is_equal("keep_tally")
	_router.go_to(exit.target_scene, exit.target_spawn)
	assert_str(String(_region().region_id)).is_equal("citadel")
	var at: Vector2 = _region().spawn_marker(&"keep_tally").global_position
	var citadel_door: RegionGate = _region().get_node("TallyWorksDoor") as RegionGate
	assert_str(String(citadel_door.target_scene)).is_equal("great_tally_works")
	assert_float(at.distance_to(citadel_door.global_position)).is_less(100.0)
	# Inside the Keep: north of the Tax Office gate.
	assert_float(at.y).is_less((_region().get_node("TaxOfficeGate") as Node2D).global_position.y)


func test_the_arena_is_30_by_20_tiles_and_he_uses_his_stats() -> void:
	_enter()
	assert_int(_region().cols).is_equal(30)
	assert_int(_region().rows).is_equal(20)
	var b: TaxCollector = _boss()
	assert_float(b.health.max_hp).is_equal(900.0)
	assert_float(b.health.current).is_equal(900.0)
	assert_bool(b.counts_for_loot).is_false()
	assert_bool(b.is_in_group(QuestDirector.BOSS_GROUP)).is_true()
	assert_int(b.collision_layer).is_equal(CollisionLayers.ENEMIES)


func test_he_waits_dormant_until_a_player_walks_in() -> void:
	_enter()
	var b: TaxCollector = _boss()
	var at: Vector2 = b.global_position
	_tick(120)
	assert_bool(b.dormant).is_true()
	assert_bool(b.phases.is_planted()).is_false()
	assert_vector(b.global_position).is_equal(at)
	assert_bool(_arena().is_fighting()).is_false()
	_arena()._physics_process(DT)
	assert_bool(_arena().is_fighting()).is_false()
	_p1().global_position = Vector2(480, 400)
	_arena()._physics_process(DT)
	assert_bool(_arena().is_fighting()).is_true()
	assert_bool(b.dormant).is_false()


func test_a_hit_on_him_starts_the_fight() -> void:
	_enter()
	_hit(_boss().global_position + Vector2(0, 300), 5.0)
	assert_bool(_arena().is_fighting()).is_true()
	assert_bool(_arena().doors_locked()).is_true()


func test_the_doors_lock_during_the_fight() -> void:
	_enter()
	var gate: RegionGate = _region().get_node("ExitGate") as RegionGate
	var bars: StaticBody2D = _region().get_node("DoorBars") as StaticBody2D
	await _frames(1)
	assert_bool(gate.monitoring).is_true()
	assert_bool(_point_blocked(bars.global_position)).is_false()
	_fight()
	await _frames(SETTLE)
	assert_bool(_arena().doors_locked()).is_true()
	assert_bool(gate.monitoring).is_false()
	assert_bool(_point_blocked(bars.global_position)).is_true()
	var entered: Array[bool] = []
	gate.entered_by.connect(func(_p: Player) -> void: entered.append(true))
	_p1().global_position = gate.global_position
	await _frames(SETTLE)
	assert_array(entered).is_empty()
	assert_str(String(_region().region_id)).is_equal("great_tally_works")


func test_the_boss_bar_shows_on_every_hud_during_the_fight() -> void:
	_enter()
	assert_int(get_tree().get_nodes_in_group(&"boss_bars").size()).is_equal(0)
	var b: TaxCollector = _fight()
	var bar: BossBar = _p1().get_node("HUD").get_node_or_null("BossBar") as BossBar
	assert_object(bar).is_not_null()
	assert_str(bar.title).is_equal(TaxCollector.DISPLAY_NAME)
	assert_float(bar.fraction()).is_equal(1.0)
	b.health.current = 450.0
	assert_float(bar.fraction()).is_equal(0.5)


# --- phases and actions ---

func test_phase_changes_at_66_and_33_percent() -> void:
	_enter()
	var b: TaxCollector = _fight()
	var seen: Array[int] = []
	b.phase_changed.connect(func(ph: int) -> void: seen.append(ph))
	b.health.current = 595.0
	_tick(1)
	assert_int(b.phases.phase).is_equal(1)
	b.health.current = 594.0
	_tick(1)
	assert_int(b.phases.phase).is_equal(2)
	b.health.current = 298.0
	_tick(1)
	assert_int(b.phases.phase).is_equal(2)
	b.health.current = 297.0
	_tick(1)
	assert_int(b.phases.phase).is_equal(3)
	assert_array(seen).is_equal([2, 3])


func test_the_slam_telegraphs_0_8_s_under_the_target_then_deals_24() -> void:
	_enter()
	var b: TaxCollector = _fight(Vector2(0, 160))
	var p: Player = _p1()
	assert_int(_until(S.SLAM_TELEGRAPH)).is_greater(0)
	assert_vector(b.slam_point).is_equal(p.global_position)
	var full: float = _hp(p)
	var ticks: int = _until(S.SLAM)
	assert_int(ticks).is_between(47, 49)
	await _frames(SETTLE)
	assert_float(full - _hp(p)).is_equal(24.0)


func test_stepping_out_of_the_slam_circle_dodges_it() -> void:
	_enter()
	var b: TaxCollector = _fight(Vector2(0, 160))
	var p: Player = _p1()
	_until(S.SLAM_TELEGRAPH)
	p.global_position = b.slam_point + Vector2(Tuning.tax_collector.slam_radius + 30.0, 0)
	var full: float = _hp(p)
	_until(S.SLAM)
	await _frames(SETTLE)
	assert_float(_hp(p)).is_equal(full)


func test_the_coin_fan_is_7_coins_across_70_degrees_toward_the_target() -> void:
	_enter()
	var b: TaxCollector = _fight(Vector2(0, 200))
	b.phases._slam_next = false
	var fired: Array = []
	b.coins_fired.connect(func(c: Array[EnemyBullet]) -> void: fired.append(c))
	_until(S.FAN_TELEGRAPH)
	_until(S.GAP)
	assert_array(fired).has_size(1)
	var coins: Array = fired[0]
	assert_int(coins.size()).is_equal(7)
	var first: Vector2 = (coins[0] as EnemyBullet).flight.direction
	var last: Vector2 = (coins[6] as EnemyBullet).flight.direction
	assert_float(rad_to_deg(absf(first.angle_to(last)))).is_equal_approx(70.0, 0.01)
	var mid: Vector2 = (coins[3] as EnemyBullet).flight.direction
	assert_float(rad_to_deg(absf(mid.angle_to(Vector2.DOWN)))).is_less(5.0)
	for c: EnemyBullet in coins:
		assert_float(c.damage).is_equal(8.0)
		assert_float(c.flight.speed).is_equal(220.0)
		assert_bool(c.enemy_bullet).is_true()
		assert_str(String(c.source_id)).is_equal("tax_collector")


func test_the_ledger_absorbs_60_percent_from_the_front_only() -> void:
	_enter()
	var b: TaxCollector = _fight(Vector2(0, 150))
	assert_vector(b.shield.facing).is_equal(Vector2.DOWN)
	assert_array(_hit(b.global_position + Vector2(0, 100), 100.0)).is_equal([40.0])
	assert_array(_hit(b.global_position + Vector2(0, -100), 100.0)).is_equal([100.0])
	assert_array(_hit(b.global_position + Vector2(100, 0), 100.0)).is_equal([100.0])
	assert_bool(b.stops_ricochet(Vector2.DOWN)).is_true()
	assert_bool(b.stops_ricochet(Vector2.UP)).is_false()


func test_his_ledger_stays_put_during_an_action_so_you_can_flank_him() -> void:
	_enter()
	var b: TaxCollector = _fight(Vector2(0, 150))
	_until(S.SLAM_TELEGRAPH)
	_p1().global_position = b.global_position + Vector2(0, -150)
	_tick(10)
	assert_vector(b.shield.facing).is_equal(Vector2.DOWN)
	assert_array(_hit(b.global_position + Vector2(0, -100), 100.0)).is_equal([100.0])
	# Between actions he turns to face you again.
	_until(S.GAP)
	_tick(1)
	assert_vector(b.shield.facing).is_equal(Vector2.UP)


func test_a_shield_breaking_hit_breaks_the_ledger_for_6_s() -> void:
	_enter()
	var b: TaxCollector = _fight(Vector2(0, 150))
	assert_array(_hit(b.global_position + Vector2(0, 100), 100.0, true)).is_equal([0.0])
	assert_bool(b.ledger_up()).is_false()
	assert_float(b.shield.broken_remaining).is_equal(6.0)
	assert_array(_hit(b.global_position + Vector2(0, 100), 100.0)).is_equal([100.0])
	b.dormant = true  # stand still, only the shield ticks
	_tick(359)
	assert_bool(b.ledger_up()).is_false()
	_tick(2)
	assert_bool(b.ledger_up()).is_true()


func test_filing_lasts_2_s_without_the_ledger_and_takes_x1_5() -> void:
	_enter()
	var b: TaxCollector = _fight(Vector2(0, 150))
	_until(S.FILING)
	assert_bool(b.is_filing()).is_true()
	assert_bool(b.ledger_up()).is_false()
	assert_bool(b.shield.is_broken()).is_false()
	assert_array(_hit(b.global_position + Vector2(0, 100), 100.0)).is_equal([150.0])
	var at: Vector2 = b.global_position
	var ticks: int = 0
	while b.phases.state == S.FILING and ticks < 300:
		assert_vector(b.global_position).is_equal(at)
		b.process_tick(DT)
		ticks += 1
	assert_int(ticks).is_between(119, 121)
	assert_bool(b.ledger_up()).is_true()
	_tick(1)
	assert_array(_hit(b.global_position + Vector2(0, 100), 100.0)).is_equal([40.0])


# --- phase 2 ---

func test_adds_come_every_15_s_at_most_4_alive_and_never_count() -> void:
	_enter()
	var b: TaxCollector = _fight()
	var kills: Array[int] = []
	_region().loot_director().kill_recorded.connect(
		func(k: int, _d: LootCurve.Drop, _m: bool) -> void: kills.append(k))
	b.health.current = 500.0
	_tick(1)
	assert_int(b.alive_adds()).is_equal(3)
	var points: Array[Vector2] = []
	for m: Node in _region().get_node("AddSpawns").get_children():
		points.append((m as Node2D).global_position)
	for add: Enemy in b.adds:
		assert_bool(add.counts_for_loot).is_false()
		assert_int(add.garlic).is_equal(GarlicRules.Kind.RING)
		assert_bool(add.dormant).is_false()
		assert_bool(points.has(add.global_position)).is_true()
		add.set_physics_process(false)
	b.adds[0].health.damage(999.0)
	b.adds[0]._die()
	assert_int(b.alive_adds()).is_equal(2)
	_tick(15 * 60 - 2)
	assert_int(b.adds.size()).is_equal(3)
	_tick(2)
	assert_int(b.alive_adds()).is_equal(4)
	for add: Enemy in b.adds:
		add.set_physics_process(false)
	_tick(15 * 60)
	assert_int(b.alive_adds()).is_equal(4)
	assert_array(kills).is_empty()
	assert_int(_gs.data.regions.size()).is_equal(0)


func test_the_suction_pulls_players_within_300_px_only() -> void:
	_enter()
	var b: TaxCollector = _fight()
	var p: Player = _p1()
	b.health.current = 500.0
	_tick(1)
	for add: Enemy in b.adds:
		add.set_physics_process(false)
	b.phases._actions_in_phase = 2
	assert_int(_until(S.SUCTION)).is_greater(0)
	b.global_position = Vector2(480, 300)
	p.global_position = Vector2(230, 300)  # 250 px
	_tick(60)
	assert_float(p.global_position.x).is_equal_approx(230.0 + 90.0, 0.5)
	assert_array(b.pulled).has_size(1)
	p.global_position = Vector2(129, 300)  # 351 px
	_tick(30)
	assert_float(p.global_position.x).is_equal(129.0)
	assert_array(b.pulled).is_empty()
	p.global_position = Vector2(230, 300)
	_until(S.GAP)
	var x: float = p.global_position.x
	_tick(30)
	assert_float(p.global_position.x).is_equal(x)


func test_no_suction_and_no_adds_in_phase_1() -> void:
	_enter()
	var b: TaxCollector = _fight()
	var pulls: Array[bool] = []
	for i: int in 60 * 40:
		b.process_tick(DT)
		if b.phases.state == S.SUCTION_TELEGRAPH or b.phases.state == S.SUCTION:
			pulls.append(true)
	assert_array(pulls).is_empty()
	assert_int(b.adds.size()).is_equal(0)


# --- phase 3 ---

func test_phase_3_slams_stamp_foreclosed_patches_that_deal_10_per_s() -> void:
	_enter()
	var b: TaxCollector = _fight(Vector2(0, 160))
	var p: Player = _p1()
	b.health.current = 200.0
	_tick(1)
	for add: Enemy in b.adds:
		add.set_physics_process(false)
	b.phases._actions_in_phase = 0
	b.phases._slam_next = true
	_until(S.SLAM_TELEGRAPH)
	p.global_position = b.slam_point + Vector2(200, 0)
	_until(S.SLAM)
	var grid: ForeclosureGrid = _arena().grid
	assert_int(grid.covered_count()).is_equal(4)
	assert_bool(grid.is_foreclosed(b.slam_point)).is_true()
	p.global_position = b.slam_point
	var full: float = _hp(p)
	for i: int in 60:
		_arena().tick_patches(DT)
	assert_float(full - _hp(p)).is_equal_approx(10.0, 0.001)
	p.global_position = b.slam_point + Vector2(200, 0)
	full = _hp(p)
	for i: int in 60:
		_arena().tick_patches(DT)
	assert_float(_hp(p)).is_equal(full)


func test_a_dash_over_a_patch_is_safe() -> void:
	_enter()
	_fight()
	var p: Player = _p1()
	_arena()._on_slammed(Vector2(304, 304), 3)
	p.global_position = Vector2(304, 304)
	var full: float = _hp(p)
	for i: int in 24:  # 0.4 s on the patch: no damage tick yet
		_arena().tick_patches(DT)
	assert_float(_hp(p)).is_equal(full)
	p.step(DT, Vector2.RIGHT, Vector2.ZERO, true)
	assert_bool(p.is_invulnerable()).is_true()
	p.global_position = Vector2(304, 304)
	for i: int in 8:  # the dash: past 0.5 s on the patch, still no damage
		_arena().tick_patches(DT)
	assert_float(_hp(p)).is_equal(full)


func test_slams_before_phase_3_stamp_nothing() -> void:
	_enter()
	var b: TaxCollector = _fight(Vector2(0, 160))
	b.health.current = 500.0
	_tick(1)
	for add: Enemy in b.adds:
		add.set_physics_process(false)
	b.phases._actions_in_phase = 0
	b.phases._slam_next = true
	_until(S.SLAM)
	assert_int(_arena().grid.covered_count()).is_equal(0)


func test_patches_never_cover_more_than_40_percent_of_the_floor() -> void:
	_enter()
	_fight()
	var grid: ForeclosureGrid = _arena().grid
	assert_int(grid.floor_count()).is_greater(400)
	for y: int in range(16, 640, 24):
		for x: int in range(16, 960, 24):
			_arena()._on_slammed(Vector2(x, y), 3)
			assert_float(grid.covered_fraction()).is_less_equal(0.4)
	assert_float(grid.covered_fraction()).is_greater(0.35)


# --- wipe, death and re-entry ---

func test_a_wipe_resets_the_fight() -> void:
	_enter()
	var b: TaxCollector = _fight(Vector2(0, 160))
	b.health.current = 200.0
	_tick(1)
	var adds: Array[Enemy] = b.adds.duplicate()
	assert_int(adds.size()).is_equal(3)
	_arena()._on_slammed(Vector2(300, 300), 3)
	assert_int(_arena().grid.covered_count()).is_equal(4)
	b.global_position = Vector2(700, 400)
	_wipe(_p1())
	assert_bool(_arena().is_fighting()).is_false()
	assert_float(b.health.current).is_equal(900.0)
	assert_int(b.phases.phase).is_equal(1)
	assert_bool(b.dormant).is_true()
	assert_vector(b.global_position).is_equal(b.start_position)
	assert_bool(b.ledger_up()).is_true()
	assert_int(_arena().grid.covered_count()).is_equal(0)
	assert_bool(_arena().doors_locked()).is_false()
	assert_int(_arena().boss_bars.size()).is_equal(0)
	for add: Enemy in adds:
		assert_bool(not is_instance_valid(add) or add.is_queued_for_deletion()).is_true()
	# The region sends the party to the last rested Campfire (camp).
	await _frames(SETTLE)
	assert_str(String(_region().region_id)).is_equal("camp")
	assert_bool(_gs.data.flag(BossArena.DEFEATED_FLAG)).is_false()
	_enter(false)
	assert_float(_boss().health.current).is_equal(900.0)
	assert_bool(_boss().dormant).is_true()


func test_his_death_pays_the_seal_one_core_and_the_flag() -> void:
	_enter()
	var b: TaxCollector = _fight()
	b.health.current = 300.0
	_tick(1)
	var adds: Array[Enemy] = b.adds.duplicate()
	var defeated: Array[StringName] = []
	b.defeated.connect(func(id: StringName) -> void: defeated.append(id))
	var cores: int = _gs.wallet().cores
	b.health.current = 1.0
	b.dormant = true
	_hit(b.global_position + Vector2(0, -100), 50.0)
	assert_bool(b.alive).is_false()
	assert_array(defeated).is_equal([&"tax_collector"])
	assert_bool(_gs.has_key_item(BossArena.SEAL)).is_true()
	assert_bool(_gs.data.flag(BossArena.DEFEATED_FLAG)).is_true()
	assert_bool(_on_disk().flag(BossArena.DEFEATED_FLAG)).is_true()
	assert_bool(_on_disk().key_items.has(BossArena.SEAL)).is_true()
	var pickups: Array[Pickup] = _region().loot_director().pickups()
	assert_int(pickups.size()).is_equal(1)
	assert_int(pickups[0].kind).is_equal(PickupRules.Kind.CORE)
	_region().sweep_loot()
	assert_int(_gs.wallet().cores).is_equal(cores + 1)
	assert_bool(_arena().is_won()).is_true()
	assert_bool(_arena().doors_locked()).is_false()
	assert_int(_arena().boss_bars.size()).is_equal(0)
	assert_bool((_region().get_node("Ledger") as BossLedger).shown).is_true()
	for add: Enemy in adds:
		assert_bool(not is_instance_valid(add) or add.is_queued_for_deletion()).is_true()
	var stamps: Array[String] = []
	for s: Node in get_tree().get_nodes_in_group(&"world_stamps"):
		stamps.append((s as WorldStamp).text)
	assert_array(stamps).contains(["PAID", BossArena.SEAL_TEXT])


func test_patches_vanish_when_he_dies() -> void:
	_enter()
	var b: TaxCollector = _fight()
	_arena()._on_slammed(Vector2(300, 300), 3)
	b.health.current = 1.0
	_hit(b.global_position + Vector2(0, -100), 50.0)
	assert_int(_arena().grid.covered_count()).is_equal(0)


func test_his_death_is_a_defeat_quest_event() -> void:
	var stage := QuestStageDef.new()
	stage.objective = QuestStageDef.Objective.DEFEAT
	stage.target_id = &"tax_collector"
	stage.short_text = "Beat him."
	var def := QuestDef.new()
	def.quest_id = &"quest_test_boss"
	def.display_name = "Test"
	def.stages = [stage]
	_gs.set_quest_defs([def] as Array[QuestDef])
	_enter()
	var b: TaxCollector = _fight()
	b.health.current = 1.0
	_hit(b.global_position + Vector2(0, -100), 50.0)
	assert_bool(_gs.quests.state.is_done(&"quest_test_boss")).is_true()


func test_he_is_not_counted_toward_the_kill_count() -> void:
	_enter()
	var kills: Array[int] = []
	_region().loot_director().kill_recorded.connect(
		func(k: int, _d: LootCurve.Drop, _m: bool) -> void: kills.append(k))
	var b: TaxCollector = _fight()
	b.health.current = 1.0
	_hit(b.global_position + Vector2(0, -100), 50.0)
	assert_array(kills).is_empty()


func test_reentry_after_the_win_shows_only_the_ledger_and_no_rematch() -> void:
	_enter()
	var b: TaxCollector = _fight()
	b.health.current = 1.0
	_hit(b.global_position + Vector2(0, -100), 50.0)
	_router.go_to(WorldMap.LAB, &"lab_keep")
	_enter(false)
	await _frames(1)
	assert_object(_boss()).is_null()
	assert_int(get_tree().get_nodes_in_group(&"enemies").size()).is_equal(0)
	assert_bool(_arena().is_won()).is_true()
	var ledger: BossLedger = _region().get_node("Ledger") as BossLedger
	assert_bool(ledger.shown).is_true()
	assert_bool(ledger.is_in_group(&"interactables")).is_true()
	_p1().global_position = Vector2(480, 400)
	_arena()._physics_process(DT)
	assert_bool(_arena().is_fighting()).is_false()
	assert_bool(_arena().doors_locked()).is_false()
	# Interact reads the gag line.
	var read: Array[Player] = []
	ledger.read_by.connect(func(p: Player) -> void: read.append(p))
	assert_bool(ledger.interact(_p1())).is_true()
	assert_array(read).is_equal([_p1()])
	assert_bool(_gs.has_key_item(BossArena.SEAL)).is_true()


func test_the_ledger_is_hidden_before_he_is_beaten() -> void:
	_enter()
	var ledger: BossLedger = _region().get_node("Ledger") as BossLedger
	assert_bool(ledger.shown).is_false()
	assert_bool(ledger.visible).is_false()
	assert_bool(ledger.is_in_group(&"interactables")).is_false()
	assert_bool(ledger.interact(_p1())).is_false()


func test_continue_after_the_win_keeps_him_beaten() -> void:
	_enter()
	var b: TaxCollector = _fight()
	b.health.current = 1.0
	_hit(b.global_position + Vector2(0, -100), 50.0)
	_router.go_to(WorldMap.LAB, &"lab_keep")
	assert_bool(_gs.continue_game()).is_true()
	_router.start_game()
	assert_bool(_gs.data.flag(BossArena.DEFEATED_FLAG)).is_true()
	assert_bool(_gs.has_key_item(BossArena.SEAL)).is_true()
	_enter(false)
	await _frames(1)
	assert_object(_boss()).is_null()


func test_he_targets_the_nearest_player() -> void:
	_gs.player_count = 2
	_enter()
	var b: TaxCollector = _boss()
	var p1: Player = _region().player(1)
	var p2: Player = _region().player(2)
	p2.set_physics_process(false)
	p1.global_position = b.global_position + Vector2(0, 250)
	p2.global_position = b.global_position + Vector2(-120, 0)
	_arena().start_fight()
	_until(S.SLAM_TELEGRAPH)
	assert_object(b.target).is_same(p2)
	assert_vector(b.slam_point).is_equal(p2.global_position)
	assert_int(_arena().boss_bars.size()).is_equal(2)


# --- F1 ---

func test_f1_give_seal_gives_the_seal_and_saves() -> void:
	_gs.new_game()
	_router.start_game()
	_router.go_to(WorldMap.LAB, WorldMap.LAB_START_SPAWN)
	var panel: TuningPanel = _region().get_node("TuningPanel") as TuningPanel
	assert_str(panel.give_seal_button.text).is_equal("Give Seal")
	panel.give_seal_button.pressed.emit()
	assert_bool(_gs.has_key_item(BossArena.SEAL)).is_true()
	assert_bool(_on_disk().key_items.has(BossArena.SEAL)).is_true()
	assert_bool(panel.give_seal()).is_false()
	assert_array(_gs.errand_lines()).contains(["Key items: Foreclosure Seal"])


func test_he_reads_his_values_live() -> void:
	_enter()
	var b: TaxCollector = _fight(Vector2(0, 160))
	Tuning.tax_collector.slam_damage = 30.0
	Tuning.tax_collector.slam_telegraph = 0.5
	var p: Player = _p1()
	_until(S.SLAM_TELEGRAPH)
	var full: float = _hp(p)
	assert_int(_until(S.SLAM)).is_between(29, 31)
	await _frames(SETTLE)
	assert_float(full - _hp(p)).is_equal(30.0)
	Tuning.tax_collector.shield_absorb = 0.5
	b.phases._timer = 0.0
	_until(S.GAP)
	_tick(1)
	assert_array(_hit(b.global_position + Vector2(0, 100), 100.0)).is_equal([50.0])
