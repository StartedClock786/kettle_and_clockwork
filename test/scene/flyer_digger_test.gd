extends GdUnitTestSuite
## Chunk 8: the Flyer and the Digger. Flyer: body and hurtbox at the ground
## shadow, sprite hovering above it, swoop. Digger: burrowed (invulnerable and
## untargetable, skipped by aim-assist and ricochet), 0.5 s telegraph, 2.5 s
## surfaced, at most one strike per surfacing. Matchup rows for both.
##
## Frozen enemies (physics processing off) only move when the test steps
## them. Tests that need real attacks run the enemy scene with its own physics.

const DT: float = 1.0 / 60.0
const RIG: String = "res://scenes/player_rig.tscn"
const WALKER: String = "res://scenes/walker.tscn"
const FLYER: String = "res://scenes/flyer.tscn"
const DIGGER: String = "res://scenes/digger.tscn"
const ORIGIN: Vector2 = Vector2(400, 400)
const FLYER_HP: float = 25.0
const DIGGER_HP: float = 35.0
const WALKER_HP: float = 40.0
const BRUTE_HP: float = 140.0
## Ticks from the first in-reach tick to surfacing: 1 to start + 30 (0.5 s).
const TO_SURFACE: int = 31
## Ticks a surfacing lasts (2.5 s).
const SURFACED_TICKS: int = 150


func after_test() -> void:
	Tuning.load_all()


