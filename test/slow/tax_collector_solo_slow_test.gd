extends GdUnitTestSuite
## Slice 3 chunk 13 (plan section 6, chunk 13): solo-hero fights. The Brute
## alone, the Gunslinger alone and the Vampire alone (a party of one) each
## beat the Clockwork Tax Collector within 5 minutes of simulated time, with
## scripted play: one press per attack, the real kits, the real boss, his
## adds, coins, suction and FORECLOSED patches, all on real physics.
##
## Every tick still has a delta of exactly 1/60 s: the engine runs physics
## at 600 ticks per second with a time scale of 10, so the fight runs about
## ten times faster than real time without changing what any tick does.
##
## The bot (per tick): step out of a slam circle (dashing when it is about
## to land), step round him out of the coin fan's cone while he winds it up
## (close in), walk out of the suction, off FORECLOSED floor, fight an add
## that comes close, otherwise go for him, from behind when his ledger is up
## (the Gunslinger keeps her distance). Skills: the Brute charges his
## Shockwave at the ledger, the Gunslinger fires her fan, the Vampire bites
## when hurt.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const DT: float = 1.0 / 60.0
const SPEED_UP: int = 10
const LIMIT_TICKS: int = 5 * 60 * 60
const S := BossPhases.State

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D

var _old_tps: int
var _old_scale: float
var _old_steps: int

# Bot state.
var _p: Player
var _boss: TaxCollector
var _arena: BossArena
var _hero: StringName
var _ticks: int = 0
var _wiped: bool = false
var _attack_toggle: bool = false
var _skill_hold: int = 0
var _orbit: float = 1.0
var _lowest_hp: float = INF
var _max_phase: int = 1
var _boss_hp: float = 0.0


func before() -> void:
	_old_tps = Engine.physics_ticks_per_second
	_old_scale = Engine.time_scale
	_old_steps = Engine.max_physics_steps_per_frame


func after() -> void:
	Engine.physics_ticks_per_second = _old_tps
	Engine.time_scale = _old_scale
	Engine.max_physics_steps_per_frame = _old_steps


