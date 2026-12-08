extends GdUnitTestSuite
## Slice 2 chunk 0b: one press = one attack for both heroes (with the 0.10 s
## buffer, cleared by swap, auto-tag, rest and wipe), and the Brute's punch
## hits one enemy. Ticks are 1/60 s; the kit steps before the party ticks its
## cooldowns, so a 0.45 s gap ends on tick 27 and a 0.30 s gap on tick 18.
##
## Slow half: tests here take 1 s or more each. The rest of this suite is
## in test/scene/attack_rework_test.gd; tools/test.sh dev leaves this folder out.

const DT: float = 1.0 / 60.0
const RIG: String = "res://scenes/player_rig.tscn"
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
