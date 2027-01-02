extends GdUnitTestSuite
## Slice 3 chunk 3: the Shooter and enemy bullets (plan section 4.3). Its
## stats and layers, keeping 160 to 240 px, the 0.5 s glow and one bullet at
## the glow-start position, 2.2 s between shots, the bullet's 400 px range and
## walls, half damage through a dash (enemy bullets only), bullets that
## nothing can hit or destroy, and the matchup rows.
##
## The player and the Shooter have their own physics processing switched
## off, so only the ticks the test drives happen. Bullets are driven by hand
## too, except where a hit must land: overlaps need a physics frame.
##
## Tests of 0.2 s or more (16 Dec 2026 timing) are in test/slow/shooter_slow_test.gd;
## tools/test.sh dev leaves that folder out.

const DT: float = 1.0 / 60.0
const RIG: String = "res://scenes/player_rig.tscn"
const SHOOTER: String = "res://scenes/shooter.tscn"
const WALKER: String = "res://scenes/walker.tscn"
const ORIGIN: Vector2 = Vector2(400, 400)
const BULLET_DAMAGE: float = 8.0

var _bullets: Array[EnemyBullet] = []


func after_test() -> void:
	for b: EnemyBullet in _bullets:
		if is_instance_valid(b) and not b.is_queued_for_deletion():
			b.free()
	_bullets.clear()
	Tuning.load_all()


## A frozen rig at ORIGIN; [param first] is active, [param second] stowed.
func _rig(first: StringName = &"brute", second: StringName = &"gunslinger") -> Player:
	var p: Player = scene_runner(RIG).scene() as Player
	p.set_physics_process(false)
	p.global_position = ORIGIN
	var ids: Array[StringName] = [first, second]
	p.setup_party(ids)
	return p


## A frozen Shooter at [param offset] from ORIGIN. Its bullets are recorded.
func _shooter(offset: Vector2) -> Shooter:
	var s: Shooter = auto_free(load(SHOOTER).instantiate()) as Shooter
	add_child(s)
	s.set_physics_process(false)
	s.global_position = ORIGIN + offset
	s.shot.connect(func(b: EnemyBullet) -> void: _keep(b))
	return s


func _keep(b: EnemyBullet) -> EnemyBullet:
	_bullets.append(b)
	return b


## A bullet at [param at] flying along [param dir], frozen (driven by hand
## unless [param live]).
func _bullet(at: Vector2, dir: Vector2, live: bool = false) -> EnemyBullet:
	var b := EnemyBullet.new()
	b.launch(Vector2.ZERO, dir, 180.0, 400.0, BULLET_DAMAGE, null, &"shooter")
	add_child(b)
	b.global_position = at
	b.set_physics_process(live)
	return _keep(b)


func _wall(at: Vector2, size: Vector2) -> StaticBody2D:
	var body: StaticBody2D = auto_free(StaticBody2D.new()) as StaticBody2D
	body.collision_layer = CollisionLayers.WORLD
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	body.add_child(shape)
	add_child(body)
	body.global_position = at
	return body


func _hp(p: Player) -> float:
	return p.party.active_slot().health.current


func _max(p: Player) -> float:
	return p.party.active_slot().health.max_hp


## Records [signal EnemyBullet.expired] (a spent bullet is freed, so tests
## never touch it afterwards).
func _expiries(b: EnemyBullet) -> Array:
	var got: Array = []
	b.expired.connect(func(x: EnemyBullet) -> void: got.append(x))
	return got


## Ticks the Shooter [param ticks] times (no physics frames).
func _tick(s: Shooter, ticks: int) -> void:
	for i: int in ticks:
		s.step(DT)


## Lets a bullet fly onto whatever it overlaps: [param frames] physics frames.
func _frames(frames: int) -> void:
	for i: int in frames:
		await get_tree().physics_frame


# --- setup ---

