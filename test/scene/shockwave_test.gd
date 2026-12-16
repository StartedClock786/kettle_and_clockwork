extends GdUnitTestSuite
## Chunk 9b: the Brute's shockwaves are aim-assisted cones, the charged wave
## that shatters a shield on its front arc deals 0 ("BREAK"), and an intact
## shield facing the Brute shelters the enemies behind it from both waves.
##
## The player and the enemies have their own physics processing switched off,
## so only the ticks the test drives happen. Hitboxes still poll in their own
## physics step, so every driven tick also waits one physics frame.
##
## Tests of 0.2 s or more (16 Dec 2026 timing) are in test/slow/shockwave_slow_test.gd;
## tools/test.sh dev leaves that folder out.

const DT: float = 1.0 / 60.0
const RIG: String = "res://scenes/player_rig.tscn"
const WALKER: String = "res://scenes/walker.tscn"
const SHIELDED: String = "res://scenes/shielded.tscn"
const ORIGIN: Vector2 = Vector2(400, 400)
const WALKER_HP: float = 40.0
const SHIELDED_HP: float = 60.0
const CHARGED: float = 35.0
const TAP: float = 20.0


func after_test() -> void:
	Tuning.load_all()


func _rig() -> Player:
	var p: Player = scene_runner(RIG).scene() as Player
	p.set_physics_process(false)
	p.global_position = ORIGIN
	return p


func _kit(p: Player) -> BruteKit:
	return p.kits[0] as BruteKit


func _walker(offset: Vector2) -> Walker:
	var w: Walker = auto_free(load(WALKER).instantiate()) as Walker
	add_child(w)
	w.set_physics_process(false)
	w.global_position = ORIGIN + offset
	return w


func _shielded(offset: Vector2, facing: Vector2 = Vector2.LEFT) -> Shielded:
	var s: Shielded = auto_free(load(SHIELDED).instantiate()) as Shielded
	add_child(s)
	s.set_physics_process(false)
	s.global_position = ORIGIN + offset
	s.shield.facing = facing.normalized()
	return s


func _at(deg: float, dist: float) -> Vector2:
	return Vector2.from_angle(deg_to_rad(deg)) * dist


func _drive(p: Player, ticks: int, skill: bool = false, aim: Vector2 = Vector2.ZERO,
		attack: bool = false) -> void:
	for i: int in ticks:
		p.step(DT, Vector2.ZERO, aim, false, false, attack, skill)
		await get_tree().physics_frame


func _charged(p: Player, aim: Vector2 = Vector2.ZERO) -> void:
	await _drive(p, 48, true, aim)
	await _drive(p, 1, false, aim)
	await _drive(p, 10)


func _tap(p: Player, aim: Vector2 = Vector2.ZERO) -> void:
	await _drive(p, 1, true, aim)
	await _drive(p, 1, false, aim)
	await _drive(p, 10)


func _hp(e: Enemy) -> float:
	return e.health.current


## Floating labels currently above [param e] (damage numbers and "BREAK").
func _labels_near(e: Enemy) -> Array[String]:
	var out: Array[String] = []
	for child: Node in get_children():
		var n: DamageNumber = child as DamageNumber
		if n != null and n.global_position.distance_to(e.global_position) < 60.0:
			out.append(n.text)
	return out


func test_tap_wave_follows_aim_assist_too() -> void:
	var p: Player = _rig()
	_walker(_at(-25, 70))
	await _tap(p, Vector2.RIGHT)
	assert_float(rad_to_deg(_kit(p).wave_hitbox.arc_dir.angle())).is_equal_approx(-25.0, 0.5)


func test_tap_wave_on_the_front_arc_keeps_the_60_percent_absorb() -> void:
	var p: Player = _rig()
	var s: Shielded = _shielded(Vector2(60, 0), Vector2.LEFT)
	await _tap(p)
	assert_float(_hp(s)).is_equal_approx(SHIELDED_HP - TAP * 0.4, 0.0001)
	assert_bool(s.shield.is_broken()).is_false()


func test_tap_wave_respects_cover() -> void:
	var p: Player = _rig()
	_shielded(Vector2(40, 0), Vector2.LEFT)
	var hidden: Walker = _walker(Vector2(75, 0))
	await _tap(p)
	assert_float(_hp(hidden)).is_equal(WALKER_HP)


func test_bullets_ignore_cover() -> void:
	var p: Player = _rig()
	p.step(DT, Vector2.ZERO, Vector2.ZERO, false, true)  # swap to the Gunslinger
	var shots: Array = []
	(p.kits[1] as GunslingerKit).shot_fired.connect(func(b: Variant) -> void: shots.append(b))
	await _drive(p, 1, false, Vector2.RIGHT, true)
	assert_bool((shots[0] as Projectile).shield_cover).is_false()
