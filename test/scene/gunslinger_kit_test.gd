extends GdUnitTestSuite
## Chunk 6: the Gunslinger kit. Shots, range, aim-assist, ricochet chains,
## Fan Volley, fire interval, swap, and input.
##
## The player and the Walkers have their own physics processing switched off,
## so only the ticks the test drives happen. Bullets fly in their own physics
## step (fixed 1/60 s), so every driven tick also waits one physics frame.

const DT: float = 1.0 / 60.0
const RIG: String = "res://scenes/player_rig.tscn"
const WALKER: String = "res://scenes/walker.tscn"
const ORIGIN: Vector2 = Vector2(400, 400)
const WALKER_HP: float = 40.0


func after_test() -> void:
	Tuning.load_all()


## A rig with the Gunslinger active (one swap), frozen at ORIGIN.
func _rig() -> Player:
	var p: Player = scene_runner(RIG).scene() as Player
	p.set_physics_process(false)
	p.global_position = ORIGIN
	p.step(DT, Vector2.ZERO, Vector2.ZERO, false, true)  # Quick-Swap
	assert_str(String(p.active_hero_id())).is_equal("gunslinger")
	return p


func _kit(p: Player) -> GunslingerKit:
	return p.kits[1] as GunslingerKit


## A frozen Walker at [param offset] from the player's start.
func _walker(offset: Vector2) -> Walker:
	var w: Walker = auto_free(load(WALKER).instantiate()) as Walker
	add_child(w)
	w.set_physics_process(false)
	w.global_position = ORIGIN + offset
	return w


func _at(deg: float, dist: float) -> Vector2:
	return Vector2.from_angle(deg_to_rad(deg)) * dist


func _drive(p: Player, ticks: int, attack: bool = false, skill: bool = false,
		aim: Vector2 = Vector2.ZERO) -> void:
	for i: int in ticks:
		p.step(DT, Vector2.ZERO, aim, false, false, attack, skill)
		await get_tree().physics_frame


## Lets bullets fly with no input. 70 ticks covers a full 360 px flight.
func _settle(p: Player, ticks: int = 70) -> void:
	await _drive(p, ticks)


func _hp(w: Enemy) -> float:
	return w.health.current


## Collects the first argument of every emission of [param sig].
func _bounces(bullet: Projectile) -> Array:
	var got: Array = []
	bullet.bounced.connect(func(target: Node2D, _dmg: float) -> void: got.append(target))
	return got


func _count(sig: Signal) -> Array:
	var got: Array = []
	sig.connect(func(arg: Variant) -> void: got.append(arg))
	return got


## One tap of attack, then bullets settle.
func _shoot(p: Player, aim: Vector2 = Vector2.ZERO) -> void:
	await _drive(p, 1, true, false, aim)
	await _settle(p)


# --- setup ---

func test_gunslinger_has_a_gunslinger_kit() -> void:
	var p: Player = _rig()
	assert_object(p.kits[1]).is_instanceof(GunslingerKit)
	assert_bool(p.active_kit() == p.kits[1]).is_true()
	assert_bool(p.kits[1].get_parent() == p).is_true()


func test_bullet_is_a_player_attack_against_enemies_and_walls() -> void:
	var p: Player = _rig()
	var shots: Array = _count(_kit(p).shot_fired)
	await _drive(p, 1, true)
	var bullet: Projectile = shots[0] as Projectile
	assert_int(bullet.collision_layer).is_equal(CollisionLayers.PLAYER_ATTACKS)
	assert_int(bullet.collision_mask).is_equal(CollisionLayers.ENEMIES | CollisionLayers.WORLD)
	assert_str(String(bullet.source_id)).is_equal("gunslinger")
	assert_float(bullet.damage).is_equal(10.0)
	assert_bool(bullet.get_parent() == p.get_parent()).is_true()
	await _settle(p)


# --- shot, range, aim ---

func test_shot_hits_an_enemy_ahead_for_10() -> void:
	var p: Player = _rig()
	var w: Walker = _walker(_at(0, 150))
	await _shoot(p)
	assert_float(_hp(w)).is_equal(WALKER_HP - 10.0)


