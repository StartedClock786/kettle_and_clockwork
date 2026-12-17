extends GdUnitTestSuite
## Chunk 8: the Flyer and the Digger. Flyer: body and hurtbox at the ground
## shadow, sprite hovering above it, swoop. Digger: burrowed (invulnerable and
## untargetable, skipped by aim-assist and ricochet), 0.5 s telegraph, 2.5 s
## surfaced, at most one strike per surfacing. Matchup rows for both.
##
## Frozen enemies (physics processing off) only move when the test steps
## them. Tests that need real attacks run the enemy scene with its own physics.
##
## Slow half: tests here take 1 s or more each. The rest of this suite is
## in test/scene/flyer_digger_test.gd; tools/test.sh dev leaves this folder out.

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


func _drive(p: Player, ticks: int, attack: bool = false, skill: bool = false,
		aim: Vector2 = Vector2.ZERO) -> void:
	for i: int in ticks:
		p.step(DT, Vector2.ZERO, aim, false, false, attack, skill)
		await get_tree().physics_frame


func _settle(p: Player, ticks: int = 70) -> void:
	await _drive(p, ticks)


func _hp(e: Enemy) -> float:
	return e.health.current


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


func _count(sig: Signal) -> Array:
	var got: Array = []
	sig.connect(func(arg: Variant) -> void: got.append(arg))
	return got


func test_a_gunslinger_shot_hits_the_flyer_for_more() -> void:
	var p: Player = _rig(&"gunslinger")
	var f: Flyer = _flyer(Vector2(150, 0))
	await _drive(p, 1, true, false, Vector2.RIGHT)
	await _settle(p)
	assert_float(_hp(f)).is_equal_approx(FLYER_HP - 12.0, 0.0001)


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


func test_surfaced_digger_takes_15_percent_more_from_the_gunslinger() -> void:
	var p: Player = _rig(&"gunslinger")
	var d: Digger = _digger(Vector2(150, 0))
	_surface(d)
	await _drive(p, 1, true, false, Vector2.RIGHT)
	await _settle(p)
	assert_float(_hp(d)).is_equal_approx(DIGGER_HP - 11.5, 0.0001)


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


func test_a_real_brute_punch_at_the_shadow_hits_the_flyer() -> void:
	var p: Player = _rig()
	var f: Flyer = _flyer(Vector2(40, 0))
	await _drive(p, 1, true, false, Vector2.RIGHT)
	await _settle(p, 20)
	assert_float(_hp(f)).is_equal_approx(FLYER_HP - 18.0 * 0.8, 0.0001)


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
