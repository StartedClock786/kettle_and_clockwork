extends GdUnitTestSuite
## Slow half of test/scene/vampire_kit_test.gd: tests that took 0.2 s or more each
## in the 16 Dec 2026 timing. tools/test.sh dev leaves this folder out.
##
## Slice 3 chunk 2: the Vampire kit (plan section 4.2). Claw and bleed,
## bite and life-steal, the dash-strike, tap vs hold, the shared signature
## cooldown, matchups on the bleed, shields, and one press = one claw.
##
## The player and the enemies have their own physics processing switched
## off, so only the ticks the test drives happen. Hitboxes still poll in
## their own physics step, so ticks that need a hit to land also wait one
## physics frame; the others ([code]physics = false[/code]) do not, to keep
## the suite fast. Bleed is ticked by hand through [method Enemy.tick_bleed].

const DT: float = 1.0 / 60.0
const RIG: String = "res://scenes/player_rig.tscn"
const WALKER: String = "res://scenes/walker.tscn"
const SHIELDED: String = "res://scenes/shielded.tscn"
const ORIGIN: Vector2 = Vector2(400, 400)
const WALKER_HP: float = 40.0


func after_test() -> void:
	Tuning.load_all()


## A frozen rig at ORIGIN with the Vampire active and the Brute stowed.
func _rig() -> Player:
	var p: Player = scene_runner(RIG).scene() as Player
	p.set_physics_process(false)
	p.global_position = ORIGIN
	var ids: Array[StringName] = [&"vampire", &"brute"]
	p.setup_party(ids)
	return p


func _kit(p: Player) -> VampireKit:
	return p.kits[0] as VampireKit


## A frozen Walker at [param offset] from ORIGIN. [param as_id] swaps its
## stats and matchups for another enemy's (a stand-in for a Flyer or a
## Heavy, whose own scenes come later).
func _walker(offset: Vector2, as_id: StringName = &"walker") -> Walker:
	var w: Walker = auto_free(load(WALKER).instantiate()) as Walker
	w.enemy_id = as_id
	add_child(w)
	w.set_physics_process(false)
	w.global_position = ORIGIN + offset
	return w


func _shielded(offset: Vector2, facing: Vector2) -> Shielded:
	var s: Shielded = auto_free(load(SHIELDED).instantiate()) as Shielded
	add_child(s)
	s.set_physics_process(false)
	s.global_position = ORIGIN + offset
	s.shield.facing = facing.normalized()
	return s


func _at(deg: float, dist: float) -> Vector2:
	return Vector2.from_angle(deg_to_rad(deg)) * dist


## Drives [param p] for [param ticks] ticks. With [param physics] each tick
## also waits one physics frame (so live hitboxes poll).
func _drive(p: Player, ticks: int, attack: bool = false, skill: bool = false,
		physics: bool = true, move: Vector2 = Vector2.ZERO, dash: bool = false) -> void:
	for i: int in ticks:
		p.step(DT, move, Vector2.ZERO, dash and i == 0, false, attack, skill)
		if physics:
			await get_tree().physics_frame


## One claw: press for one tick, then let the claw finish (wind-up 0.06 s,
## active 0.10 s).
func _claw(p: Player) -> void:
	await _drive(p, 1, true)
	await _drive(p, 14)


## Holds the signature for [param hold_ticks] ticks, then lets go.
func _signature(p: Player, hold_ticks: int, physics: bool = false) -> void:
	await _drive(p, hold_ticks, false, true, physics)
	await _drive(p, 1, false, false, physics)


## Records every emission of a one-argument signal.
func _count(sig: Signal) -> Array:
	var got: Array = []
	sig.connect(func(arg: Variant) -> void: got.append(arg))
	return got


## Records every emission of [signal VampireKit.bit].
func _count_bites(kit: VampireKit) -> Array:
	var got: Array = []
	kit.bit.connect(func(target: Enemy, _dealt: float, _healed: float) -> void:
		got.append(target))
	return got


# --- claw ---