func test_bullet_moves_at_420_px_per_second() -> void:
	var p: Player = _rig()
	var shots: Array = _count(_kit(p).shot_fired)
	await _drive(p, 1, true)
	var bullet: Projectile = shots[0] as Projectile
	var start: Vector2 = bullet.global_position
	await _drive(p, 30)
	assert_float(bullet.global_position.x - start.x).is_equal_approx(210.0, 7.5)
	await _settle(p)


func test_bullet_despawns_at_360_px() -> void:
	var p: Player = _rig()
	var shots: Array = _count(_kit(p).shot_fired)
	await _drive(p, 1, true)
	var bullet: Projectile = shots[0] as Projectile
	var ends: Array = []
	bullet.expired.connect(func(b: Projectile) -> void: ends.append(b.global_position))
	await _drive(p, 45)  # 315 px: still flying
	assert_array(ends).is_empty()
	await _settle(p, 20)
	assert_array(ends).has_size(1)
	assert_float((ends[0] as Vector2).distance_to(ORIGIN)).is_equal_approx(360.0, 0.01)


func test_enemy_beyond_360_px_is_not_hit() -> void:
	var p: Player = _rig()
	var far: Walker = _walker(_at(0, 380))
	await _shoot(p)
	assert_float(_hp(far)).is_equal(WALKER_HP)


func test_shot_follows_the_aim_keys() -> void:
	var p: Player = _rig()
	var below: Walker = _walker(_at(90, 150))
	await _shoot(p, Vector2.DOWN)
	assert_float(_hp(below)).is_equal(WALKER_HP - 10.0)


func test_aim_assist_bends_the_shot_onto_an_enemy_in_the_cone() -> void:
	var p: Player = _rig()
	var w: Walker = _walker(_at(20, 250))  # 85 px off the straight line
	await _shoot(p)
	assert_float(_hp(w)).is_equal(WALKER_HP - 10.0)
	assert_float(rad_to_deg(_kit(p).shot_dir.angle())).is_equal_approx(20.0, 0.01)


func test_no_aim_assist_outside_the_cone() -> void:
	var p: Player = _rig()
	var w: Walker = _walker(_at(40, 150))
	await _shoot(p)
	assert_float(_hp(w)).is_equal(WALKER_HP)


func test_wall_stops_the_bullet() -> void:
	var p: Player = _rig()
	var wall := StaticBody2D.new()
	wall.collision_layer = CollisionLayers.WORLD
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(16, 200)
	shape.shape = rect
	wall.add_child(shape)
	add_child(auto_free(wall))
	wall.global_position = ORIGIN + Vector2(100, 0)
	var behind: Walker = _walker(_at(0, 160))
	await get_tree().physics_frame
	await _shoot(p)
	assert_float(_hp(behind)).is_equal(WALKER_HP)


# --- ricochet ---

func test_bounce_reaches_the_nearest_other_enemy_within_140_px() -> void:
	var p: Player = _rig()
	var first: Walker = _walker(_at(0, 120))
	var nearest: Walker = _walker(Vector2(120, 100))  # 100 px from the first
	var further: Walker = _walker(Vector2(120, -130))  # 130 px from the first
	await _shoot(p)
	assert_float(_hp(first)).is_equal(WALKER_HP - 10.0)
	assert_float(_hp(nearest)).is_equal_approx(WALKER_HP - 8.0, 0.0001)
	assert_float(_hp(further)).is_equal(WALKER_HP)


func test_no_bounce_when_the_next_enemy_is_out_of_range() -> void:
	var p: Player = _rig()
	var first: Walker = _walker(_at(0, 120))
	var other: Walker = _walker(Vector2(120, 145))  # 145 px from the first
	await _shoot(p)
	assert_float(_hp(first)).is_equal(WALKER_HP - 10.0)
	assert_float(_hp(other)).is_equal(WALKER_HP)


