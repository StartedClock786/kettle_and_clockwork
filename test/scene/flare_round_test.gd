extends GdUnitTestSuite
## Slice 4 chunk 5 (plan sections 2 and 4.6): the Flare Round in the
## Gunslinger's kit and its burst. Before it is owned E fires Fan Volley on
## the press; owned, a 0.49 s hold fires Fan Volley on release and a 0.5 s
## hold the flare; they share the cooldown. The shot bursts on an enemy, a
## wall or at range; the burst damages (matchups apply), scares (wind-ups
## cancelled, no attack for 1.5 s; the Tax Collector unaffected), puts a
## Monk's cloud out for 6 s (the Vampire then takes normal damage there) and
## lights props within 120 px.
##
## Rigs and enemies have their physics processing off; the test drives the
## ticks. The shot and burst are stepped by hand.

const DT: float = 1.0 / 60.0
const RIG: String = "res://scenes/player_rig.tscn"
const WALKER: String = "res://scenes/walker.tscn"
const SHOOTER: String = "res://scenes/shooter.tscn"
const MONK: String = "res://scenes/garlic_censer_monk.tscn"
const TAX: String = "res://scenes/tax_collector.tscn"
const ORIGIN: Vector2 = Vector2(400, 400)


func after_test() -> void:
	Tuning.load_all()


## A rig with the Gunslinger active, frozen at ORIGIN; [param owns] gives it
## the Flare Round.
func _rig(owns: bool = true) -> Player:
	var p: Player = scene_runner(RIG).scene() as Player
	p.set_physics_process(false)
	p.global_position = ORIGIN
	p.step(DT, Vector2.ZERO, Vector2.ZERO, false, true)  # Quick-Swap
	assert_str(String(p.active_hero_id())).is_equal("gunslinger")
	var ups := UpgradeState.new(Tuning.upgrades.to_specs())
	if owns:
		ups.owned.append(&"gs_flare_round")
	_kit(p).upgrades = ups
	return p


func _kit(p: Player) -> GunslingerKit:
	return p.kits[1] as GunslingerKit


func _enemy(scene: String, offset: Vector2) -> Enemy:
	var e: Enemy = auto_free(load(scene).instantiate()) as Enemy
	add_child(e)
	e.set_physics_process(false)
	e.global_position = ORIGIN + offset
	return e


## E held for [param ticks] ticks after a press tick, then released.
func _hold(p: Player, ticks: int, aim: Vector2 = Vector2.RIGHT) -> void:
	p.step(DT, Vector2.ZERO, aim, false, false, false, true)
	for i: int in ticks:
		p.step(DT, Vector2.ZERO, aim, false, false, false, true)
	p.step(DT, Vector2.ZERO, aim, false, false, false, false)


func _count(sig: Signal) -> Array:
	var got: Array = []
	sig.connect(func(arg: Variant) -> void: got.append(arg))
	return got


## A burst at ORIGIN + [param offset] from player [param p].
func _burst(p: Node2D, offset: Vector2) -> FlareBurst:
	var b := FlareBurst.new()
	b.source = p
	b.auto_step = false
	add_child(b)
	auto_free(b)
	b.global_position = ORIGIN + offset
	b.explode()
	return b


# --- the hold-E split ---

func test_before_it_is_owned_e_fires_the_volley_on_the_press() -> void:
	var p: Player = _rig(false)
	var volleys: Array = _count(_kit(p).volley_fired)
	var flares: Array = _count(_kit(p).flare_fired)
	assert_bool(_kit(p).owns_flare()).is_false()
	p.step(DT, Vector2.ZERO, Vector2.RIGHT, false, false, false, true)
	assert_int(volleys.size()).is_equal(1)
	for i: int in 60:
		p.step(DT, Vector2.ZERO, Vector2.RIGHT, false, false, false, true)
	p.step(DT, Vector2.ZERO, Vector2.RIGHT, false, false, false, false)
	assert_int(volleys.size()).is_equal(1)
	assert_int(flares.size()).is_equal(0)


func test_owned_a_0_49_s_hold_fires_the_volley_on_release() -> void:
	var p: Player = _rig()
	var volleys: Array = _count(_kit(p).volley_fired)
	var flares: Array = _count(_kit(p).flare_fired)
	p.step(DT, Vector2.ZERO, Vector2.RIGHT, false, false, false, true)
	assert_int(volleys.size()).is_equal(0)
	p.step(0.49, Vector2.ZERO, Vector2.RIGHT, false, false, false, true)
	assert_int(volleys.size()).is_equal(0)
	p.step(DT, Vector2.ZERO, Vector2.RIGHT, false, false, false, false)
	assert_int(volleys.size()).is_equal(1)
	assert_int(flares.size()).is_equal(0)


