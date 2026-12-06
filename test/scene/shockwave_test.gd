extends GdUnitTestSuite
## Chunk 9b: the Brute's shockwaves are aim-assisted cones, the charged wave
## that shatters a shield on its front arc deals 0 ("BREAK"), and an intact
## shield facing the Brute shelters the enemies behind it from both waves.
##
## The player and the enemies have their own physics processing switched off,
## so only the ticks the test drives happen. Hitboxes still poll in their own
## physics step, so every driven tick also waits one physics frame.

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


# --- cone shape ---

func test_charged_wave_hits_at_0_and_60_degrees_within_130_px() -> void:
	var p: Player = _rig()
	var mid: Walker = _walker(_at(0, 130))
	var up: Walker = _walker(_at(-60, 100))
	var down: Walker = _walker(_at(60, 100))
	await _charged(p)
	assert_float(_hp(mid)).is_equal(WALKER_HP - CHARGED)
	assert_float(_hp(up)).is_equal(WALKER_HP - CHARGED)
	assert_float(_hp(down)).is_equal(WALKER_HP - CHARGED)


func test_charged_wave_misses_at_61_degrees_behind_and_at_131_px() -> void:
	var p: Player = _rig()
	var up: Walker = _walker(_at(-61, 100))
	var down: Walker = _walker(_at(61, 100))
	var behind: Walker = _walker(_at(180, 60))
	var far: Walker = _walker(_at(0, 131))
	await _charged(p)
	for w: Walker in [up, down, behind, far]:
		assert_float(_hp(w)).is_equal(WALKER_HP)


func test_charged_wave_follows_aim_assist() -> void:
	var p: Player = _rig()
	var assisted: Walker = _walker(_at(28, 110))
	var outside: Walker = _walker(_at(-45, 100))  # inside an unbent cone only
	await _charged(p, Vector2.RIGHT)
	assert_float(rad_to_deg(_kit(p).wave_hitbox.arc_dir.angle())).is_equal_approx(28.0, 0.5)
	assert_float(_hp(assisted)).is_equal(WALKER_HP - CHARGED)
	assert_float(_hp(outside)).is_equal(WALKER_HP)


func test_tap_wave_follows_aim_assist_too() -> void:
	var p: Player = _rig()
	_walker(_at(-25, 70))
	await _tap(p, Vector2.RIGHT)
	assert_float(rad_to_deg(_kit(p).wave_hitbox.arc_dir.angle())).is_equal_approx(-25.0, 0.5)


func test_wave_direction_is_locked_on_release() -> void:
	var p: Player = _rig()
	var w: Walker = _walker(_at(0, 100))
	await _drive(p, 48, true, Vector2.RIGHT)
	await _drive(p, 1, false, Vector2.RIGHT)
	await _drive(p, 10, false, Vector2.LEFT)  # turning after release changes nothing
	assert_float(_kit(p).wave_hitbox.arc_dir.x).is_greater(0.99)
	assert_float(_hp(w)).is_equal(WALKER_HP - CHARGED)


func test_cone_outline_follows_the_assisted_aim_while_charging() -> void:
	var p: Player = _rig()
	_walker(_at(20, 120))
	await _drive(p, 10, true, Vector2.RIGHT)
	assert_bool(_kit(p).charge.is_charging()).is_true()
	assert_float(rad_to_deg(_kit(p).charge_aim.angle())).is_equal_approx(20.0, 0.5)
	await _drive(p, 10, true, Vector2.DOWN)
	assert_float(rad_to_deg(_kit(p).charge_aim.angle())).is_equal_approx(90.0, 0.5)


func test_charged_cone_width_follows_tuning() -> void:
	Tuning.hero(&"brute").charge_cone_deg = 360.0
	var p: Player = _rig()
	var behind: Walker = _walker(_at(180, 60))
	await _charged(p)
	assert_float(_hp(behind)).is_equal(WALKER_HP - CHARGED)


# --- breaking hit ---

func test_breaking_wave_on_the_front_arc_deals_0_and_shows_break() -> void:
	var p: Player = _rig()
	var s: Shielded = _shielded(Vector2(60, 0), Vector2.LEFT)
	var hits: Array = []
	s.damaged.connect(func(r: DamageResult) -> void: hits.append(r))
	await _charged(p)
	assert_float(_hp(s)).is_equal(SHIELDED_HP)
	assert_bool(s.shield.is_broken()).is_true()
	assert_float(s.shield.broken_remaining).is_equal_approx(6.0, 0.0001)
	assert_int(hits.size()).is_equal(1)
	assert_float((hits[0] as DamageResult).final_damage).is_equal(0.0)
	assert_float((hits[0] as DamageResult).absorbed).is_equal(CHARGED)
	assert_array(_labels_near(s)).contains_exactly(["BREAK"])


func test_breaking_wave_still_knocks_the_shielded_enemy_back() -> void:
	var p: Player = _rig()
	var s: Shielded = _shielded(Vector2(60, 0), Vector2.LEFT)
	await _charged(p)
	var before: Vector2 = s.global_position
	s.dormant = true  # stand still unless pushed
	for i: int in 6:
		s.step(DT)
	assert_float(s.global_position.x - before.x).is_greater(5.0)


func test_charged_wave_from_the_side_deals_full_damage_and_breaks() -> void:
	var p: Player = _rig()
	var s: Shielded = _shielded(Vector2(60, 0), Vector2.UP)  # Brute is 90 degrees off
	await _charged(p)
	assert_float(_hp(s)).is_equal(SHIELDED_HP - CHARGED)
	assert_bool(s.shield.is_broken()).is_true()
	assert_array(_labels_near(s)).contains_exactly(["35"])