func test_claw_hits_one_target_and_adds_a_stack() -> void:
	var p: Player = _rig()
	var ahead: Walker = _walker(_at(0, 30))
	var beside: Walker = _walker(_at(25, 30))
	await _claw(p)
	assert_float(ahead.health.current).is_equal(WALKER_HP - 9.0)
	assert_int(ahead.bleed_stacks()).is_equal(1)
	assert_float(beside.health.current).is_equal(WALKER_HP)
	assert_int(beside.bleed_stacks()).is_equal(0)


func test_claw_misses_beyond_44_px_and_outside_70_degrees() -> void:
	var p: Player = _rig()
	var far: Walker = _walker(_at(0, 50))
	var side: Walker = _walker(_at(40, 30))  # past 35 degrees, past the assist cone
	await _claw(p)
	assert_float(far.health.current).is_equal(WALKER_HP)
	assert_float(side.health.current).is_equal(WALKER_HP)
	assert_int(far.bleed_stacks() + side.bleed_stacks()).is_equal(0)


func test_two_claws_make_two_stacks_and_the_bleed_ticks_3_per_second_each() -> void:
	var p: Player = _rig()
	var w: Walker = _walker(_at(0, 30))
	await _claw(p)
	await _drive(p, 4)  # past the 0.30 s interval
	await _claw(p)
	assert_int(w.bleed_stacks()).is_equal(2)
	var before: float = w.health.current
	w.tick_bleed(w.bleed.time_to_next_tick())
	assert_float(before - w.health.current).is_equal_approx(3.0, 0.0001)


func test_a_bleed_kill_is_credited_to_the_vampire() -> void:
	var p: Player = _rig()
	var w: Walker = _walker(_at(0, 30))
	await _claw(p)
	var other: Node2D = auto_free(Node2D.new()) as Node2D
	w.last_hit_source = other  # someone else hit it since
	w.health.current = 1.0
	var died: Array = _count(w.died)
	w.tick_bleed(0.5)
	assert_int(died.size()).is_equal(1)
	assert_bool(w.alive).is_false()
	assert_bool(w.last_hit_source == p).is_true()
	assert_int(w.bleed_stacks()).is_equal(0)


func test_a_front_shield_absorbs_the_claw_but_not_the_bleed() -> void:
	var p: Player = _rig()
	var s: Shielded = _shielded(_at(0, 30), Vector2.LEFT)
	var start: float = s.health.current
	await _claw(p)
	# 9 x 0.85 (Vampire vs Shielded) x 0.4 (60% absorbed by the front).
	assert_float(start - s.health.current).is_equal_approx(9.0 * 0.85 * 0.4, 0.0001)
	assert_int(s.bleed_stacks()).is_equal(1)
	var before: float = s.health.current
	s.tick_bleed(0.5)
	assert_float(before - s.health.current).is_equal_approx(1.5 * 0.85, 0.0001)


func test_a_killing_claw_leaves_no_bleed() -> void:
	var p: Player = _rig()
	var w: Walker = _walker(_at(0, 30))
	w.health.current = 5.0
	await _claw(p)
	assert_bool(w.alive).is_false()
	assert_int(w.bleed_stacks()).is_equal(0)


func test_dash_strike_hits_every_enemy_along_its_path_with_a_stack_each() -> void:
	var p: Player = _rig()
	var path: Array[Walker] = [_walker(_at(0, 40)), _walker(_at(0, 90)), _walker(_at(0, 140))]
	var off_path: Walker = _walker(Vector2(80, 70))
	var behind: Walker = _walker(_at(180, 60))
	await _signature(p, 24)
	await _drive(p, 16)
	for w: Walker in path:
		assert_float(w.health.current).is_equal(WALKER_HP - 14.0)
		assert_int(w.bleed_stacks()).is_equal(1)
	assert_float(off_path.health.current).is_equal(WALKER_HP)
	assert_float(behind.health.current).is_equal(WALKER_HP)
	assert_bool(_kit(p).strike_hitbox.is_active()).is_false()


func test_live_tuning_changes_the_claw_damage() -> void:
	var p: Player = _rig()
	var w: Walker = _walker(_at(0, 30))
	Tuning.hero(&"vampire").attack_damage = 12.0
	await _claw(p)
	assert_float(w.health.current).is_equal(WALKER_HP - 12.0)