func test_shooter_uses_the_shooter_stats_and_layers() -> void:
	var s: Shooter = _shooter(Vector2(200, 0))
	assert_str(String(s.enemy_id)).is_equal("shooter")
	assert_float(s.health.max_hp).is_equal(30.0)
	assert_float(s.stats.move_speed).is_equal(60.0)
	assert_bool(s.is_in_group(&"enemies")).is_true()
	assert_int(s.collision_layer).is_equal(CollisionLayers.ENEMIES)


func test_bullet_is_an_enemy_attack_on_players_only() -> void:
	var b: EnemyBullet = _bullet(ORIGIN, Vector2.RIGHT)
	assert_int(b.collision_layer).is_equal(CollisionLayers.ENEMY_ATTACKS)
	assert_int(b.collision_mask).is_equal(CollisionLayers.PLAYERS)
	assert_bool(b.monitorable).is_false()
	assert_bool(b.enemy_bullet).is_true()


# --- distance band ---

func test_steps_back_from_a_player_closer_than_160_px() -> void:
	_rig()
	var s: Shooter = _shooter(Vector2(100, 0))
	s.brain.interval.start()  # not shooting yet: only the walk is tested
	_tick(s, 60)
	var dist: float = s.global_position.distance_to(ORIGIN)
	assert_float(dist).is_equal_approx(160.0, 1.5)


func test_closes_in_on_a_player_farther_than_240_px() -> void:
	_rig()
	var s: Shooter = _shooter(Vector2(0, 330))
	s.brain.interval.start()
	_tick(s, 60)
	assert_float(s.global_position.distance_to(ORIGIN)).is_equal_approx(270.0, 0.5)
	_tick(s, 60)
	assert_float(s.global_position.distance_to(ORIGIN)).is_less_equal(241.0)
	assert_float(s.global_position.distance_to(ORIGIN)).is_greater_equal(230.0)


func test_strafes_slowly_inside_the_band() -> void:
	_rig()
	var s: Shooter = _shooter(Vector2(200, 0))
	s.brain.interval.duration = 100.0
	s.brain.interval.start()
	_tick(s, 30)
	var moved: Vector2 = s.global_position - (ORIGIN + Vector2(200, 0))
	# 30 px/s sideways for 0.5 s, nearly perpendicular to the player.
	assert_float(moved.length()).is_equal_approx(15.0, 0.5)
	assert_float(absf(moved.y)).is_greater(14.0)


func test_a_dormant_shooter_neither_moves_nor_shoots() -> void:
	_rig()
	var s: Shooter = _shooter(Vector2(100, 0))
	s.dormant = true
	var at: Vector2 = s.global_position
	_tick(s, 180)
	assert_vector(s.global_position).is_equal(at)
	assert_array(_bullets).is_empty()


# --- glow and shot ---

func test_glows_0_5_s_then_fires_exactly_one_bullet_at_the_glow_start_position() -> void:
	var p: Player = _rig()
	var s: Shooter = _shooter(Vector2(200, 0))
	_tick(s, 1)
	assert_bool(s.brain.is_glowing()).is_true()
	var at: Vector2 = s.global_position
	# The player steps away during the glow; the shot still goes to ORIGIN.
	p.global_position = ORIGIN + Vector2(0, 80)
	_tick(s, 29)
	assert_array(_bullets).is_empty()
	assert_vector(s.global_position).is_equal(at)  # stands still while glowing
	_tick(s, 1)
	assert_array(_bullets).has_size(1)
	var b: EnemyBullet = _bullets[0]
	assert_vector(b.global_position).is_equal(at)
	assert_vector(b.flight.direction).is_equal_approx(Vector2.LEFT, Vector2(0.0001, 0.0001))
	assert_float(b.damage).is_equal(BULLET_DAMAGE)
	assert_float(b.flight.speed).is_equal(180.0)
	assert_float(b.flight.max_range).is_equal(400.0)
	_tick(s, 60)
	assert_array(_bullets).has_size(1)


