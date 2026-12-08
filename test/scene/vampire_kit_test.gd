extends GdUnitTestSuite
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


# --- setup ---

func test_the_vampire_gets_a_vampire_kit() -> void:
	assert_object(auto_free(HeroKits.create(&"vampire"))).is_instanceof(VampireKit)
	var p: Player = _rig()
	assert_object(p.active_kit()).is_instanceof(VampireKit)
	assert_object(p.kits[1]).is_instanceof(BruteKit)


func test_vampire_hitboxes_are_player_attacks_against_enemies() -> void:
	var kit: VampireKit = _kit(_rig())
	for hb: Hitbox in [kit.claw_hitbox, kit.strike_hitbox]:
		assert_int(hb.collision_layer).is_equal(CollisionLayers.PLAYER_ATTACKS)
		assert_int(hb.collision_mask).is_equal(CollisionLayers.ENEMIES)
		assert_str(String(hb.source_id)).is_equal("vampire")
		assert_bool(hb.is_active()).is_false()
	assert_str(String(kit.bite_hit.source_id)).is_equal("vampire")


func test_his_dash_is_longer() -> void:
	var p: Player = _rig()
	await _drive(p, 12, false, false, false, Vector2.RIGHT, true)
	# 130 px of dash, then one tick of walking at 175 px/s.
	assert_float(p.global_position.x - ORIGIN.x).is_equal_approx(130.0 + 175.0 * DT, 0.5)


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


func test_one_press_is_one_claw() -> void:
	var p: Player = _rig()
	var claws: Array = _count(_kit(p).clawed)
	await _drive(p, 120, true, false, false)
	assert_int(claws.size()).is_equal(1)
	await _drive(p, 1, false, false, false)
	await _drive(p, 1, true, false, false)
	assert_int(claws.size()).is_equal(2)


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


func test_bleed_caps_at_3_stacks_on_an_enemy() -> void:
	var p: Player = _rig()
	var w: Walker = _walker(_at(0, 30))
	for i: int in 5:
		w.add_bleed(1, p.active_stats(), p, &"vampire")
	assert_int(w.bleed_stacks()).is_equal(3)


func test_bleed_runs_out_after_4_seconds() -> void:
	var p: Player = _rig()
	var w: Walker = _walker(_at(0, 30))
	w.add_bleed(1, p.active_stats(), p, &"vampire")
	for i: int in 240:
		w.tick_bleed(DT)
	assert_float(w.health.current).is_equal_approx(WALKER_HP - 12.0, 0.0001)
	assert_int(w.bleed_stacks()).is_equal(0)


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


func test_the_heavy_takes_bleed_times_1_5() -> void:
	var p: Player = _rig()
	var heavy: Walker = _walker(_at(0, 30), &"heavy")
	var start: float = heavy.health.current
	heavy.add_bleed(1, p.active_stats(), p, &"vampire")
	heavy.tick_bleed(0.5)
	assert_float(start - heavy.health.current).is_equal_approx(1.5 * 1.5, 0.0001)


func test_the_bleed_takes_the_dealt_matchup() -> void:
	var p: Player = _rig()
	var flyer: Walker = _walker(_at(0, 30), &"flyer")
	var start: float = flyer.health.current
	flyer.add_bleed(1, p.active_stats(), p, &"vampire")
	flyer.tick_bleed(0.5)
	assert_float(start - flyer.health.current).is_equal_approx(1.5 * 1.15, 0.0001)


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


# --- bite ---

func test_bite_heals_half_the_damage_dealt() -> void:
	var p: Player = _rig()
	var w: Walker = _walker(_at(90, 30))
	p.party.active_slot().health.current = 50.0
	await _signature(p, 1)
	assert_float(w.health.current).is_equal(WALKER_HP - 16.0)
	assert_float(p.party.active_slot().health.current).is_equal(58.0)


func test_bite_heals_after_matchups() -> void:
	var p: Player = _rig()
	var flyer: Walker = _walker(_at(0, 30), &"flyer")
	var start: float = flyer.health.current
	p.party.active_slot().health.current = 50.0
	await _signature(p, 1)
	assert_float(start - flyer.health.current).is_equal_approx(16.0 * 1.15, 0.0001)
	assert_float(p.party.active_slot().health.current).is_equal_approx(50.0 + 9.2, 0.0001)


func test_bite_never_heals_above_max() -> void:
	var p: Player = _rig()
	_walker(_at(0, 30))
	p.party.active_slot().health.current = 97.0
	await _signature(p, 1)
	assert_float(p.party.active_slot().health.current).is_equal(100.0)


func test_bite_picks_the_nearest_in_56_px() -> void:
	var p: Player = _rig()
	var near: Walker = _walker(_at(180, 25))
	var aimed: Walker = _walker(_at(0, 50))
	await _signature(p, 1)
	assert_float(near.health.current).is_equal(WALKER_HP - 16.0)
	assert_float(aimed.health.current).is_equal(WALKER_HP)


func test_no_target_in_56_px_no_bite_and_no_cooldown() -> void:
	var p: Player = _rig()
	var far: Walker = _walker(_at(0, 60))
	var bites: Array = _count_bites(_kit(p))
	p.party.active_slot().health.current = 50.0
	await _signature(p, 1)
	assert_int(bites.size()).is_equal(0)
	assert_float(far.health.current).is_equal(WALKER_HP)
	assert_bool(p.party.active_slot().skill_cd.is_ready()).is_true()
	assert_float(p.party.active_slot().health.current).is_equal(50.0)


func test_the_bite_adds_no_bleed() -> void:
	var p: Player = _rig()
	var w: Walker = _walker(_at(0, 30))
	await _signature(p, 1)
	assert_int(w.bleed_stacks()).is_equal(0)