func test_owned_a_0_5_s_hold_fires_the_flare_on_release() -> void:
	var p: Player = _rig()
	var volleys: Array = _count(_kit(p).volley_fired)
	var flares: Array = _count(_kit(p).flare_fired)
	_hold(p, 30)
	assert_int(flares.size()).is_equal(1)
	assert_int(volleys.size()).is_equal(0)
	var shot: FlareShot = flares[0] as FlareShot
	shot.auto_step = false
	assert_vector(shot.dir).is_equal(Vector2.RIGHT)
	assert_float(shot.speed).is_equal(360.0)
	assert_float(shot.max_range).is_equal(320.0)
	assert_object(shot.source).is_same(p)


func test_the_hold_reads_the_tuned_flare_hold() -> void:
	Tuning.flare.flare_hold = 0.4
	var p: Player = _rig()
	var flares: Array = _count(_kit(p).flare_fired)
	_hold(p, 24)
	assert_int(flares.size()).is_equal(1)


func test_volley_and_flare_share_the_signature_cooldown() -> void:
	var p: Player = _rig()
	var volleys: Array = _count(_kit(p).volley_fired)
	var flares: Array = _count(_kit(p).flare_fired)
	_hold(p, 30)
	assert_int(flares.size()).is_equal(1)
	var cd: Cooldown = p.party.active_slot().skill_cd
	assert_float(cd.duration).is_equal(7.0)
	assert_bool(cd.is_ready()).is_false()
	_hold(p, 2)
	_hold(p, 30)
	assert_int(volleys.size()).is_equal(0)
	assert_int(flares.size()).is_equal(1)
	# Ready again after 7 s: a tap fires the volley, which starts it again.
	for i: int in 7 * 60 + 2:
		p.step(DT, Vector2.ZERO, Vector2.ZERO, false, false, false, false)
	_hold(p, 2)
	assert_int(volleys.size()).is_equal(1)
	_hold(p, 30)
	assert_int(flares.size()).is_equal(1)


func test_a_swap_mid_hold_fires_nothing() -> void:
	var p: Player = _rig()
	var flares: Array = _count(_kit(p).flare_fired)
	var volleys: Array = _count(_kit(p).volley_fired)
	p.step(DT, Vector2.ZERO, Vector2.RIGHT, false, false, false, true)
	for i: int in 40:
		p.step(DT, Vector2.ZERO, Vector2.RIGHT, false, false, false, true)
	_kit(p).cancel()
	p.step(DT, Vector2.ZERO, Vector2.RIGHT, false, false, false, false)
	assert_int(flares.size()).is_equal(0)
	assert_int(volleys.size()).is_equal(0)


# --- the shot ---

func test_the_shot_bursts_on_the_first_enemy_it_reaches() -> void:
	var p: Player = _rig()
	var w: Enemy = _enemy(WALKER, Vector2(150, 0))
	var flares: Array = _count(_kit(p).flare_fired)
	_hold(p, 30)
	var shot: FlareShot = flares[0] as FlareShot
	shot.auto_step = false
	var t: int = 0
	while not shot.done and t < 120:
		shot.step(DT)
		t += 1
	assert_bool(shot.done).is_true()
	assert_object(shot.burst).is_not_null()
	assert_float(shot.travelled).is_less(150.0)
	assert_float(shot.burst.global_position.distance_to(w.global_position)).is_less_equal(FlareShot.HIT_RADIUS + 0.01)
	assert_array(shot.burst.hit).contains([w])


func test_the_shot_bursts_at_full_range_when_it_meets_nothing() -> void:
	var p: Player = _rig()
	var flares: Array = _count(_kit(p).flare_fired)
	_hold(p, 30)
	var shot: FlareShot = flares[0] as FlareShot
	shot.auto_step = false
	for i: int in 200:
		shot.step(DT)
	assert_bool(shot.done).is_true()
	assert_float(shot.travelled).is_equal_approx(320.0, 0.01)
	assert_vector(shot.burst.global_position).is_equal_approx(ORIGIN + Vector2(320, 0), Vector2(0.01, 0.01))


func test_the_shot_bursts_on_a_wall() -> void:
	var p: Player = _rig()
	var wall := StaticBody2D.new()
	wall.collision_layer = CollisionLayers.WORLD
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(20, 200)
	shape.shape = rect
	wall.add_child(shape)
	add_child(wall)
	auto_free(wall)
	wall.global_position = ORIGIN + Vector2(200, 0)
	await get_tree().physics_frame
	var flares: Array = _count(_kit(p).flare_fired)
	_hold(p, 30)
	var shot: FlareShot = flares[0] as FlareShot
	shot.auto_step = false
	for i: int in 200:
		shot.step(DT)
	assert_bool(shot.done).is_true()
	assert_float(shot.travelled).is_between(180.0, 200.0)