func test_2_2_s_between_shots() -> void:
	_rig()
	var s: Shooter = _shooter(Vector2(200, 0))
	var ticks: Array[int] = []
	var n: Array[int] = [0]
	s.shot.connect(func(_b: EnemyBullet) -> void: ticks.append(n[0]))
	for i: int in 60 * 5:
		n[0] += 1
		s.stats.strafe_speed = 0.0
		s.step(DT)
	assert_int(ticks.size()).is_equal(3)
	assert_int(ticks[1] - ticks[0]).is_equal(132)  # 2.2 s at 60 ticks/s
	assert_int(ticks[2] - ticks[1]).is_equal(132)


func test_a_shooter_killed_mid_glow_fires_nothing() -> void:
	_rig()
	var s: Shooter = _shooter(Vector2(200, 0))
	_tick(s, 10)
	s.health.damage(1000.0)
	s._die()
	_tick(s, 60)
	assert_array(_bullets).is_empty()


# --- the bullet ---

func test_bullet_flies_400_px_then_expires() -> void:
	var b: EnemyBullet = _bullet(ORIGIN, Vector2.RIGHT)
	var gone: Array = []
	b.expired.connect(func(x: EnemyBullet) -> void: gone.append(x))
	# 400 px at 180 px/s is 2.22 s: 134 ticks.
	for i: int in 133:
		b.step(DT)
	assert_bool(b.is_done()).is_false()
	b.step(DT)
	assert_float(b.travelled()).is_equal_approx(400.0, 0.001)
	b.step(DT)
	assert_bool(b.is_done()).is_true()
	assert_array(gone).has_size(1)
	assert_float(b.global_position.x - ORIGIN.x).is_equal_approx(400.0, 0.001)


func test_bullet_is_stopped_by_a_wall() -> void:
	_wall(ORIGIN + Vector2(100, 0), Vector2(20, 200))
	await _frames(1)
	var b: EnemyBullet = _bullet(ORIGIN, Vector2.RIGHT)
	for i: int in 60:
		if b.is_done():
			break
		b.step(DT)
	assert_bool(b.is_done()).is_true()
	assert_float(b.travelled()).is_less(100.0)


# --- matchups ---

func test_taken_matchups_apply_to_bullets() -> void:
	for pair: Array in [[&"brute", 1.2], [&"gunslinger", 1.0], [&"vampire", 1.2]]:
		var p: Player = _rig(pair[0] as StringName, &"brute" if pair[0] != &"brute" else &"gunslinger")
		var b: EnemyBullet = _bullet(ORIGIN + Vector2(-30, 0), Vector2.RIGHT)
		p.receive_hit(b)
		assert_float(_max(p) - _hp(p)).override_failure_message(String(pair[0])) \
			.is_equal_approx(BULLET_DAMAGE * float(pair[1]), 0.001)


func test_dealt_matchups_apply_to_the_shooter() -> void:
	for pair: Array in [[&"brute", 1.0], [&"gunslinger", 1.15], [&"vampire", 1.0]]:
		var s: Shooter = _shooter(Vector2(200, 0))
		var hb: Hitbox = auto_free(Hitbox.new()) as Hitbox
		hb.source_id = pair[0] as StringName
		hb.damage = 10.0
		s.receive_hit(hb)
		assert_float(s.health.current).override_failure_message(String(pair[0])) \
			.is_equal_approx(30.0 - 10.0 * float(pair[1]), 0.001)


# --- dashing ---

func test_a_dashing_hero_takes_half_from_a_bullet() -> void:
	var p: Player = _rig(&"gunslinger", &"brute")
	p.step(DT, Vector2.UP, Vector2.ZERO, true)
	assert_bool(p.party.active_slot().dash.is_dashing()).is_true()
	p.receive_hit(_bullet(ORIGIN + Vector2(-30, 0), Vector2.RIGHT))
	assert_float(_max(p) - _hp(p)).is_equal_approx(BULLET_DAMAGE * 0.5, 0.001)


func test_half_damage_takes_the_matchup_too_and_the_live_multiplier() -> void:
	var p: Player = _rig(&"brute", &"gunslinger")
	Tuning.globals.dash_bullet_mult = 0.25
	p.step(DT, Vector2.UP, Vector2.ZERO, true)
	p.receive_hit(_bullet(ORIGIN + Vector2(-30, 0), Vector2.RIGHT))
	assert_float(_max(p) - _hp(p)).is_equal_approx(BULLET_DAMAGE * 0.25 * 1.2, 0.001)


