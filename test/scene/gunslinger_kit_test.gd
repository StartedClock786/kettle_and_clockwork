extends GdUnitTestSuite
## Chunk 6: the Gunslinger kit. Shots, range, aim-assist, ricochet chains,
## Fan Volley, fire interval, swap, and input.
##
## The player and the Walkers have their own physics processing switched off,
## so only the ticks the test drives happen. Bullets fly in their own physics
## step (fixed 1/60 s), so every driven tick also waits one physics frame.

const DT: float = 1.0 / 60.0
const RIG: String = "res://scenes/player_rig.tscn"
const WALKER: String = "res://scenes/walker.tscn"
const ORIGIN: Vector2 = Vector2(400, 400)
const WALKER_HP: float = 40.0


func after_test() -> void:
	Tuning.load_all()


## A rig with the Gunslinger active (one swap), frozen at ORIGIN.
func _rig() -> Player:
	var p: Player = scene_runner(RIG).scene() as Player
	p.set_physics_process(false)
	p.global_position = ORIGIN
	p.step(DT, Vector2.ZERO, Vector2.ZERO, false, true)  # Quick-Swap
	assert_str(String(p.active_hero_id())).is_equal("gunslinger")
	return p


func _kit(p: Player) -> GunslingerKit:
	return p.kits[1] as GunslingerKit


## A frozen Walker at [param offset] from the player's start.
func _walker(offset: Vector2) -> Walker:
	var w: Walker = auto_free(load(WALKER).instantiate()) as Walker
	add_child(w)
	w.set_physics_process(false)
	w.global_position = ORIGIN + offset
	return w


func _at(deg: float, dist: float) -> Vector2:
	return Vector2.from_angle(deg_to_rad(deg)) * dist


func _drive(p: Player, ticks: int, attack: bool = false, skill: bool = false,
		aim: Vector2 = Vector2.ZERO) -> void:
	for i: int in ticks:
		p.step(DT, Vector2.ZERO, aim, false, false, attack, skill)
		await get_tree().physics_frame


func _hp(w: Enemy) -> float:
	return w.health.current


func _count(sig: Signal) -> Array:
	var got: Array = []
	sig.connect(func(arg: Variant) -> void: got.append(arg))
	return got


# --- setup ---

func test_gunslinger_has_a_gunslinger_kit() -> void:
	var p: Player = _rig()
	assert_object(p.kits[1]).is_instanceof(GunslingerKit)
	assert_bool(p.active_kit() == p.kits[1]).is_true()
	assert_bool(p.kits[1].get_parent() == p).is_true()


func test_bounce_lands_after_the_hop_not_at_once() -> void:
	var p: Player = _rig()
	var first: Walker = _walker(_at(0, 30))
	var second: Walker = _walker(Vector2(30, 100))
	var shots: Array = _count(_kit(p).shot_fired)
	await _drive(p, 1, true)
	var bullet: Projectile = shots[0] as Projectile
	var hits: Array = _count(bullet.hit)
	for i: int in 20:
		if not hits.is_empty():
			break
		await _drive(p, 1)
	assert_array(hits).has_size(1)
	assert_float(_hp(first)).is_equal(WALKER_HP - 10.0)
	assert_float(_hp(second)).is_equal(WALKER_HP)
	assert_int(bullet.state).is_equal(Projectile.State.BOUNCING)
	await _drive(p, 1)
	assert_float(_hp(second)).is_equal(WALKER_HP)  # still hopping (0.05 s)
	await _drive(p, 3)
	assert_float(_hp(second)).is_equal_approx(WALKER_HP - 8.0, 0.0001)


# --- fire interval ---

func test_tap_fires_one_shot() -> void:
	var p: Player = _rig()
	var shots: Array = _count(_kit(p).shot_fired)
	await _drive(p, 1, true)
	await _drive(p, 30)
	assert_int(shots.size()).is_equal(1)