# --- the burst ---

func test_the_burst_damages_every_enemy_inside_with_matchups() -> void:
	var p: Player = _rig()
	var near: Enemy = _enemy(WALKER, Vector2(110, 0))
	var shooter: Enemy = _enemy(SHOOTER, Vector2(0, -100))
	var far: Enemy = _enemy(WALKER, Vector2(130, 0))
	var b: FlareBurst = _burst(p, Vector2.ZERO)
	var w_hp: float = near.stats.max_hp
	assert_float(near.health.current).is_equal_approx(w_hp - 6.0 * Tuning.matchups.get_dealt(&"gunslinger", &"walker"), 0.01)
	assert_float(shooter.health.current).is_equal_approx(
		shooter.stats.max_hp - 6.0 * Tuning.matchups.get_dealt(&"gunslinger", &"shooter"), 0.01)
	assert_float(far.health.current).is_equal(far.stats.max_hp)
	assert_array(b.hit).contains_exactly_in_any_order([near, shooter])
	# The kill is the Gunslinger's.
	assert_object(near.last_hit_source).is_same(p)


func test_the_burst_scares_cancels_the_wind_up_and_no_attack_for_1_5_s() -> void:
	var p: Player = _rig()
	var w: Enemy = _enemy(WALKER, Vector2(40, 0))
	# Let it wind up on the player.
	var t: int = 0
	while w.cycle.state != MeleeCycle.State.WINDUP and t < 120:
		w.process_tick(DT)
		t += 1
	assert_int(w.cycle.state).is_equal(MeleeCycle.State.WINDUP)
	_burst(p, Vector2.ZERO)
	assert_bool(w.is_scared()).is_true()
	assert_int(w.cycle.state).is_not_equal(MeleeCycle.State.WINDUP)
	var start: Vector2 = w.global_position
	var struck: Array = []
	w._hitbox.hit.connect(func(h: Hurtbox) -> void: struck.append(h))
	for i: int in 89:
		w.process_tick(DT)
		assert_bool(w._hitbox.is_active()).is_false()
		assert_int(w.cycle.state).is_not_equal(MeleeCycle.State.WINDUP)
	# It ran straight away from the burst at its own speed.
	var moved: Vector2 = w.global_position - start
	assert_float(moved.x).is_greater(0.0)
	assert_float(moved.length()).is_equal_approx(w.stats.move_speed * 89.0 * DT, 1.0)
	w.process_tick(DT)
	w.process_tick(DT)
	assert_bool(w.is_scared()).is_false()
	assert_array(struck).is_empty()


func test_the_tax_collector_ignores_the_scare_but_takes_the_damage() -> void:
	var p: Player = _rig()
	var boss: Enemy = _enemy(TAX, Vector2(60, 0))
	var hp: float = boss.health.current
	var b: FlareBurst = _burst(p, Vector2.ZERO)
	assert_bool(boss.scare_immune()).is_true()
	assert_bool(boss.is_scared()).is_false()
	assert_array(b.scared).is_empty()
	assert_float(boss.health.current).is_less(hp)


func test_the_burst_puts_a_monks_cloud_out_for_6_s() -> void:
	var p: Player = _rig()
	var monk: Enemy = _enemy(MONK, Vector2(80, 0))
	var src: GarlicSource = monk.garlic_source
	assert_bool(src.has_cloud()).is_true()
	var b: FlareBurst = _burst(p, Vector2.ZERO)
	assert_array(b.burnt).contains([src])
	assert_bool(src.has_cloud()).is_false()
	assert_array(GarlicSource.centers(get_tree()).clouds as Array).is_empty()
	# The Monk keeps swinging (it is only scared, then fights again).
	assert_bool(monk.alive).is_true()
	src.step_burn(5.9)
	assert_bool(src.has_cloud()).is_false()
	src.step_burn(0.2)
	assert_bool(src.has_cloud()).is_true()


func test_rings_and_garlic_bullets_do_not_burn() -> void:
	var p: Player = _rig()
	var ring: Enemy = auto_free(load(WALKER).instantiate()) as Enemy
	ring.garlic = GarlicRules.Kind.RING
	add_child(ring)
	ring.set_physics_process(false)
	ring.global_position = ORIGIN + Vector2(50, 0)
	var b: FlareBurst = _burst(p, Vector2.ZERO)
	assert_array(b.burnt).is_empty()
	assert_bool(ring.garlic_source.has_ring()).is_true()