func test_chain_never_hits_the_same_enemy_twice() -> void:
	Tuning.globals.max_bounces = 3
	var p: Player = _rig()
	var a: Walker = _walker(_at(0, 120))
	var b: Walker = _walker(Vector2(120, 90))
	var shots: Array = _count(_kit(p).shot_fired)
	await _drive(p, 1, true)
	var bounces: Array = _bounces(shots[0] as Projectile)
	await _settle(p)
	assert_float(_hp(a)).is_equal(WALKER_HP - 10.0)
	assert_float(_hp(b)).is_equal_approx(WALKER_HP - 8.0, 0.0001)
	assert_array(bounces).is_equal([b])


@warning_ignore("unused_parameter")
func test_max_bounces_gives_that_many_bounces_with_decaying_damage(
		max_bounces: int, expected: Array, test_parameters := [
			[1, [10.0, 8.0]],
			[2, [10.0, 8.0, 6.4]],
			[3, [10.0, 8.0, 6.4, 5.12]],
		]) -> void:
	Tuning.globals.max_bounces = max_bounces
	var p: Player = _rig()
	# A column of Walkers 100 px apart, the first straight ahead.
	var walkers: Array[Walker] = []
	for i: int in 5:
		walkers.append(_walker(Vector2(120, 100 * i)))
	var shots: Array = _count(_kit(p).shot_fired)
	await _drive(p, 1, true)
	var bounces: Array = _bounces(shots[0] as Projectile)
	await _settle(p)
	assert_int(bounces.size()).is_equal(max_bounces)
	for i: int in walkers.size():
		var taken: float = float(expected[i]) if i < expected.size() else 0.0
		assert_float(_hp(walkers[i])).override_failure_message(
			"walker %d" % i).is_equal_approx(WALKER_HP - taken, 0.0001)


func test_bounce_damage_uses_the_matchup() -> void:
	Tuning.matchups.set_dealt(&"gunslinger", &"walker", 1.5)
	var p: Player = _rig()
	var first: Walker = _walker(_at(0, 120))
	var second: Walker = _walker(Vector2(120, 100))
	await _shoot(p)
	assert_float(_hp(first)).is_equal_approx(WALKER_HP - 15.0, 0.0001)
	assert_float(_hp(second)).is_equal_approx(WALKER_HP - 12.0, 0.0001)


func test_bounce_lands_after_the_hop_not_at_once() -> void:
	var p: Player = _rig()
	var first: Walker = _walker(_at(0, 30))
	var second: Walker = _walker(Vector2(30, 100))
	var shots: Array = _count(_kit(p).shot_fired)
	await _drive(p, 1, true)
	var bullet: Projectile = shots[0] as Projectile
	var hits: Array = _count(bullet.hit)
	for i: int in 20:
		if not hits.is_empty():
			break
		await _drive(p, 1)
	assert_array(hits).has_size(1)
	assert_float(_hp(first)).is_equal(WALKER_HP - 10.0)
	assert_float(_hp(second)).is_equal(WALKER_HP)
	assert_int(bullet.state).is_equal(Projectile.State.BOUNCING)
	await _drive(p, 1)
	assert_float(_hp(second)).is_equal(WALKER_HP)  # still hopping (0.05 s)
	await _drive(p, 3)
	assert_float(_hp(second)).is_equal_approx(WALKER_HP - 8.0, 0.0001)


func test_bounce_range_is_read_from_tuning() -> void:
	Tuning.globals.bounce_range = 200.0
	var p: Player = _rig()
	var first: Walker = _walker(_at(0, 120))
	var other: Walker = _walker(Vector2(120, 180))
	await _shoot(p)
	assert_float(_hp(other)).is_equal_approx(WALKER_HP - 8.0, 0.0001)


func test_a_bullet_that_hits_ends_there_without_a_bounce_target() -> void:
	var p: Player = _rig()
	var w: Walker = _walker(_at(0, 100))
	var behind: Walker = _walker(_at(0, 300))  # on the line, but 200 px away
	await _shoot(p)
	assert_float(_hp(w)).is_equal(WALKER_HP - 10.0)
	assert_float(_hp(behind)).is_equal(WALKER_HP)


