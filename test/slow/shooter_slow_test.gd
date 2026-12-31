extends GdUnitTestSuite
## Slow half of test/scene/shooter_test.gd: tests that took 0.2 s or more each
## in the 16 Dec 2026 timing. tools/test.sh dev leaves this folder out.
##
## Slice 3 chunk 3: the Shooter and enemy bullets (plan section 4.3). Its
## stats and layers, keeping 160 to 240 px, the 0.5 s glow and one bullet at
## the glow-start position, 2.2 s between shots, the bullet's 400 px range and
## walls, half damage through a dash (enemy bullets only), bullets that
## nothing can hit or destroy, and the matchup rows.
##
## The player and the Shooter have their own physics processing switched
## off, so only the ticks the test drives happen. Bullets are driven by hand
## too, except where a hit must land: overlaps need a physics frame.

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


func test_bullet_hits_a_player_once_and_is_gone() -> void:
	var p: Player = _rig(&"gunslinger", &"brute")
	var b: EnemyBullet = _bullet(ORIGIN + Vector2(-30, 0), Vector2.RIGHT, true)
	var gone: Array = _expiries(b)
	await _frames(20)
	assert_array(gone).has_size(1)
	assert_bool(is_instance_valid(b)).is_false()
	assert_float(_hp(p)).is_equal(_max(p) - BULLET_DAMAGE)


func test_bullet_passes_through_enemies() -> void:
	var w: Walker = auto_free(load(WALKER).instantiate()) as Walker
	add_child(w)
	w.set_physics_process(false)
	w.global_position = ORIGIN + Vector2(30, 0)
	var b: EnemyBullet = _bullet(ORIGIN, Vector2.RIGHT, true)
	await _frames(20)
	assert_bool(b.is_done()).is_false()
	assert_float(w.health.current).is_equal(w.health.max_hp)


# --- the rich one, with real bullets ---

func test_the_rich_shooter_blames_her_gun_for_a_dodged_bullet_and_not_for_a_hit() -> void:
	for dodges: bool in [true, false]:
		var p: Player = _rig()
		var s: Shooter = _shooter(Vector2(200, 0))
		s.rich = true
		var full: float = _hp(p)
		_tick(s, 32)  # The glow, then the shot.
		if dodges:
			p.global_position = ORIGIN + Vector2(0, 80)
		var blamed: bool = false
		for i: int in 110:
			await get_tree().physics_frame
			s.step(DT)
			blamed = blamed or s.is_blaming()
		assert_bool(blamed).is_equal(dodges)
		assert_bool(_hp(p) < full).is_equal(not dodges)
		s.free()