func before_test() -> void:
	_dir = create_temp_dir("boss_solo_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	_host = auto_free(Node2D.new())
	add_child(_host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, _host)
	add_child(_router)
	_ticks = 0
	_wiped = false
	_skill_hold = 0
	_lowest_hp = INF
	_max_phase = 1
	_boss_hp = 0.0


func after_test() -> void:
	Engine.physics_ticks_per_second = _old_tps
	Engine.time_scale = _old_scale
	Engine.max_physics_steps_per_frame = _old_steps
	if get_tree().physics_frame.is_connected(_bot_tick):
		get_tree().physics_frame.disconnect(_bot_tick)
	SaveStoreTestHelper.remove_tree(_dir)
	Tuning.load_all()


## Runs the fight for [param hero] alone. Returns the simulated seconds it
## took, or -1 for a wipe or the time limit.
func _solo(hero: StringName) -> float:
	_hero = hero
	_gs.new_game()
	_gs.recruit_hero(&"vampire")
	_gs.set_party(1, [hero] as Array[StringName])
	_router.start_game()
	_router.go_to(WorldMap.GREAT_TALLY_WORKS, WorldMap.TALLY_WORKS_DOOR_SPAWN)
	var region: Region = _router.current_region()
	_p = region.player(1)
	_boss = region.get_node("TaxCollector") as TaxCollector
	_arena = region.get_node("BossArena") as BossArena
	assert_array(_p.party_ids()).is_equal([hero])
	_p.set_physics_process(false)
	_p.wiped.connect(func() -> void: _wiped = true)
	Engine.max_physics_steps_per_frame = 64
	Engine.physics_ticks_per_second = 60 * SPEED_UP
	Engine.time_scale = float(SPEED_UP)
	get_tree().physics_frame.connect(_bot_tick)
	while not _wiped and is_instance_valid(_boss) and _boss.alive and _ticks < LIMIT_TICKS:
		await get_tree().physics_frame
	get_tree().physics_frame.disconnect(_bot_tick)
	Engine.physics_ticks_per_second = _old_tps
	Engine.time_scale = _old_scale
	var seconds: float = float(_ticks) * DT
	var won: bool = not _wiped and is_instance_valid(_boss) and not _boss.alive
	prints("solo", hero, "won" if won else "LOST", "in %.1f s" % seconds,
		"lowest HP %.0f" % _lowest_hp, "wiped" if _wiped else "",
		"phase reached %d" % _max_phase, "boss HP %.0f" % _boss_hp)
	return seconds if won else -1.0


func test_the_brute_alone_beats_him_within_5_minutes() -> void:
	var t: float = await _solo(&"brute")
	assert_float(t).is_between(1.0, 300.0)
	assert_bool(_gs.has_key_item(BossArena.SEAL)).is_true()


func test_the_gunslinger_alone_beats_him_within_5_minutes() -> void:
	var t: float = await _solo(&"gunslinger")
	assert_float(t).is_between(1.0, 300.0)
	assert_bool(_gs.has_key_item(BossArena.SEAL)).is_true()


func test_the_vampire_alone_beats_him_within_5_minutes() -> void:
	var t: float = await _solo(&"vampire")
	assert_float(t).is_between(1.0, 300.0)
	assert_bool(_gs.has_key_item(BossArena.SEAL)).is_true()


# --- the bot ---

func _bot_tick() -> void:
	if not is_instance_valid(_p) or not is_instance_valid(_boss) or not _boss.alive or _wiped:
		return
	_ticks += 1
	_max_phase = maxi(_max_phase, _boss.phases.phase)
	_boss_hp = _boss.health.current
	_lowest_hp = minf(_lowest_hp, _p.party.active_slot().health.current)
	var pos: Vector2 = _p.global_position
	var boss_pos: Vector2 = _boss.global_position
	var to_boss: Vector2 = boss_pos - pos
	var dist: float = to_boss.length()
	var st: S = _boss.phases.state
	var stats: TaxCollectorStats = Tuning.tax_collector
	var move := Vector2.ZERO
	var aim: Vector2 = to_boss
	var dash: bool = false
	var attack: bool = false
	var skill: bool = false
	var dodging: bool = false

	if st == S.SLAM_TELEGRAPH and pos.distance_to(_boss.slam_point) < stats.slam_radius + 20.0:
		var away: Vector2 = pos - _boss.slam_point
		if away.length() < 1.0:
			away = to_boss.orthogonal()
		move = away.normalized()
		dodging = true
		dash = _boss.phases.telegraph_progress() > 0.55 and _p.party.active_slot().dash.can_dash()
	elif st == S.FAN_TELEGRAPH and dist < 160.0:
		# His aim locked when the flourish began: get out of the 70 degree cone.
		move = to_boss.orthogonal().normalized() * _orbit
		dodging = true
	elif (st == S.SUCTION or st == S.SUCTION_TELEGRAPH) and dist < stats.suction_radius + 40.0:
		move = -to_boss.normalized()
		dodging = true
	elif _arena.grid != null and _arena.grid.is_foreclosed(pos):
		move = to_boss.normalized().rotated(0.6 * _orbit)
		dodging = true

	var add: Enemy = _nearest_add(pos, 110.0 if _hero == &"gunslinger" else 70.0)
	if add != null:
		aim = add.global_position - pos
		attack = true
		if not dodging:
			move = Vector2.ZERO if aim.length() < 40.0 or _hero == &"gunslinger" else aim.normalized()
			if _hero == &"gunslinger":
				move = -aim.normalized()
	elif not dodging:
		move = _approach(pos, to_boss, dist)
		attack = _in_range(dist)
	elif _in_range(dist):
		attack = true

	# One press per attack: the button goes down every other tick.
	_attack_toggle = not _attack_toggle
	attack = attack and _attack_toggle
	skill = _skill(dist, add != null)
	_p.step(DT, move, aim.normalized() if not aim.is_zero_approx() else Vector2.ZERO,
		dash, false, attack, skill)


func _approach(pos: Vector2, to_boss: Vector2, dist: float) -> Vector2:
	var want: float = 200.0 if _hero == &"gunslinger" else 36.0
	var radial: Vector2 = to_boss.normalized() * clampf((dist - want) / 40.0, -1.0, 1.0)
	# Get round his ledger while it is up and he is busy (facing locked).
	var front: bool = _boss.ledger_up() and _boss.shield.absorbs(-to_boss)
	var tangent := Vector2.ZERO
	if front or _hero == &"gunslinger":
		tangent = to_boss.orthogonal().normalized() * _orbit
		var near_wall: bool = pos.x < 72.0 or pos.x > 888.0 or pos.y < 72.0 or pos.y > 520.0
		if (near_wall and _ticks % 30 == 0) or _ticks % 600 == 0:
			_orbit = -_orbit
	return (radial + tangent).limit_length(1.0)


func _in_range(dist: float) -> bool:
	match _hero:
		&"gunslinger":
			return dist < 340.0
		&"brute":
			return dist < 60.0
	return dist < 48.0


func _skill(dist: float, add_near: bool) -> bool:
	var slot: HeroSlot = _p.party.active_slot()
	match _hero:
		&"brute":
			# Hold the Shockwave until it is charged, then let go near him.
			if _skill_hold > 0:
				_skill_hold += 1
				if _skill_hold > 54 and (dist < 110.0 or add_near):
					_skill_hold = 0
					return false
				return _skill_hold < 240
			if slot.skill_cd.is_ready() and (dist < 160.0 or add_near):
				_skill_hold = 1
				return true
			return false
		&"gunslinger":
			_skill_hold = 0 if _skill_hold > 0 else (1 if slot.skill_cd.is_ready() else 0)
			return _skill_hold > 0
		&"vampire":
			var hurt: bool = slot.health.current < slot.health.max_hp - 8.0
			if _skill_hold > 0:
				_skill_hold = 0
				return false
			if slot.skill_cd.is_ready() and (hurt or add_near) and dist < 56.0:
				_skill_hold = 1
				return true
	return false


func _nearest_add(pos: Vector2, within: float) -> Enemy:
	var best: Enemy = null
	var best_d: float = within
	for e: Enemy in _boss.adds:
		if not is_instance_valid(e) or not e.alive:
			continue
		var d: float = pos.distance_to(e.global_position)
		if d < best_d:
			best_d = d
			best = e
	return best