func test_dead_enemies_are_passed_over() -> void:
	var p: Player = _rig()
	var dead: Walker = _walker(_at(0, 80))
	dead.receive_hit(_kill_hit())
	assert_bool(dead.alive).is_false()
	var behind: Walker = _walker(_at(0, 200))
	await _shoot(p)
	assert_float(_hp(behind)).is_equal(WALKER_HP - 10.0)


func _kill_hit() -> Hitbox:
	var hb: Hitbox = auto_free(Hitbox.new()) as Hitbox
	hb.damage = 1000.0
	hb.source_id = &"gunslinger"
	return hb


# --- fire interval ---

func test_tap_fires_one_shot() -> void:
	var p: Player = _rig()
	var shots: Array = _count(_kit(p).shot_fired)
	await _drive(p, 1, true)
	await _drive(p, 30)
	assert_int(shots.size()).is_equal(1)


## Slice 2 chunk 0b: one press = one shot; the 0.30 s interval is the
## fastest rhythm, reached by pressing every other tick (mashing).
func test_mashing_attack_fires_every_0_30_s() -> void:
	var p: Player = _rig()
	var kit: GunslingerKit = _kit(p)
	var fired_at: Array[int] = []
	var tick: Array[int] = [0]
	kit.shot_fired.connect(func(_b: Projectile) -> void: fired_at.append(tick[0]))
	for i: int in 60:
		tick[0] = i
		p.step(DT, Vector2.ZERO, Vector2.ZERO, false, false, i % 2 == 0, false)
		await get_tree().physics_frame
	assert_array(fired_at).is_equal([0, 18, 36, 54])
	await _settle(p)


func test_attack_interval_is_read_from_tuning() -> void:
	Tuning.hero(&"gunslinger").attack_interval = 0.5
	var p: Player = _rig()
	var shots: Array = _count(_kit(p).shot_fired)
	for i: int in 30:  # mash: a press every other tick for 1 s
		await _drive(p, 1, true)
		await _drive(p, 1)
	assert_int(shots.size()).is_equal(2)
	await _settle(p)


# --- Fan Volley ---

func test_fan_volley_fires_5_bullets_across_60_degrees() -> void:
	var p: Player = _rig()
	var kit: GunslingerKit = _kit(p)
	var shots: Array = _count(kit.shot_fired)
	var volleys: Array = _count(kit.volley_fired)
	await _drive(p, 1, false, true)
	assert_int(volleys.size()).is_equal(1)
	assert_int(shots.size()).is_equal(5)
	var expected: Array[float] = [-30.0, -15.0, 0.0, 15.0, 30.0]
	for i: int in 5:
		var bullet: Projectile = shots[i] as Projectile
		assert_float(rad_to_deg(bullet.flight.direction.angle())).is_equal_approx(expected[i], 0.001)
		assert_float(bullet.damage).is_equal(8.0)
	await _settle(p)


func test_fan_volley_follows_the_aim() -> void:
	var p: Player = _rig()
	var shots: Array = _count(_kit(p).shot_fired)
	await _drive(p, 1, false, true, Vector2.UP)
	assert_float(rad_to_deg((shots[2] as Projectile).flight.direction.angle())).is_equal_approx(-90.0, 0.001)
	await _settle(p)


func test_fan_volley_bullets_each_deal_8_and_ricochet() -> void:
	var p: Player = _rig()
	var ahead: Walker = _walker(_at(0, 120))
	var bounce: Walker = _walker(Vector2(120, -100))  # off every fan line
	await _drive(p, 1, false, true)
	await _settle(p)
	assert_float(_hp(ahead)).is_equal(WALKER_HP - 8.0)
	assert_float(_hp(bounce)).is_equal_approx(WALKER_HP - 6.4, 0.0001)


func test_fan_volley_starts_a_7_s_cooldown() -> void:
	var p: Player = _rig()
	var slot: HeroSlot = p.party.active_slot()
	var volleys: Array = _count(_kit(p).volley_fired)
	await _drive(p, 1, false, true)
	await _drive(p, 1)
	assert_bool(slot.skill_cd.is_ready()).is_false()
	assert_float(slot.skill_cd.duration).is_equal(7.0)
	await _drive(p, 1, false, true)  # press again during the cooldown
	await _drive(p, 1)
	assert_int(volleys.size()).is_equal(1)
	await _drive(p, 418)  # 420 ticks = 7 s since the volley
	assert_bool(slot.skill_cd.is_ready()).is_true()
	await _drive(p, 1, false, true)
	assert_int(volleys.size()).is_equal(2)
	await _settle(p)