func _physics_frames(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


## A frozen rig at ORIGIN. [param first] is the hero active from the start.
func _rig(first: StringName = &"brute") -> Player:
	var p: Player = scene_runner(RIG).scene() as Player
	p.set_physics_process(false)
	p.global_position = ORIGIN
	if first != &"brute":
		var ids: Array[StringName] = [first, &"brute"]
		p.setup_party(ids)
	return p


## A live player (own physics on, no input) at [param at].
func _add_player(at: Vector2) -> Player:
	var p: Player = auto_free(load(RIG).instantiate()) as Player
	add_child(p)
	p.global_position = at
	return p


func _frozen(path: String, offset: Vector2) -> Enemy:
	var e: Enemy = auto_free(load(path).instantiate()) as Enemy
	add_child(e)
	e.set_physics_process(false)
	e.global_position = ORIGIN + offset
	return e


func _flyer(offset: Vector2) -> Flyer:
	return _frozen(FLYER, offset) as Flyer


func _digger(offset: Vector2) -> Digger:
	return _frozen(DIGGER, offset) as Digger


func _walker(offset: Vector2) -> Walker:
	return _frozen(WALKER, offset) as Walker


## Puts a frozen Digger straight into its surfaced state (for targeting tests).
func _surface(d: Digger) -> void:
	d.burrow.state = BurrowCycle.State.SURFACED


## A bare hit from a source standing at [param from].
func _hit(target: Enemy, from: Vector2, damage: float, source_id: StringName = &"brute") -> void:
	var src: Node2D = auto_free(Node2D.new()) as Node2D
	add_child(src)
	src.global_position = from
	var hb: Hitbox = auto_free(Hitbox.new()) as Hitbox
	hb.source = src
	hb.source_id = source_id
	hb.damage = damage
	target.receive_hit(hb)


func _hit_from(source: StringName, damage: float) -> Hitbox:
	var hb: Hitbox = auto_free(Hitbox.new())
	hb.damage = damage
	hb.source_id = source
	return hb


## A real player-attack Hitbox of [param radius] at [param at], switched on.
func _melee_hitbox(at: Vector2, radius: float, source_id: StringName = &"brute") -> Hitbox:
	var hb := Hitbox.new()
	hb.collision_layer = CollisionLayers.PLAYER_ATTACKS
	hb.collision_mask = CollisionLayers.ENEMIES
	hb.damage = 10.0
	hb.source_id = source_id
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius
	shape.shape = circle
	hb.add_child(shape)
	add_child(auto_free(hb))
	hb.global_position = at
	hb.activate()
	return hb


func _drive(p: Player, ticks: int, attack: bool = false, skill: bool = false,
		aim: Vector2 = Vector2.ZERO) -> void:
	for i: int in ticks:
		p.step(DT, Vector2.ZERO, aim, false, false, attack, skill)
		await get_tree().physics_frame


func _settle(p: Player, ticks: int = 70) -> void:
	await _drive(p, ticks)


func _hp(e: Enemy) -> float:
	return e.health.current


func _count(sig: Signal) -> Array:
	var got: Array = []
	sig.connect(func(arg: Variant) -> void: got.append(arg))
	return got


# --- matchup table rows (plan section 4.5) ---

func test_matchup_rows_for_the_flyer() -> void:
	assert_float(Tuning.matchups.get_dealt(&"brute", &"flyer")).is_equal(0.8)
	assert_float(Tuning.matchups.get_taken(&"brute", &"flyer")).is_equal(1.2)
	assert_float(Tuning.matchups.get_dealt(&"gunslinger", &"flyer")).is_equal(1.2)
	assert_float(Tuning.matchups.get_taken(&"gunslinger", &"flyer")).is_equal(0.9)


func test_matchup_rows_for_the_digger() -> void:
	assert_float(Tuning.matchups.get_dealt(&"brute", &"digger")).is_equal(1.0)
	assert_float(Tuning.matchups.get_taken(&"brute", &"digger")).is_equal(1.0)
	assert_float(Tuning.matchups.get_dealt(&"gunslinger", &"digger")).is_equal(1.15)
	assert_float(Tuning.matchups.get_taken(&"gunslinger", &"digger")).is_equal(1.15)


# --- Flyer: setup ---

func test_flyer_uses_its_stats() -> void:
	var f: Flyer = _flyer(Vector2(200, 0))
	assert_str(String(f.enemy_id)).is_equal("flyer")
	assert_float(f.health.max_hp).is_equal(FLYER_HP)
	assert_float(f.stats.move_speed).is_equal(90.0)
	assert_float(f.stats.hover_height).is_equal(14.0)
	assert_float(f.stats.windup).is_equal(0.5)
	assert_float(f.stats.damage).is_equal(8.0)
	assert_float(f.stats.attack_interval).is_equal(1.6)
	assert_bool(f.is_in_group(&"enemies")).is_true()
	assert_bool(f.is_targetable()).is_true()


func test_flyer_collision_layers_match_the_walker() -> void:
	var f: Flyer = _flyer(Vector2(200, 0))
	assert_int(f.collision_layer).is_equal(CollisionLayers.ENEMIES)
	assert_int(f.get_node("Hurtbox").collision_layer).is_equal(CollisionLayers.ENEMIES)
	assert_int(f.get_node("Hitbox").collision_mask).is_equal(CollisionLayers.PLAYERS)


func test_flyer_body_and_hurtbox_sit_at_the_shadow() -> void:
	var f: Flyer = _flyer(Vector2(200, 0))
	assert_vector((f.get_node("Hurtbox") as Node2D).position).is_equal(Vector2.ZERO)
	assert_vector((f.get_node("CollisionShape2D") as Node2D).position).is_equal(Vector2.ZERO)


# --- Flyer: hovering and swooping ---

func test_flyer_sprite_hovers_14_px_above_its_shadow() -> void:
	var f: Flyer = _flyer(Vector2(200, 0))
	assert_float(f.sprite_height()).is_equal(14.0)
	assert_vector(f._body_offset()).is_equal(Vector2(0, -14))


func test_flyer_rises_during_the_windup_and_dives_on_the_swoop() -> void:
	var _p: Player = _rig()
	var f: Flyer = _flyer(Vector2(28, 0))
	f.step(DT)
	assert_int(f.cycle.state).is_equal(MeleeCycle.State.WINDUP)
	for i: int in 15:
		f.step(DT)
	assert_float(f.sprite_height()).is_greater(14.0)
	assert_float(f.sprite_height()).is_less_equal(21.0)
	while f.cycle.state == MeleeCycle.State.WINDUP:
		f.step(DT)
	assert_int(f.cycle.state).is_equal(MeleeCycle.State.STRIKE)
	assert_float(f.sprite_height()).is_equal(0.0)
	while f.cycle.state == MeleeCycle.State.STRIKE:
		f.step(DT)
	assert_float(f.sprite_height()).is_equal(14.0)


func test_flyer_hover_height_follows_live_tuning() -> void:
	var f: Flyer = _flyer(Vector2(200, 0))
	Tuning.enemy(&"flyer").hover_height = 30.0
	assert_float(f.sprite_height()).is_equal(30.0)


func test_flyer_flies_toward_the_player_at_its_speed() -> void:
	var _p: Player = _rig()
	var f: Flyer = _flyer(Vector2(-1000, 0))
	var start: Vector2 = f.global_position
	for i: int in 60:
		f.step(DT)
	assert_float(f.global_position.x - start.x).is_equal_approx(90.0, 0.5)


# --- Flyer: getting hit at the shadow ---

func test_a_melee_hit_at_the_shadow_damages_the_flyer() -> void:
	var f: Flyer = _flyer(Vector2(200, 0))
	_melee_hitbox(f.global_position, 6.0)
	await _physics_frames(3)
	assert_float(_hp(f)).is_equal_approx(FLYER_HP - 8.0, 0.0001)  # 10 x 0.8


func test_a_hit_only_on_the_sprite_above_misses() -> void:
	var f: Flyer = _flyer(Vector2(200, 0))
	# 14 px above the shadow, a tiny hitbox does not reach the 12 px hurtbox.
	_melee_hitbox(f.global_position + Vector2(0, -14), 1.0)
	await _physics_frames(3)
	assert_float(_hp(f)).is_equal(FLYER_HP)


func test_a_real_brute_punch_at_the_shadow_hits_the_flyer() -> void:
	var p: Player = _rig()
	var f: Flyer = _flyer(Vector2(40, 0))
	await _drive(p, 1, true, false, Vector2.RIGHT)
	await _settle(p, 20)
	assert_float(_hp(f)).is_equal_approx(FLYER_HP - 18.0 * 0.8, 0.0001)


func test_a_gunslinger_shot_hits_the_flyer_for_more() -> void:
	var p: Player = _rig(&"gunslinger")
	var f: Flyer = _flyer(Vector2(150, 0))
	await _drive(p, 1, true, false, Vector2.RIGHT)
	await _settle(p)
	assert_float(_hp(f)).is_equal_approx(FLYER_HP - 12.0, 0.0001)


func test_flyer_damage_number_is_green_for_the_gunslinger_and_grey_for_the_brute() -> void:
	var f: Flyer = _flyer(Vector2(200, 0))
	var got: Array = _count(f.damaged)
	_hit(f, f.global_position + Vector2(-50, 0), 5.0, &"gunslinger")
	_hit(f, f.global_position + Vector2(-50, 0), 5.0, &"brute")
	assert_float((got[0] as DamageResult).matchup_mult).is_equal(1.2)
	assert_float((got[1] as DamageResult).matchup_mult).is_equal(0.8)
	assert_bool((got[0] as DamageResult).tint == DamageCalc.TINT_BUFF).is_true()
	assert_bool((got[1] as DamageResult).tint == DamageCalc.TINT_NERF).is_true()


# --- Flyer: swoop damage ---

func test_flyer_swoop_hits_after_the_windup() -> void:
	var runner: GdUnitSceneRunner = scene_runner(FLYER)
	var f: Flyer = runner.scene() as Flyer
	f.global_position = Vector2.ZERO
	var p: Player = _add_player(Vector2(28, 0))
	var hp: Health = p.party.slots[0].health
	await _physics_frames(20)
	assert_float(hp.current).is_equal(BRUTE_HP)  # still winding up (0.5 s)
	await _physics_frames(30)
	assert_float(hp.current).is_equal_approx(BRUTE_HP - 9.6, 0.0001)  # 8 x 1.2
	await _physics_frames(30)
	assert_float(hp.current).is_equal_approx(BRUTE_HP - 9.6, 0.0001)  # one hit per swoop


func test_brute_takes_more_and_gunslinger_less_from_a_flyer() -> void:
	var p: Player = scene_runner(RIG).scene() as Player
	p.receive_hit(_hit_from(&"flyer", 10.0))
	assert_float(p.party.slots[0].health.current).is_equal_approx(BRUTE_HP - 12.0, 0.0001)
	p.step(DT, Vector2.ZERO, Vector2.ZERO, false, true)  # swap to the Gunslinger
	for i: int in 12:
		p.step(DT, Vector2.ZERO, Vector2.ZERO, false)
	p.receive_hit(_hit_from(&"flyer", 10.0))
	assert_float(p.party.slots[1].health.current).is_equal_approx(80.0 - 9.0, 0.0001)


# --- Digger: setup and movement ---

func test_digger_uses_its_stats_and_starts_burrowed() -> void:
	var d: Digger = _digger(Vector2(200, 0))
	assert_str(String(d.enemy_id)).is_equal("digger")
	assert_float(d.health.max_hp).is_equal(DIGGER_HP)
	assert_float(d.stats.move_speed).is_equal(110.0)
	assert_float(d.stats.surface_trigger_distance).is_equal(48.0)
	assert_float(d.stats.damage).is_equal(14.0)
	assert_int(d.burrow.state).is_equal(BurrowCycle.State.BURROWED)
	assert_bool(d.is_targetable()).is_false()
	assert_bool(d.is_in_group(&"enemies")).is_true()


func test_digger_collision_layers_match_the_walker() -> void:
	var d: Digger = _digger(Vector2(200, 0))
	assert_int(d.collision_layer).is_equal(CollisionLayers.ENEMIES)
	assert_int(d.get_node("Hurtbox").collision_layer).is_equal(CollisionLayers.ENEMIES)
	assert_int(d.get_node("Hitbox").collision_mask).is_equal(CollisionLayers.PLAYERS)


func test_burrowed_digger_tunnels_toward_the_player_at_110_px_per_s() -> void:
	var _p: Player = _rig()
	var d: Digger = _digger(Vector2(-1000, 0))
	var start: Vector2 = d.global_position
	for i: int in 60:
		d.step(DT)
	assert_float(d.global_position.x - start.x).is_equal_approx(110.0, 0.5)
	assert_int(d.burrow.state).is_equal(BurrowCycle.State.BURROWED)


func test_digger_stops_and_telegraphs_within_48_px() -> void:
	var _p: Player = _rig()
	var d: Digger = _digger(Vector2(48, 0))
	d.step(DT)
	assert_int(d.burrow.state).is_equal(BurrowCycle.State.TELEGRAPH)
	var at: Vector2 = d.global_position
	for i: int in 20:
		d.step(DT)
	assert_vector(d.global_position).is_equal(at)


func test_digger_just_outside_48_px_keeps_tunnelling() -> void:
	var _p: Player = _rig()
	var d: Digger = _digger(Vector2(49, 0))
	d.step(DT)
	assert_int(d.burrow.state).is_equal(BurrowCycle.State.BURROWED)
	assert_float(d.global_position.x).is_less(ORIGIN.x + 49.0)


func test_digger_trigger_distance_follows_live_tuning() -> void:
	var _p: Player = _rig()
	Tuning.enemy(&"digger").surface_trigger_distance = 100.0
	var d: Digger = _digger(Vector2(90, 0))
	d.step(DT)
	assert_int(d.burrow.state).is_equal(BurrowCycle.State.TELEGRAPH)


func test_digger_with_no_players_stays_put() -> void:
	var d: Digger = _digger(Vector2(200, 0))
	var at: Vector2 = d.global_position
	for i: int in 60:
		d.step(DT)
	assert_vector(d.global_position).is_equal(at)
	assert_int(d.burrow.state).is_equal(BurrowCycle.State.BURROWED)


# --- Digger: state timings ---

func test_digger_telegraph_is_0_5_s_and_surfacing_2_5_s() -> void:
	var _p: Player = _rig()
	var d: Digger = _digger(Vector2(40, 0))
	for i: int in TO_SURFACE - 1:
		d.step(DT)
	assert_int(d.burrow.state).is_equal(BurrowCycle.State.TELEGRAPH)
	assert_bool(d.is_targetable()).is_false()
	d.step(DT)
	assert_int(d.burrow.state).is_equal(BurrowCycle.State.SURFACED)
	assert_bool(d.is_targetable()).is_true()
	for i: int in SURFACED_TICKS - 1:
		d.step(DT)
	assert_int(d.burrow.state).is_equal(BurrowCycle.State.SURFACED)
	d.step(DT)
	assert_int(d.burrow.state).is_equal(BurrowCycle.State.BURROWED)
	assert_bool(d.is_targetable()).is_false()


func test_digger_timings_follow_live_tuning() -> void:
	var _p: Player = _rig()
	Tuning.enemy(&"digger").telegraph_time = 1.0
	Tuning.enemy(&"digger").surfaced_time = 1.0
	var d: Digger = _digger(Vector2(40, 0))
	for i: int in 60:
		d.step(DT)
	assert_int(d.burrow.state).is_equal(BurrowCycle.State.TELEGRAPH)
	d.step(DT)
	assert_int(d.burrow.state).is_equal(BurrowCycle.State.SURFACED)
	for i: int in 60:
		d.step(DT)
	assert_int(d.burrow.state).is_equal(BurrowCycle.State.BURROWED)


func test_digger_does_not_move_while_surfaced() -> void:
	var p: Player = _rig()
	var d: Digger = _digger(Vector2(40, 0))
	for i: int in TO_SURFACE:
		d.step(DT)
	var at: Vector2 = d.global_position
	p.global_position = ORIGIN + Vector2(-300, 0)  # the player runs away
	for i: int in 60:
		d.step(DT)
	assert_vector(d.global_position).is_equal(at)


# --- Digger: invulnerable while burrowed ---

func test_burrowed_digger_takes_zero_damage() -> void:
	var d: Digger = _digger(Vector2(200, 0))
	var got: Array = _count(d.damaged)
	_hit(d, d.global_position + Vector2(-30, 0), 999.0)
	assert_float(_hp(d)).is_equal(DIGGER_HP)
	assert_bool(d.alive).is_true()
	assert_array(got).is_empty()


func test_telegraphing_digger_takes_zero_damage() -> void:
	var _p: Player = _rig()
	var d: Digger = _digger(Vector2(40, 0))
	d.step(DT)
	assert_int(d.burrow.state).is_equal(BurrowCycle.State.TELEGRAPH)
	_hit(d, d.global_position + Vector2(-30, 0), 999.0)
	assert_float(_hp(d)).is_equal(DIGGER_HP)


func test_burrowed_digger_is_not_knocked_back() -> void:
	var d: Digger = _digger(Vector2(200, 0))
	var src: Node2D = auto_free(Node2D.new()) as Node2D
	add_child(src)
	src.global_position = d.global_position + Vector2(-30, 0)
	var hb: Hitbox = auto_free(Hitbox.new()) as Hitbox
	hb.source = src
	hb.source_id = &"brute"
	hb.damage = 5.0
	hb.knockback = 120.0
	d.receive_hit(hb)
	var at: Vector2 = d.global_position
	for i: int in 20:
		d.step(DT)
	assert_vector(d.global_position).is_equal(at)


func test_a_real_brute_punch_does_nothing_to_a_burrowed_digger() -> void:
	var p: Player = _rig()
	var d: Digger = _digger(Vector2(40, 0))
	await _drive(p, 1, true, false, Vector2.RIGHT)
	await _settle(p, 20)
	assert_float(_hp(d)).is_equal(DIGGER_HP)


func test_surfaced_digger_takes_brute_damage_in_full() -> void:
	var p: Player = _rig()
	var d: Digger = _digger(Vector2(40, 0))
	_surface(d)
	await _drive(p, 1, true, false, Vector2.RIGHT)
	await _settle(p, 20)
	assert_float(_hp(d)).is_equal_approx(DIGGER_HP - 18.0, 0.0001)


func test_surfaced_digger_takes_15_percent_more_from_the_gunslinger() -> void:
	var p: Player = _rig(&"gunslinger")
	var d: Digger = _digger(Vector2(150, 0))
	_surface(d)
	await _drive(p, 1, true, false, Vector2.RIGHT)
	await _settle(p)
	assert_float(_hp(d)).is_equal_approx(DIGGER_HP - 11.5, 0.0001)


# --- Digger: skipped by aim-assist and ricochet ---

func test_aim_assist_skips_a_burrowed_digger() -> void:
	var p: Player = _rig(&"gunslinger")
	var _d: Digger = _digger(Vector2(200, 0))  # dead ahead
	var w: Walker = _walker(Vector2.from_angle(deg_to_rad(20.0)) * 200.0)
	var aim: Vector2 = p.active_kit().assisted(Vector2.RIGHT)
	assert_float(aim.angle_to(w.global_position - ORIGIN)).is_equal_approx(0.0, 0.0001)


func test_aim_assist_picks_a_surfaced_digger() -> void:
	var p: Player = _rig(&"gunslinger")
	var d: Digger = _digger(Vector2(200, 0))
	var _w: Walker = _walker(Vector2.from_angle(deg_to_rad(20.0)) * 200.0)
	_surface(d)
	var aim: Vector2 = p.active_kit().assisted(Vector2.RIGHT)
	assert_float(aim.angle_to(d.global_position - ORIGIN)).is_equal_approx(0.0, 0.0001)


func test_a_bullet_flies_over_a_burrowed_digger() -> void:
	var p: Player = _rig(&"gunslinger")
	var d: Digger = _digger(Vector2(100, 0))
	var w: Walker = _walker(Vector2(220, 0))
	await _drive(p, 1, true, false, Vector2.RIGHT)
	await _settle(p)
	assert_float(_hp(d)).is_equal(DIGGER_HP)
	assert_float(_hp(w)).is_equal_approx(WALKER_HP - 10.0, 0.0001)


func test_ricochet_skips_a_burrowed_digger() -> void:
	var p: Player = _rig(&"gunslinger")
	var first: Walker = _walker(Vector2(150, 0))
	var d: Digger = _digger(Vector2(150, 50))  # nearer, but burrowed
	var other: Walker = _walker(Vector2(150, -100))
	await _drive(p, 1, true, false, Vector2.RIGHT)
	await _settle(p)
	assert_float(_hp(first)).is_equal_approx(WALKER_HP - 10.0, 0.0001)
	assert_float(_hp(d)).is_equal(DIGGER_HP)
	assert_float(_hp(other)).is_equal_approx(WALKER_HP - 8.0, 0.0001)


func test_ricochet_reaches_a_surfaced_digger() -> void:
	var p: Player = _rig(&"gunslinger")
	var first: Walker = _walker(Vector2(150, 0))
	var d: Digger = _digger(Vector2(150, 50))
	var other: Walker = _walker(Vector2(150, -100))
	_surface(d)
	await _drive(p, 1, true, false, Vector2.RIGHT)
	await _settle(p)
	assert_float(_hp(first)).is_equal_approx(WALKER_HP - 10.0, 0.0001)
	assert_float(_hp(d)).is_equal_approx(DIGGER_HP - 8.0 * 1.15, 0.0001)
	assert_float(_hp(other)).is_equal(WALKER_HP)


func test_a_bounce_to_a_digger_that_burrows_mid_hop_ends_the_chain() -> void:
	var p: Player = _rig(&"gunslinger")
	var first: Walker = _walker(Vector2(150, 0))
	var d: Digger = _digger(Vector2(150, 50))
	_surface(d)
	var bullets: Array = []
	get_tree().node_added.connect(func(n: Node) -> void:
		if n is Projectile:
			bullets.append(n))
	await _drive(p, 1, true, false, Vector2.RIGHT)
	var guard: int = 0
	while _hp(first) == WALKER_HP and guard < 60:
		await _drive(p, 1)
		guard += 1
	# The hop is under way: the Digger ducks before it lands.
	d.burrow.reset()
	await _settle(p, 10)
	assert_float(_hp(d)).is_equal(DIGGER_HP)
	assert_int(bullets.size()).is_equal(1)


# --- Digger: the pop-up strike ---

func test_digger_strikes_once_on_surfacing_and_not_before() -> void:
	var runner: GdUnitSceneRunner = scene_runner(DIGGER)
	var d: Digger = runner.scene() as Digger
	d.global_position = Vector2.ZERO
	var p: Player = _add_player(Vector2(40, 0))
	var hp: Health = p.party.slots[0].health
	await _physics_frames(TO_SURFACE - 6)
	assert_float(hp.current).is_equal(BRUTE_HP)  # telegraphing
	await _physics_frames(15)
	assert_float(hp.current).is_equal(BRUTE_HP - 14.0)
	# Standing in reach for the rest of the surfacing: still only one hit.
	await _physics_frames(SURFACED_TICKS - 15)
	assert_float(hp.current).is_equal(BRUTE_HP - 14.0)
	assert_bool(d.get_node("Hitbox").is_active()).is_false()


func test_digger_strikes_again_only_after_resurfacing() -> void:
	var runner: GdUnitSceneRunner = scene_runner(DIGGER)
	var d: Digger = runner.scene() as Digger
	d.global_position = Vector2.ZERO
	var p: Player = _add_player(Vector2(40, 0))
	await _physics_frames(2 * (TO_SURFACE + SURFACED_TICKS) - 20)
	assert_float(p.party.slots[0].health.current).is_equal(BRUTE_HP - 28.0)


func test_player_who_moves_away_during_the_telegraph_is_not_hit() -> void:
	var runner: GdUnitSceneRunner = scene_runner(DIGGER)
	var d: Digger = runner.scene() as Digger
	d.global_position = Vector2.ZERO
	var p: Player = _add_player(Vector2(40, 0))
	await _physics_frames(10)
	assert_int(d.burrow.state).is_equal(BurrowCycle.State.TELEGRAPH)
	p.global_position = Vector2(200, 0)  # dodged
	await _physics_frames(40)
	assert_int(d.burrow.state).is_equal(BurrowCycle.State.SURFACED)
	assert_float(p.party.slots[0].health.current).is_equal(BRUTE_HP)


func test_gunslinger_takes_15_percent_more_from_a_digger() -> void:
	var p: Player = scene_runner(RIG).scene() as Player
	p.step(DT, Vector2.ZERO, Vector2.ZERO, false, true)  # swap to the Gunslinger
	for i: int in 12:
		p.step(DT, Vector2.ZERO, Vector2.ZERO, false)
	p.receive_hit(_hit_from(&"digger", 14.0))
	assert_float(p.party.slots[1].health.current).is_equal_approx(80.0 - 16.1, 0.0001)


func test_digger_killed_while_surfaced_stops_and_goes_quiet() -> void:
	var _p: Player = _rig()
	var d: Digger = _digger(Vector2(40, 0))
	var deaths: Array = _count(d.died)
	for i: int in TO_SURFACE:
		d.step(DT)
	assert_bool((d.get_node("Hitbox") as Hitbox).is_active()).is_true()
	_hit(d, d.global_position + Vector2(-30, 0), 999.0)
	assert_bool(d.alive).is_false()
	assert_array(deaths).has_size(1)
	assert_bool((d.get_node("Hitbox") as Hitbox).is_active()).is_false()
	assert_bool(d.is_targetable()).is_false()
	assert_int(d.burrow.state).is_equal(BurrowCycle.State.BURROWED)
	var at: Vector2 = d.global_position
	for i: int in 30:
		d.step(DT)
	assert_vector(d.global_position).is_equal(at)


func test_digger_targets_the_nearest_of_two_players() -> void:
	var near: Player = _rig()
	var far: Player = auto_free(load(RIG).instantiate()) as Player
	far.player_index = 2
	add_child(far)
	far.set_physics_process(false)
	far.global_position = ORIGIN + Vector2(900, 0)
	var d: Digger = _digger(Vector2(300, 0))
	d.step(DT)
	assert_bool(d.target == near).is_true()


# --- arena ---

func test_arena_has_flyers_in_cluster_b_and_diggers_in_cluster_c() -> void:
	var arena: TestArena = scene_runner("res://scenes/test_arena.tscn").scene() as TestArena
	var flyers: Dictionary = {}
	var diggers: Dictionary = {}
	for c: EncounterCluster in arena.clusters():
		var key: String = String(c.cluster_name)
		flyers[key] = 0
		diggers[key] = 0
		for e: Enemy in c.members:
			if e is Flyer:
				flyers[key] += 1
			elif e is Digger:
				diggers[key] += 1
	assert_dict(flyers).is_equal({"A": 0, "B": 2, "C": 0})
	assert_dict(diggers).is_equal({"A": 0, "B": 0, "C": 2})