func test_the_vampire_inside_a_burnt_cloud_takes_normal_damage() -> void:
	var v: Player = scene_runner(RIG).scene() as Player
	v.set_physics_process(false)
	v.global_position = ORIGIN
	v.setup_party([&"vampire", &"brute"] as Array[StringName])
	var monk: Enemy = _enemy(MONK, Vector2(40, 0))
	var hit := func() -> float:
		var hb: Hitbox = auto_free(Hitbox.new()) as Hitbox
		hb.source_id = &"walker"
		hb.damage = 10.0
		var before: float = v.party.active_slot().health.current
		v.receive_hit(hb)
		return before - v.party.active_slot().health.current
	var in_cloud: float = hit.call()
	v.party.active_slot().health.heal_full()
	_burst(v, Vector2(40, 0))
	v.party.active_slot().health.heal_full()
	var burnt: float = hit.call()
	assert_float(in_cloud).is_greater(burnt)
	assert_float(burnt).is_equal_approx(10.0 * Tuning.matchups.get_taken(&"vampire", &"walker"), 0.01)
	assert_bool(monk.alive).is_true()


func test_the_burst_lights_props_within_120_px_and_a_light_for_4_s() -> void:
	var p: Player = _rig()
	var near := Flammable.new()
	var far := Flammable.new()
	add_child(near)
	add_child(far)
	auto_free(near)
	auto_free(far)
	near.global_position = ORIGIN + Vector2(0, 119)
	far.global_position = ORIGIN + Vector2(0, 125)
	var b: FlareBurst = _burst(p, Vector2.ZERO)
	assert_bool(near.is_lit()).is_true()
	assert_bool(far.is_lit()).is_false()
	assert_array(b.lit).is_equal([near])
	assert_object(b.light).is_not_null()
	assert_float(b.light.texture_scale * HeroLight.TEXTURE_SIZE / 2.0).is_equal_approx(200.0, 0.01)
	b.step(3.9)
	assert_bool(b.is_lit()).is_true()
	b.step(0.2)
	assert_bool(b.is_lit()).is_false()
	# A lit prop stays lit; a second burst lights nothing new.
	var b2: FlareBurst = _burst(p, Vector2.ZERO)
	assert_array(b2.lit).is_empty()
	assert_bool(near.snuff()).is_true()
	assert_bool(near.is_lit()).is_false()
	# The ignite radius is its own value, not the burst's.
	Tuning.flare.ignite_radius = 60.0
	var mid := Flammable.new()
	add_child(mid)
	auto_free(mid)
	mid.global_position = ORIGIN + Vector2(0, 80)
	var b3: FlareBurst = _burst(p, Vector2.ZERO)
	assert_bool(mid.is_lit()).is_false()
	assert_array(b3.lit).is_empty()


func test_a_night_only_brazier_takes_a_flare_only_at_night() -> void:
	var f := Flammable.new()
	f.night_only = true
	add_child(f)
	auto_free(f)
	# Outside a region the phase reads day.
	assert_bool(f.can_ignite()).is_false()
	assert_bool(f.ignite()).is_false()


func test_the_burst_is_not_a_bullet_no_ricochet_and_no_heavier_rounds() -> void:
	var p: Player = _rig()
	_kit(p).upgrades.owned.append(&"gs_heavy_rounds")
	var w: Enemy = _enemy(WALKER, Vector2(50, 0))
	_burst(p, Vector2.ZERO)
	assert_float(w.stats.max_hp - w.health.current).is_equal_approx(
		6.0 * Tuning.matchups.get_dealt(&"gunslinger", &"walker"), 0.01)


func test_the_burst_reads_its_tuning_live() -> void:
	var p: Player = _rig()
	Tuning.flare.burst_damage = 10.0
	Tuning.flare.burst_radius = 60.0
	Tuning.flare.scare_time = 0.5
	var near: Enemy = _enemy(WALKER, Vector2(55, 0))
	var out: Enemy = _enemy(WALKER, Vector2(70, 0))
	_burst(p, Vector2.ZERO)
	assert_float(near.stats.max_hp - near.health.current).is_equal_approx(
		10.0 * Tuning.matchups.get_dealt(&"gunslinger", &"walker"), 0.01)
	assert_float(out.health.current).is_equal(out.stats.max_hp)
	assert_float(near.scare_left).is_equal(0.5)
	Tuning.flare.cloud_burn_time = 2.0
	var monk: Enemy = _enemy(MONK, Vector2(0, 30))
	_burst(p, Vector2.ZERO)
	assert_float(monk.garlic_source.burnt_left).is_equal(2.0)
