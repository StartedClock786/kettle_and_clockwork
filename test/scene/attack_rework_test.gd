extends GdUnitTestSuite
## Slice 2 chunk 0b: one press = one attack for both heroes (with the 0.10 s
## buffer, cleared by swap, auto-tag, rest and wipe), and the Brute's punch
## hits one enemy. Ticks are 1/60 s; the kit steps before the party ticks its
## cooldowns, so a 0.45 s gap ends on tick 27 and a 0.30 s gap on tick 18.
##
## Tests of 0.2 s or more (16 Dec 2026 timing) are in test/slow/attack_rework_slow_test.gd;
## tools/test.sh dev leaves that folder out.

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