func test_a_dashing_hero_takes_nothing_from_a_melee_hit() -> void:
	var p: Player = _rig(&"gunslinger", &"brute")
	p.step(DT, Vector2.UP, Vector2.ZERO, true)
	var melee: Hitbox = auto_free(Hitbox.new()) as Hitbox
	melee.source_id = &"walker"
	melee.damage = 10.0
	p.receive_hit(melee)
	assert_float(_hp(p)).is_equal(_max(p))


func test_a_live_bullet_through_a_dash_deals_half() -> void:
	var p: Player = _rig(&"gunslinger", &"brute")
	var b: EnemyBullet = _bullet(ORIGIN + Vector2(-20, 0), Vector2.RIGHT, true)
	var gone: Array = _expiries(b)
	await _frames(1)
	p.step(DT, Vector2.UP, Vector2.ZERO, true)
	# The rig is frozen, so its dash stays on while the bullet flies in.
	await _frames(12)
	assert_bool(p.party.active_slot().dash.is_dashing()).is_true()
	assert_array(gone).has_size(1)
	assert_float(_max(p) - _hp(p)).is_equal_approx(BULLET_DAMAGE * 0.5, 0.001)


func test_not_dashing_takes_full_bullet_damage() -> void:
	var p: Player = _rig(&"gunslinger", &"brute")
	p.receive_hit(_bullet(ORIGIN + Vector2(-30, 0), Vector2.RIGHT))
	assert_float(_max(p) - _hp(p)).is_equal(BULLET_DAMAGE)


func test_swap_in_invulnerability_still_blocks_a_bullet() -> void:
	var p: Player = _rig(&"gunslinger", &"brute")
	p.step(DT, Vector2.ZERO, Vector2.ZERO, false, true)
	assert_str(String(p.active_hero_id())).is_equal("brute")
	assert_bool(p.is_invulnerable()).is_true()
	p.receive_hit(_bullet(ORIGIN + Vector2(-30, 0), Vector2.RIGHT))
	assert_float(_hp(p)).is_equal(_max(p))
	# A dash right after the swap is still covered by the swap.
	p.step(DT, Vector2.UP, Vector2.ZERO, true)
	assert_bool(p.party.active_slot().dash.is_dashing()).is_true()
	p.receive_hit(_bullet(ORIGIN + Vector2(-30, 0), Vector2.RIGHT))
	assert_float(_hp(p)).is_equal(_max(p))


func test_the_vampire_dash_strike_dodges_bullets_fully() -> void:
	var p: Player = _rig(&"vampire", &"brute")
	for i: int in 24:
		p.step(DT, Vector2.ZERO, Vector2.RIGHT, false, false, false, true)
	p.step(DT, Vector2.ZERO, Vector2.RIGHT, false, false, false, false)
	assert_bool(p.active_kit().is_invulnerable()).is_true()
	p.receive_hit(_bullet(ORIGIN + Vector2(-30, 0), Vector2.RIGHT))
	assert_float(_hp(p)).is_equal(_max(p))


# --- bullets cannot be hit or destroyed ---

func test_no_player_attack_can_touch_an_enemy_bullet() -> void:
	var b: EnemyBullet = _bullet(ORIGIN, Vector2.RIGHT)
	var p: Player = _rig(&"brute", &"gunslinger")
	var brute: BruteKit = p.kits[0] as BruteKit
	var gun: GunslingerKit = p.kits[1] as GunslingerKit
	for hb: Hitbox in [brute.punch_hitbox, brute.wave_hitbox]:
		assert_int(hb.collision_mask & CollisionLayers.ENEMY_ATTACKS).is_equal(0)
	var shot: Projectile = auto_free(load("res://scenes/projectile.tscn").instantiate()) as Projectile
	assert_int(shot.collision_mask & CollisionLayers.ENEMY_ATTACKS).is_equal(0)
	assert_object(gun).is_not_null()
	assert_bool(b.monitorable).is_false()


