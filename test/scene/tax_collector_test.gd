extends GdUnitTestSuite
## Slice 3 chunk 13 (plan section 4.11): the Clockwork Tax Collector in his
## arena, the Great Tally Works, with a real GameState and SceneRouter. The
## Lab Keep's door leads here and back; he waits dormant until a player walks
## in (or hits him), then the doors lock and the boss bar shows; phases at
## 66% and 33%; the 0.8 s slam for 24 in its circle; the coin fan; the ledger
## shield (60% from the front, broken for 6 s by a shield-breaking hit); the
## 2.0 s filing window at x1.5 without the shield; he fights alone (Tax
## Collector Rework Plan, chunk 0); the suction within 300 px only; FORECLOSED patches in phase
## 3 (10/s, at most 40% of the floor); a wipe resets everything; his death
## pays the Seal, 1 Core and the flag and is a DEFEAT quest event; re-entry
## shows only the ledger, with its gag line, and no rematch.
##
## The boss, the arena and the player have their own physics processing
## switched off, so only the ticks the test drives happen. A hit that must
## land waits a few physics frames for the hitbox to see its overlaps.
##
## Tests of 0.2 s or more (16 Dec 2026 timing) are in test/slow/tax_collector_slow_test.gd;
## tools/test.sh dev leaves that folder out.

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
	b.phases._round_index = 1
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


func test_the_arena_has_no_add_spawns_and_nobody_but_him() -> void:
	_enter()
	assert_object(_region().get_node_or_null("AddSpawns")).is_null()
	assert_array(get_tree().get_nodes_in_group(&"enemies")).is_equal([_boss()])


func test_the_ledger_is_hidden_before_he_is_beaten() -> void:
	_enter()
	var ledger: BossLedger = _region().get_node("Ledger") as BossLedger
	assert_bool(ledger.shown).is_false()
	assert_bool(ledger.visible).is_false()
	assert_bool(ledger.is_in_group(&"interactables")).is_false()
	assert_bool(ledger.interact(_p1())).is_false()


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