# --- tap vs hold, dash-strike ---

func test_letting_go_just_before_0_4_s_bites() -> void:
	var p: Player = _rig()
	var w: Walker = _walker(_at(0, 30))
	await _signature(p, 23)
	assert_float(w.health.current).is_equal(WALKER_HP - 16.0)
	assert_bool(_kit(p).is_lunging()).is_false()
	assert_float(p.global_position.x).is_equal(ORIGIN.x)


func test_holding_0_4_s_dash_strikes_160_px_instead() -> void:
	var p: Player = _rig()
	var bites: Array = _count_bites(_kit(p))
	var strikes: Array = _count(_kit(p).strike_started)
	_walker(_at(90, 30))
	await _signature(p, 24)
	assert_int(strikes.size()).is_equal(1)
	assert_int(bites.size()).is_equal(0)
	await _drive(p, 14, false, false, false)
	assert_float(p.global_position.x - ORIGIN.x).is_equal_approx(160.0, 0.01)
	assert_float(p.global_position.y).is_equal_approx(ORIGIN.y, 0.01)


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


func test_dash_strike_is_invulnerable_and_ignores_move_input() -> void:
	var p: Player = _rig()
	await _signature(p, 24)
	assert_bool(p.is_invulnerable()).is_true()
	var hp: float = p.party.active_slot().health.current
	var walker: Walker = _walker(_at(0, 200))
	walker._hitbox.damage = 10.0
	p.receive_hit(walker._hitbox)
	assert_float(p.party.active_slot().health.current).is_equal(hp)
	await _drive(p, 14, false, false, false, Vector2.UP)
	assert_bool(p.is_invulnerable()).is_false()
	# The 160 px lunge went right (12 ticks, one of them the release); walking
	# up started only for the last 3 ticks.
	assert_float(p.global_position.x - ORIGIN.x).is_equal_approx(160.0, 0.01)
	assert_float(ORIGIN.y - p.global_position.y).is_equal_approx(175.0 * 3.0 * DT, 0.01)


func test_the_lunge_follows_the_aim() -> void:
	var p: Player = _rig()
	p.aim_state.update(Vector2.ZERO, Vector2.DOWN)
	for i: int in 24:
		p.step(DT, Vector2.ZERO, Vector2.DOWN, false, false, false, true)
	p.step(DT, Vector2.ZERO, Vector2.DOWN, false, false, false, false)
	for i: int in 14:
		p.step(DT, Vector2.ZERO, Vector2.DOWN, false, false, false, false)
	assert_float(p.global_position.y - ORIGIN.y).is_equal_approx(160.0, 0.01)


func test_no_claw_while_holding_the_signature() -> void:
	var p: Player = _rig()
	var claws: Array = _count(_kit(p).clawed)
	await _drive(p, 5, false, true, false)
	p.step(DT, Vector2.ZERO, Vector2.ZERO, false, false, true, true)
	assert_int(claws.size()).is_equal(0)
	assert_bool(_kit(p).is_holding()).is_true()


# --- shared cooldown ---

func test_bite_starts_the_5_s_cooldown_on_release() -> void:
	var p: Player = _rig()
	_walker(_at(0, 30))
	var cd: Cooldown = p.party.active_slot().skill_cd
	await _drive(p, 10, false, true, false)
	assert_bool(cd.is_ready()).is_true()
	await _drive(p, 1, false, false, false)
	# The release tick also ticked the cooldown once.
	assert_float(cd.remaining).is_equal_approx(5.0 - DT, 0.0001)


func test_dash_strike_starts_the_same_cooldown_and_blocks_a_bite() -> void:
	var p: Player = _rig()
	var w: Walker = _walker(_at(0, 300))
	await _signature(p, 24)
	var cd: Cooldown = p.party.active_slot().skill_cd
	assert_float(cd.remaining).is_equal_approx(5.0 - DT, 0.0001)
	await _drive(p, 14, false, false, false)
	# Now next to the Walker: a tap does nothing while the cooldown runs.
	w.global_position = p.global_position + Vector2(20, 0)
	var bites: Array = _count_bites(_kit(p))
	await _signature(p, 1)
	assert_int(bites.size()).is_equal(0)
	assert_float(w.health.current).is_equal(WALKER_HP)


func test_the_cooldown_ticks_in_the_background() -> void:
	var p: Player = _rig()
	_walker(_at(0, 30))
	await _signature(p, 1)
	var vampire: HeroSlot = p.party.active_slot()
	assert_bool(vampire.skill_cd.is_ready()).is_false()
	p.step(DT, Vector2.ZERO, Vector2.ZERO, false, true)
	assert_str(String(p.active_hero_id())).is_equal("brute")
	await _drive(p, 300, false, false, false)
	assert_bool(vampire.skill_cd.is_ready()).is_true()


func test_a_swap_mid_lunge_stops_it() -> void:
	var p: Player = _rig()
	await _signature(p, 24)
	var kit: VampireKit = _kit(p)
	assert_bool(kit.is_lunging()).is_true()
	p.step(DT, Vector2.ZERO, Vector2.ZERO, false, true)
	assert_bool(kit.is_lunging()).is_false()
	assert_bool(kit.strike_hitbox.is_active()).is_false()


func test_live_tuning_changes_the_claw_damage() -> void:
	var p: Player = _rig()
	var w: Walker = _walker(_at(0, 30))
	Tuning.hero(&"vampire").attack_damage = 12.0
	await _claw(p)
	assert_float(w.health.current).is_equal(WALKER_HP - 12.0)
