extends GdUnitTestSuite
## Chunk 5: the Brute kit. Punch arc and timing, Shockwave tap/hold, shield
## break on a stub target, charge slow, cooldowns, swap, and input.
##
## The player and the Walkers have their own physics processing switched off,
## so only the ticks the test drives happen. Hitboxes still poll in their own
## physics step, so every driven tick also waits one physics frame.
##
## Tests of 0.2 s or more (16 Dec 2026 timing) are in test/slow/brute_kit_slow_test.gd;
## tools/test.sh dev leaves that folder out.

const DT: float = 1.0 / 60.0
const RIG: String = "res://scenes/player_rig.tscn"
const WALKER: String = "res://scenes/walker.tscn"
const ORIGIN: Vector2 = Vector2(400, 400)


func after_test() -> void:
	Tuning.load_all()


func _rig() -> Player:
	var p: Player = scene_runner(RIG).scene() as Player
	p.set_physics_process(false)
	p.global_position = ORIGIN
	return p


func _kit(p: Player) -> BruteKit:
	return p.kits[0] as BruteKit


## A frozen Walker at [param offset] from the player's start.
func _walker(offset: Vector2) -> Walker:
	var w: Walker = auto_free(load(WALKER).instantiate()) as Walker
	add_child(w)
	w.set_physics_process(false)
	w.global_position = ORIGIN + offset
	return w


func _at(deg: float, dist: float) -> Vector2:
	return Vector2.from_angle(deg_to_rad(deg)) * dist


## Drives [param p] for [param ticks] ticks, one physics frame each.
func _drive(p: Player, ticks: int, attack: bool = false, skill: bool = false,
		move: Vector2 = Vector2.ZERO, aim: Vector2 = Vector2.ZERO) -> void:
	for i: int in ticks:
		p.step(DT, move, aim, false, false, attack, skill)
		await get_tree().physics_frame


## Physics frames with no player input (lets live hitboxes finish polling).
func _settle(p: Player, ticks: int = 12) -> void:
	await _drive(p, ticks)


func _hp(w: Enemy) -> float:
	return w.health.current


func _count(sig: Signal) -> Array:
	var got: Array = []
	sig.connect(func(arg: Variant) -> void: got.append(arg))
	return got


## A charged release: hold 48 ticks (0.8 s), let go.
func _charged_release(p: Player, aim: Vector2 = Vector2.ZERO) -> void:
	await _drive(p, 48, false, true, Vector2.ZERO, aim)
	await _drive(p, 1, false, false, Vector2.ZERO, aim)


# --- setup ---

func test_brute_has_a_brute_kit_and_the_gunslinger_its_own() -> void:
	var p: Player = _rig()
	assert_int(p.kits.size()).is_equal(2)
	assert_object(p.kits[0]).is_instanceof(BruteKit)
	assert_object(p.kits[1]).is_instanceof(GunslingerKit)
	assert_bool(p.active_kit() == p.kits[0]).is_true()
	assert_bool(p.kits[0].get_parent() == p).is_true()


func test_brute_hitboxes_are_player_attacks_against_enemies() -> void:
	var kit: BruteKit = _kit(_rig())
	for hb: Hitbox in [kit.punch_hitbox, kit.wave_hitbox]:
		assert_int(hb.collision_layer).is_equal(CollisionLayers.PLAYER_ATTACKS)
		assert_int(hb.collision_mask).is_equal(CollisionLayers.ENEMIES)
		assert_str(String(hb.source_id)).is_equal("brute")
		assert_bool(hb.is_active()).is_false()


func test_punch_is_not_bent_toward_an_enemy_outside_the_cone() -> void:
	var p: Player = _rig()
	_walker(_at(40, 45))
	var got: Array = _count(_kit(p).punched)
	await _drive(p, 1, true)
	assert_vector(got[0] as Vector2).is_equal(Vector2.RIGHT)


func test_punch_assist_ignores_dead_enemies() -> void:
	var p: Player = _rig()
	var dead: Walker = _walker(_at(20, 40))
	dead.health.damage(1000.0)
	dead.alive = false
	var got: Array = _count(_kit(p).punched)
	await _drive(p, 1, true)
	assert_vector(got[0] as Vector2).is_equal(Vector2.RIGHT)


func test_dash_is_not_slowed_by_charging() -> void:
	var p: Player = _rig()
	await _drive(p, 1, false, true)
	var start: Vector2 = p.global_position
	p.step(DT, Vector2.RIGHT, Vector2.ZERO, true, false, false, true)
	await _drive(p, 9, false, true)
	assert_float(p.global_position.x - start.x).is_equal_approx(90.0, 2.0)
