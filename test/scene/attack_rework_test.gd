extends GdUnitTestSuite
## Slice 2 chunk 0b: one press = one attack for both heroes (with the 0.10 s
## buffer, cleared by swap, auto-tag, rest and wipe), and the Brute's punch
## hits one enemy. Ticks are 1/60 s; the kit steps before the party ticks its
## cooldowns, so a 0.45 s gap ends on tick 27 and a 0.30 s gap on tick 18.

const DT: float = 1.0 / 60.0
const RIG: String = "res://scenes/player_rig.tscn"
const WALKER: String = "res://scenes/walker.tscn"
const DIGGER: String = "res://scenes/digger.tscn"
const DUMMY: String = "res://scenes/training_dummy.tscn"
const ORIGIN: Vector2 = Vector2(400, 400)


func after_test() -> void:
	Tuning.load_all()


func _rig(gunslinger: bool = false) -> Player:
	var p: Player = scene_runner(RIG).scene() as Player
	p.set_physics_process(false)
	p.global_position = ORIGIN
	if gunslinger:
		p.step(DT, Vector2.ZERO, Vector2.ZERO, false, true)
		p.party.swap_cd.reset()
	return p


func _enemy(scene: String, offset: Vector2) -> Enemy:
	var e: Enemy = auto_free(load(scene).instantiate()) as Enemy
	add_child(e)
	e.set_physics_process(false)
	e.global_position = ORIGIN + offset
	return e


func _at(deg: float, dist: float) -> Vector2:
	return Vector2.from_angle(deg_to_rad(deg)) * dist


## Steps [param p] once per entry of [param levels] (attack button level),
## one physics frame each. Returns the tick indices at which [param sig] fired.
func _run(p: Player, levels: Array[bool], sig: Signal, aim: Vector2 = Vector2.ZERO) -> Array[int]:
	var at: Array[int] = []
	var tick: Array[int] = [0]
	var on_fire: Callable = func(_arg: Variant) -> void: at.append(tick[0])
	sig.connect(on_fire)
	for i: int in levels.size():
		tick[0] = i
		p.step(DT, Vector2.ZERO, aim, false, false, levels[i], false)
		await get_tree().physics_frame
	sig.disconnect(on_fire)
	return at


## [param count] ticks, the button held exactly on the ticks in [param down].
func _levels(count: int, down: Array) -> Array[bool]:
	var out: Array[bool] = []
	for i: int in count:
		out.append(down.has(i))
	return out


## [param count] ticks, held from [param from] (inclusive) to [param to] (exclusive).
func _hold(count: int, from: int, to: int) -> Array[bool]:
	var out: Array[bool] = []
	for i: int in count:
		out.append(i >= from and i < to)
	return out


func _brute(p: Player) -> BruteKit:
	return p.kits[0] as BruteKit


func _gun(p: Player) -> GunslingerKit:
	return p.kits[1] as GunslingerKit


func _settle(p: Player, ticks: int = 20) -> void:
	for i: int in ticks:
		p.step(DT, Vector2.ZERO, Vector2.ZERO, false)
		await get_tree().physics_frame


func _damage_log(e: Enemy) -> Array:
	var got: Array = []
	e.damaged.connect(func(r: DamageResult) -> void: got.append(r))
	return got


# --- defaults ---

func test_new_tuning_defaults() -> void:
	assert_float(Tuning.globals.attack_buffer).is_equal(0.10)
	assert_int(Tuning.hero(&"brute").punch_max_targets).is_equal(1)


# --- one press = one attack ---

func test_holding_space_for_2_s_punches_once() -> void:
	var p: Player = _rig()
	var at: Array[int] = await _run(p, _hold(120, 0, 120), _brute(p).punched)
	assert_array(at).is_equal([0])


func test_holding_space_for_2_s_shoots_once() -> void:
	var p: Player = _rig(true)
	var at: Array[int] = await _run(p, _hold(120, 0, 120), _gun(p).shot_fired)
	assert_array(at).is_equal([0])
	await _settle(p, 30)


func test_release_and_press_after_the_gap_punches_again() -> void:
	var p: Player = _rig()
	var at: Array[int] = await _run(p, _levels(60, [0, 1, 2, 40, 41]), _brute(p).punched)
	assert_array(at).is_equal([0, 40])


func test_release_and_press_after_the_gap_shoots_again() -> void:
	var p: Player = _rig(true)
	var at: Array[int] = await _run(p, _levels(60, [0, 1, 2, 30, 31]), _gun(p).shot_fired)
	assert_array(at).is_equal([0, 30])
	await _settle(p, 30)


# --- the 0.10 s buffer ---

func test_punch_press_inside_the_buffer_starts_at_exactly_0_45_s() -> void:
	var p: Player = _rig()
	# Tick 22 = 0.367 s: 0.083 s of the gap left, inside the buffer.
	var at: Array[int] = await _run(p, _levels(60, [0, 22]), _brute(p).punched)
	assert_array(at).is_equal([0, 27])