func test_a_charged_shockwave_and_a_player_bullet_pass_through_an_enemy_bullet() -> void:
	var p: Player = _rig(&"brute", &"gunslinger")
	var b: EnemyBullet = _bullet(ORIGIN + Vector2(40, 0), Vector2.UP)
	var brute: BruteKit = p.kits[0] as BruteKit
	brute.fire_shockwave(true, Vector2.RIGHT)
	var shot: Projectile = load("res://scenes/projectile.tscn").instantiate() as Projectile
	shot.launch(ORIGIN + Vector2(10, 0), Vector2.RIGHT, 420.0, 360.0, 10.0, p, &"gunslinger",
		Tuning.globals)
	add_child(shot)
	shot.set_physics_process(false)
	await _frames(3)
	brute.wave_hitbox.poll()
	for i: int in 10:
		shot.step(DT)
		await _frames(1)
	assert_bool(b.is_done()).is_false()
	assert_bool(is_instance_valid(b)).is_true()
	# The player bullet flew on past it.
	assert_bool(shot.is_done()).is_false()
	assert_float(shot.global_position.x).is_greater(b.global_position.x)
	shot.free()


# --- the rich one blames her gun after a miss ---

## A rich Shooter 200 px right of the rig, and her frozen bullet at it.
func _rich_shot() -> Array:
	var p: Player = _rig()
	var s: Shooter = _shooter(Vector2(200, 0))
	s.rich = true
	var b: EnemyBullet = s.fire_at(p.global_position)
	b.set_physics_process(false)
	return [p, s, b]


func test_the_rich_shooter_stops_to_blame_her_gun_once_the_bullet_is_past() -> void:
	var made: Array = _rich_shot()
	var s: Shooter = made[1]
	var b: EnemyBullet = made[2]
	b.global_position = ORIGIN + Vector2(-Shooter.PAST + 1.0, 60.0)
	_tick(s, 1)
	assert_bool(s.is_blaming()).is_false()
	b.global_position.x -= 2.0
	s.brain.reset()
	_tick(s, 1)
	assert_bool(s.is_blaming()).is_true()
	assert_bool(s.brain.is_glowing()).is_false()
	var at: Vector2 = s.global_position
	_tick(s, 58)
	assert_bool(s.is_blaming()).is_true()
	assert_vector(s.global_position).is_equal(at)
	assert_bool(s.brain.is_glowing()).is_false()
	_tick(s, 3)
	assert_bool(s.is_blaming()).is_false()
	assert_bool(s.brain.is_glowing()).is_true()


func test_a_bullet_in_a_wall_is_a_miss_and_one_in_a_hero_is_not() -> void:
	var made: Array = _rich_shot()
	var s: Shooter = made[1]
	var b: EnemyBullet = made[2]
	b.hit.emit(null)
	b._finish()
	_tick(s, 1)
	assert_bool(s.is_blaming()).is_false()
	b = s.fire_at(ORIGIN)
	b._finish()
	assert_bool(s.is_blaming()).is_true()


func test_a_miss_drops_a_glow_and_only_the_rich_one_minds() -> void:
	var made: Array = _rich_shot()
	var s: Shooter = made[1]
	_tick(s, 1)
	assert_bool(s.brain.is_glowing()).is_true()
	(made[2] as EnemyBullet)._finish()
	assert_bool(s.brain.is_glowing()).is_false()
	var poor: Shooter = _shooter(Vector2(0, 200))
	poor.fire_at(ORIGIN)._finish()
	assert_bool(poor.is_blaming()).is_false()


func test_a_leash_and_death_end_the_blaming() -> void:
	var s: Shooter = _rich_shot()[1]
	s._on_missed()
	s.start_leash()
	assert_bool(s.is_blaming()).is_false()
	s._on_missed()
	assert_bool(s.is_blaming()).is_false()
	var other: Shooter = _shooter(Vector2(0, 200))
	other.rich = true
	other._on_missed()
	other._die()
	assert_bool(other.is_blaming()).is_false()