func test_charged_wave_from_the_back_deals_full_damage_and_breaks() -> void:
	var p: Player = _rig()
	var s: Shielded = _shielded(Vector2(60, 0), Vector2.RIGHT)
	await _charged(p)
	assert_float(_hp(s)).is_equal(SHIELDED_HP - CHARGED)
	assert_bool(s.shield.is_broken()).is_true()


func test_tap_wave_on_the_front_arc_keeps_the_60_percent_absorb() -> void:
	var p: Player = _rig()
	var s: Shielded = _shielded(Vector2(60, 0), Vector2.LEFT)
	await _tap(p)
	assert_float(_hp(s)).is_equal_approx(SHIELDED_HP - TAP * 0.4, 0.0001)
	assert_bool(s.shield.is_broken()).is_false()


# --- shield cover ---

func test_breaking_wave_does_not_reach_a_walker_straight_behind_the_shield() -> void:
	var p: Player = _rig()
	var s: Shielded = _shielded(Vector2(60, 0), Vector2.LEFT)
	var hidden: Walker = _walker(Vector2(110, 0))
	await _charged(p)
	assert_bool(s.shield.is_broken()).is_true()
	assert_float(_hp(hidden)).is_equal(WALKER_HP)
	assert_array(_labels_near(hidden).filter(func(t: String) -> bool: return t != "BREAK")).is_empty()


func test_covered_walker_gets_no_knockback() -> void:
	var p: Player = _rig()
	_shielded(Vector2(60, 0), Vector2.LEFT)
	var hidden: Walker = _walker(Vector2(110, 0))
	await _charged(p)
	var before: Vector2 = hidden.global_position
	p.global_position = ORIGIN + Vector2(-5000, 0)
	hidden.dormant = true  # stand still unless pushed
	for i: int in 6:
		hidden.step(DT)
	assert_vector(hidden.global_position).is_equal_approx(before, Vector2(0.01, 0.01))


func test_walkers_beside_the_shield_are_hit() -> void:
	var p: Player = _rig()
	_shielded(Vector2(60, 0), Vector2.LEFT)
	var beside: Walker = _walker(Vector2(90, 60))   # 33 deg, line passes 30+ px from the shield
	var other: Walker = _walker(Vector2(80, -70))
	await _charged(p)
	assert_float(_hp(beside)).is_equal(WALKER_HP - CHARGED)
	assert_float(_hp(other)).is_equal(WALKER_HP - CHARGED)


func test_tap_wave_respects_cover() -> void:
	var p: Player = _rig()
	_shielded(Vector2(40, 0), Vector2.LEFT)
	var hidden: Walker = _walker(Vector2(75, 0))
	await _tap(p)
	assert_float(_hp(hidden)).is_equal(WALKER_HP)


func test_after_the_shield_breaks_the_next_wave_reaches_the_walker_behind() -> void:
	var p: Player = _rig()
	var s: Shielded = _shielded(Vector2(60, 0), Vector2.LEFT)
	var hidden: Walker = _walker(Vector2(110, 0))
	await _charged(p)
	assert_float(_hp(hidden)).is_equal(WALKER_HP)
	await _drive(p, 360)  # skill cooldown; the frozen shield stays broken
	assert_bool(s.shield.is_broken()).is_true()
	await _charged(p)
	assert_float(_hp(hidden)).is_equal(WALKER_HP - CHARGED)
	assert_float(_hp(s)).is_equal(SHIELDED_HP - CHARGED)


func test_a_shield_facing_away_gives_no_cover() -> void:
	var p: Player = _rig()
	_shielded(Vector2(60, 0), Vector2.RIGHT)
	var behind: Walker = _walker(Vector2(110, 0))
	await _charged(p)
	assert_float(_hp(behind)).is_equal(WALKER_HP - CHARGED)


func test_any_one_of_several_shields_covering_is_enough() -> void:
	var p: Player = _rig()
	_shielded(Vector2(60, 0), Vector2.RIGHT)        # faces away: no cover
	_shielded(Vector2(50, 80), Vector2.LEFT)        # off the line: no cover
	_shielded(Vector2(80, 10), Vector2.LEFT)        # covers
	var hidden: Walker = _walker(Vector2(120, 0))
	await _charged(p)
	assert_float(_hp(hidden)).is_equal(WALKER_HP)


func test_cover_width_follows_tuning() -> void:
	Tuning.globals.shield_block_half_width = 5.0
	var p: Player = _rig()
	_shielded(Vector2(60, 12), Vector2.LEFT)
	var near_line: Walker = _walker(Vector2(120, 0))  # shield 12 px off the line
	await _charged(p)
	assert_float(_hp(near_line)).is_equal(WALKER_HP - CHARGED)


func test_punches_ignore_cover() -> void:
	var p: Player = _rig()
	# The shield sits 3 px off the line to the Walker (inside the 24 px cover
	# band), so the Walker is the smaller-angle pick for the one-target punch.
	_shielded(Vector2(30, 3), Vector2.LEFT)
	var tucked: Walker = _walker(Vector2(50, 0))
	await _drive(p, 1, false, Vector2.RIGHT, true)
	await _drive(p, 15)
	assert_bool(_kit(p).punch_hitbox.shield_cover).is_false()
	assert_float(_hp(tucked)).is_equal(WALKER_HP - 18.0)


func test_bullets_ignore_cover() -> void:
	var p: Player = _rig()
	p.step(DT, Vector2.ZERO, Vector2.ZERO, false, true)  # swap to the Gunslinger
	var shots: Array = []
	(p.kits[1] as GunslingerKit).shot_fired.connect(func(b: Variant) -> void: shots.append(b))
	await _drive(p, 1, false, Vector2.RIGHT, true)
	assert_bool((shots[0] as Projectile).shield_cover).is_false()