func test_punch_press_at_0_30_s_is_ignored() -> void:
	var p: Player = _rig()
	var at: Array[int] = await _run(p, _levels(60, [0, 18]), _brute(p).punched)
	assert_array(at).is_equal([0])


func test_shot_press_inside_the_buffer_fires_at_exactly_0_30_s() -> void:
	var p: Player = _rig(true)
	# Tick 13 = 0.217 s: 0.083 s of the gap left.
	var at: Array[int] = await _run(p, _levels(40, [0, 13]), _gun(p).shot_fired)
	assert_array(at).is_equal([0, 18])
	await _settle(p, 30)


func test_shot_press_at_0_15_s_is_ignored() -> void:
	var p: Player = _rig(true)
	var at: Array[int] = await _run(p, _levels(40, [0, 9]), _gun(p).shot_fired)
	assert_array(at).is_equal([0])
	await _settle(p, 30)


func test_buffer_follows_tuning() -> void:
	Tuning.globals.attack_buffer = 0.2
	var p: Player = _rig()
	var at: Array[int] = await _run(p, _levels(60, [0, 18]), _brute(p).punched)  # 0.15 s left
	assert_array(at).is_equal([0, 27])


# --- buffer cleared by swap, auto-tag, rest, wipe ---

## Punches, then presses inside the buffer; returns the punch count so far.
func _buffer_a_punch(p: Player) -> Array:
	var punches: Array = []
	_brute(p).punched.connect(func(d: Vector2) -> void: punches.append(d))
	for i: int in 23:
		p.step(DT, Vector2.ZERO, Vector2.ZERO, false, false, i == 0 or i == 22, false)
		await get_tree().physics_frame
	assert_bool(_brute(p).trigger.is_buffered()).is_true()
	return punches


func test_swap_clears_a_buffered_punch() -> void:
	var p: Player = _rig()
	var punches: Array = await _buffer_a_punch(p)
	p.step(DT, Vector2.ZERO, Vector2.ZERO, false, true)
	assert_str(String(p.active_hero_id())).is_equal("gunslinger")
	assert_bool(_brute(p).trigger.is_buffered()).is_false()
	p.party.swap_cd.reset()
	p.step(DT, Vector2.ZERO, Vector2.ZERO, false, true)  # straight back to the Brute
	await _settle(p, 20)
	assert_int(punches.size()).is_equal(1)


func test_auto_tag_clears_a_buffered_punch() -> void:
	var p: Player = _rig()
	var punches: Array = await _buffer_a_punch(p)
	p.take_damage(10000.0)
	assert_str(String(p.active_hero_id())).is_equal("gunslinger")
	assert_bool(_brute(p).trigger.is_buffered()).is_false()
	assert_int(punches.size()).is_equal(1)


func test_rest_clears_a_buffered_punch() -> void:
	var p: Player = _rig()
	var punches: Array = await _buffer_a_punch(p)
	p.rest()
	assert_bool(_brute(p).trigger.is_buffered()).is_false()
	await _settle(p, 20)
	assert_int(punches.size()).is_equal(1)


func test_wipe_clears_a_buffered_punch() -> void:
	var p: Player = _rig()
	var punches: Array = await _buffer_a_punch(p)
	var wipes: Array = []
	p.wiped.connect(func() -> void: wipes.append(true))
	p.take_damage(10000.0)  # Brute down, Gunslinger auto-tags in
	for i: int in 15:
		p.step(DT, Vector2.ZERO, Vector2.ZERO, false)
	p.take_damage(10000.0)  # wipe
	assert_int(wipes.size()).is_equal(1)
	assert_str(String(p.active_hero_id())).is_equal("brute")
	assert_bool(_brute(p).trigger.is_buffered()).is_false()
	await _settle(p, 20)
	assert_int(punches.size()).is_equal(1)


func test_swap_clears_a_buffered_shot() -> void:
	var p: Player = _rig(true)
	var shots: Array = []
	_gun(p).shot_fired.connect(func(b: Projectile) -> void: shots.append(b))
	for i: int in 14:
		p.step(DT, Vector2.ZERO, Vector2.ZERO, false, false, i == 0 or i == 13, false)
		await get_tree().physics_frame
	assert_bool(_gun(p).trigger.is_buffered()).is_true()
	p.party.swap_cd.reset()
	p.step(DT, Vector2.ZERO, Vector2.ZERO, false, true)
	assert_bool(_gun(p).trigger.is_buffered()).is_false()
	assert_int(shots.size()).is_equal(1)
	await _settle(p, 30)


func test_no_punch_while_charging_even_with_a_press() -> void:
	var p: Player = _rig()
	var punches: Array = []
	_brute(p).punched.connect(func(d: Vector2) -> void: punches.append(d))
	for i: int in 30:  # hold E; tap Space on tick 5
		p.step(DT, Vector2.ZERO, Vector2.ZERO, false, false, i == 5, true)
		await get_tree().physics_frame
	assert_bool(_brute(p).charge.is_charging()).is_true()
	assert_int(punches.size()).is_equal(0)


# --- a punch hits one enemy ---

