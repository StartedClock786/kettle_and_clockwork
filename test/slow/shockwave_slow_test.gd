extends GdUnitTestSuite
## Chunk 9b: the Brute's shockwaves are aim-assisted cones, the charged wave
## that shatters a shield on its front arc deals 0 ("BREAK"), and an intact
## shield facing the Brute shelters the enemies behind it from both waves.
##
## The player and the enemies have their own physics processing switched off,
## so only the ticks the test drives happen. Hitboxes still poll in their own
## physics step, so every driven tick also waits one physics frame.
##
## Slow half: tests here take 1 s or more each. The rest of this suite is
## in test/scene/shockwave_test.gd; tools/test.sh dev leaves this folder out.

const DT: float = 1.0 / 60.0
const RIG: String = "res://scenes/player_rig.tscn"
const WALKER: String = "res://scenes/walker.tscn"
const SHIELDED: String = "res://scenes/shielded.tscn"
const ORIGIN: Vector2 = Vector2(400, 400)
const WALKER_HP: float = 40.0
const SHIELDED_HP: float = 60.0
const CHARGED: float = 35.0
func after_test() -> void:
	Tuning.load_all()


func _rig() -> Player:
	var p: Player = scene_runner(RIG).scene() as Player
	p.set_physics_process(false)
	p.global_position = ORIGIN
	return p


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


func _drive(p: Player, ticks: int, skill: bool = false, aim: Vector2 = Vector2.ZERO,
		attack: bool = false) -> void:
	for i: int in ticks:
		p.step(DT, Vector2.ZERO, aim, false, false, attack, skill)
		await get_tree().physics_frame


func _charged(p: Player, aim: Vector2 = Vector2.ZERO) -> void:
	await _drive(p, 48, true, aim)
	await _drive(p, 1, false, aim)
	await _drive(p, 10)


func _hp(e: Enemy) -> float:
	return e.health.current


func test_charged_wave_from_the_back_deals_full_damage_and_breaks() -> void:
	var p: Player = _rig()
	var s: Shielded = _shielded(Vector2(60, 0), Vector2.RIGHT)
	await _charged(p)
	assert_float(_hp(s)).is_equal(SHIELDED_HP - CHARGED)
	assert_bool(s.shield.is_broken()).is_true()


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