func test_holding_skill_fires_one_volley_only() -> void:
	var p: Player = _rig()
	var volleys: Array = _count(_kit(p).volley_fired)
	await _drive(p, 500, false, true)  # longer than the cooldown, never let go
	assert_int(volleys.size()).is_equal(1)
	await _settle(p)


func test_volley_does_not_use_the_attack_interval() -> void:
	var p: Player = _rig()
	var shots: Array = _count(_kit(p).shot_fired)
	await _drive(p, 1, true, true)
	assert_int(shots.size()).is_equal(6)
	await _settle(p)


# --- swap ---

func test_bullets_keep_flying_after_a_swap() -> void:
	var p: Player = _rig()
	var w: Walker = _walker(_at(0, 200))
	await _drive(p, 125)  # the swap cooldown from _rig is over
	await _drive(p, 1, true)
	p.step(DT, Vector2.ZERO, Vector2.ZERO, false, true)  # back to the Brute
	assert_str(String(p.active_hero_id())).is_equal("brute")
	await _settle(p)
	assert_float(_hp(w)).is_equal(WALKER_HP - 10.0)


func test_stowed_gunslinger_does_not_shoot() -> void:
	var p: Player = _rig()
	await _drive(p, 130)
	p.step(DT, Vector2.ZERO, Vector2.ZERO, false, true)  # back to the Brute
	var shots: Array = _count(_kit(p).shot_fired)
	await _drive(p, 30, true, true)
	assert_array(shots).is_empty()


func test_skill_held_through_a_swap_does_not_fire_until_pressed_again() -> void:
	var p: Player = _rig()
	var volleys: Array = _count(_kit(p).volley_fired)
	await _drive(p, 130)
	p.step(DT, Vector2.ZERO, Vector2.ZERO, false, true, false, true)  # to the Brute
	await _drive(p, 130)
	p.step(DT, Vector2.ZERO, Vector2.ZERO, false, true, false, true)  # back, E still held
	await _drive(p, 5, false, true)
	assert_array(volleys).is_empty()
	await _drive(p, 1)
	await _drive(p, 1, false, true)
	assert_int(volleys.size()).is_equal(1)
	await _settle(p)


func test_volley_cooldown_ticks_in_the_background() -> void:
	var p: Player = _rig()
	var slot: HeroSlot = p.party.slots[1]
	await _drive(p, 1, false, true)
	await _drive(p, 1)
	p.step(DT, Vector2.ZERO, Vector2.ZERO, false, true)  # to the Brute
	await _drive(p, 417)
	assert_bool(slot.skill_cd.is_ready()).is_true()


# --- input actions ---

func test_attack_action_shoots() -> void:
	var runner: GdUnitSceneRunner = scene_runner(RIG)
	var p: Player = runner.scene() as Player
	p.step(DT, Vector2.ZERO, Vector2.ZERO, false, true)  # to the Gunslinger
	var shots: Array = _count(_kit(p).shot_fired)
	runner.simulate_action_press("p1_attack")
	await runner.simulate_frames(2)
	runner.simulate_action_release("p1_attack")
	await runner.simulate_frames(1)
	assert_int(shots.size()).is_equal(1)


func test_skill_action_fires_a_volley() -> void:
	var runner: GdUnitSceneRunner = scene_runner(RIG)
	var p: Player = runner.scene() as Player
	p.step(DT, Vector2.ZERO, Vector2.ZERO, false, true)  # to the Gunslinger
	var volleys: Array = _count(_kit(p).volley_fired)
	runner.simulate_action_press("p1_skill")
	for i: int in 3:
		await get_tree().physics_frame
	runner.simulate_action_release("p1_skill")
	await get_tree().physics_frame
	assert_int(volleys.size()).is_equal(1)