func test_punch_into_three_walkers_hits_only_the_one_closest_in_angle() -> void:
	Tuning.globals.aim_cone_half_angle = 0.0  # keep the punch straight right
	var p: Player = _rig()
	var nearest_but_wide: Enemy = _enemy(WALKER, _at(35, 25))
	var straight: Enemy = _enemy(WALKER, _at(5, 50))
	var other: Enemy = _enemy(WALKER, _at(-20, 40))
	var logs: Array = [_damage_log(nearest_but_wide), _damage_log(straight), _damage_log(other)]
	await _run(p, _levels(1, [0]), _brute(p).punched)
	await _settle(p, 20)
	assert_float(straight.health.current).is_equal(40.0 - 18.0)
	assert_int((logs[1] as Array).size()).is_equal(1)
	assert_float(straight.get("_knockback_remaining")).is_greater(0.0)
	for i: int in [0, 2]:
		var e: Enemy = [nearest_but_wide, straight, other][i]
		assert_float(e.health.current).is_equal(40.0)
		assert_int((logs[i] as Array).size()).is_equal(0)  # no hit, so no number
		assert_float(e.get("_knockback_remaining")).is_equal(0.0)


func test_equal_angles_punch_the_nearer() -> void:
	Tuning.globals.aim_cone_half_angle = 0.0
	var p: Player = _rig()
	var far: Enemy = _enemy(WALKER, _at(20, 50))
	var near: Enemy = _enemy(WALKER, _at(-20, 35))
	await _run(p, _levels(1, [0]), _brute(p).punched)
	await _settle(p, 20)
	assert_float(near.health.current).is_equal(22.0)
	assert_float(far.health.current).is_equal(40.0)


func test_an_enemy_outside_the_arc_is_never_punched_even_alone() -> void:
	Tuning.globals.aim_cone_half_angle = 0.0
	var p: Player = _rig()
	var wide: Enemy = _enemy(WALKER, _at(50, 30))
	var far: Enemy = _enemy(WALKER, _at(0, 60))
	await _run(p, _levels(1, [0]), _brute(p).punched)
	await _settle(p, 20)
	assert_float(wide.health.current).is_equal(40.0)
	assert_float(far.health.current).is_equal(40.0)


func test_burrowed_digger_does_not_soak_the_punch() -> void:
	Tuning.globals.aim_cone_half_angle = 0.0
	var p: Player = _rig()
	var digger: Enemy = _enemy(DIGGER, _at(0, 30))  # burrowed: untargetable
	var walker: Enemy = _enemy(WALKER, _at(30, 40))
	assert_bool(digger.is_targetable()).is_false()
	await _run(p, _levels(1, [0]), _brute(p).punched)
	await _settle(p, 20)
	assert_float(walker.health.current).is_equal(22.0)


func test_dead_enemy_does_not_soak_the_punch() -> void:
	Tuning.globals.aim_cone_half_angle = 0.0
	var p: Player = _rig()
	var dead: Enemy = _enemy(WALKER, _at(0, 30))
	dead.alive = false
	var walker: Enemy = _enemy(WALKER, _at(30, 40))
	await _run(p, _levels(1, [0]), _brute(p).punched)
	await _settle(p, 20)
	assert_float(walker.health.current).is_equal(22.0)


func test_punch_max_targets_3_hits_three() -> void:
	Tuning.hero(&"brute").punch_max_targets = 3
	Tuning.globals.aim_cone_half_angle = 0.0
	var p: Player = _rig()
	var a: Enemy = _enemy(WALKER, _at(0, 40))
	var b: Enemy = _enemy(WALKER, _at(20, 40))
	var c: Enemy = _enemy(WALKER, _at(-30, 40))
	var d: Enemy = _enemy(WALKER, _at(40, 40))
	assert_array(_brute(p).punch_targets().map(func(t: TargetInfo) -> int: return t.id)) \
			.is_equal([a.get_instance_id(), b.get_instance_id(), c.get_instance_id()])
	await _run(p, _levels(1, [0]), _brute(p).punched)
	await _settle(p, 20)
	for e: Enemy in [a, b, c]:
		assert_float(e.health.current).is_equal(22.0)
	assert_float(d.health.current).is_equal(40.0)


func test_training_dummy_is_a_punch_target() -> void:
	var p: Player = _rig()
	var dummy: Enemy = _enemy(DUMMY, _at(0, 40))
	var log: Array = _damage_log(dummy)
	await _run(p, _levels(1, [0]), _brute(p).punched)
	await _settle(p, 20)
	assert_int(log.size()).is_equal(1)


func test_punch_target_is_the_one_aim_assist_turned_toward() -> void:
	var p: Player = _rig()
	var assisted: Enemy = _enemy(WALKER, _at(25, 45))   # inside the 30 degree assist cone
	var plain: Enemy = _enemy(WALKER, _at(-35, 30))     # in the arc, nearer, outside the cone
	await _run(p, _levels(1, [0]), _brute(p).punched)
	await _settle(p, 20)
	assert_float(assisted.health.current).is_equal(22.0)
	assert_float(plain.health.current).is_equal(40.0)
