extends GdUnitTestSuite
## Chunk 5: the Brute kit. Punch arc and timing, Shockwave tap/hold, shield
## break on a stub target, charge slow, cooldowns, swap, and input.
##
## The player and the Walkers have their own physics processing switched off,
## so only the ticks the test drives happen. Hitboxes still poll in their own
## physics step, so every driven tick also waits one physics frame.
##
## Slow half: tests here take 1 s or more each. The rest of this suite is
## in test/scene/brute_kit_test.gd; tools/test.sh dev leaves this folder out.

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


func test_three_punches_kill_a_walker() -> void:
	var p: Player = _rig()
	var w: Walker = _walker(_at(0, 30))
	var died: Array = _count(w.died)
	for i: int in 3:  # press at 0, 0.45 and 0.9 s, releasing in between
		await _drive(p, 1, true)
		await _drive(p, 26)
	await _settle(p, 20)
	assert_bool(w.alive).is_false()
	assert_int(died.size()).is_equal(1)


func test_attack_interval_follows_tuning() -> void:
	var p: Player = _rig()
	Tuning.hero(&"brute").attack_interval = 0.25
	Tuning.globals.attack_buffer = 0.0
	var punches: Array = _count(_kit(p).punched)
	for i: int in 5:  # a fresh press every 15 ticks (0.25 s)
		await _drive(p, 1, true)
		await _drive(p, 14)
	assert_int(punches.size()).is_equal(5)
	Tuning.hero(&"brute").attack_interval = 0.45
	for i: int in 5:  # the same presses at the slower default: every other one lands
		await _drive(p, 1, true)
		await _drive(p, 14)
	assert_int(punches.size()).is_equal(8)


func test_nothing_fires_while_still_holding() -> void:
	var p: Player = _rig()
	var waves: Array = _count(_kit(p).shockwave_released)
	await _drive(p, 120, false, true)
	assert_array(waves).is_empty()
	assert_bool(_kit(p).charge.is_charging()).is_true()


func test_a_wave_hits_each_target_once() -> void:
	var p: Player = _rig()
	var w: Walker = _walker(_at(0, 50))
	await _charged_release(p)
	await _settle(p, 20)
	assert_float(_hp(w)).is_equal(5.0)
	assert_bool(_kit(p).wave_hitbox.is_active()).is_false()


func test_charge_slow_follows_tuning() -> void:
	var p: Player = _rig()
	Tuning.hero(&"brute").charge_move_mult = 0.25
	await _drive(p, 1, false, true)
	var start: Vector2 = p.global_position
	await _drive(p, 60, false, true, Vector2.RIGHT)
	assert_float(p.global_position.x - start.x).is_equal_approx(37.5, 0.5)


func test_skill_cooldown_blocks_a_new_charge_until_ready() -> void:
	var p: Player = _rig()
	var kit: BruteKit = _kit(p)
	var waves: Array = _count(kit.shockwave_released)
	await _drive(p, 3, false, true)
	await _drive(p, 1)
	await _drive(p, 3, false, true)  # pressed again during the cooldown
	await _drive(p, 1)
	assert_array(waves).has_size(1)
	await _drive(p, 360)  # 6 s
	await _drive(p, 3, false, true)
	await _drive(p, 1)
	assert_array(waves).has_size(2)


func test_skill_cooldown_ticks_in_the_background_after_a_swap() -> void:
	var p: Player = _rig()
	var brute: HeroSlot = p.party.slots[0]
	await _charged_release(p)
	assert_bool(brute.skill_cd.is_ready()).is_false()
	p.step(DT, Vector2.ZERO, Vector2.ZERO, false, true)  # swap to the Gunslinger
	assert_int(p.party.active).is_equal(1)
	await _drive(p, 358)  # release tick + swap tick + 358 = 360 ticks = 6 s
	assert_bool(brute.skill_cd.is_ready()).is_true()
	await _drive(p, 120)  # the swap cooldown is long over
	p.step(DT, Vector2.ZERO, Vector2.ZERO, false, true)  # back to the Brute
	var waves: Array = _count(_kit(p).shockwave_released)
	await _drive(p, 2, false, true)
	await _drive(p, 1)
	assert_array(waves).is_equal([false])
