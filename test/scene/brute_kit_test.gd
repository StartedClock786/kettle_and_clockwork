extends GdUnitTestSuite
## Chunk 5: the Brute kit. Punch arc and timing, Shockwave tap/hold, shield
## break on a stub target, charge slow, cooldowns, swap, and input.
##
## The player and the Walkers have their own physics processing switched off,
## so only the ticks the test drives happen. Hitboxes still poll in their own
## physics step, so every driven tick also waits one physics frame.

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


# --- setup ---

func test_brute_has_a_brute_kit_and_the_gunslinger_its_own() -> void:
	var p: Player = _rig()
	assert_int(p.kits.size()).is_equal(2)
	assert_object(p.kits[0]).is_instanceof(BruteKit)
	assert_object(p.kits[1]).is_instanceof(GunslingerKit)
	assert_bool(p.active_kit() == p.kits[0]).is_true()
	assert_bool(p.kits[0].get_parent() == p).is_true()


func test_brute_hitboxes_are_player_attacks_against_enemies() -> void:
	var kit: BruteKit = _kit(_rig())
	for hb: Hitbox in [kit.punch_hitbox, kit.wave_hitbox]:
		assert_int(hb.collision_layer).is_equal(CollisionLayers.PLAYER_ATTACKS)
		assert_int(hb.collision_mask).is_equal(CollisionLayers.ENEMIES)
		assert_str(String(hb.source_id)).is_equal("brute")
		assert_bool(hb.is_active()).is_false()


# --- punch arc ---

## Slice 2 chunk 0b: a punch hits one enemy, so each arc position is
## checked with that enemy alone in front of the Brute.
func test_punch_hits_inside_the_arc() -> void:
	var p: Player = _rig()
	var ahead: Walker = _walker(_at(0, 40))
	await _drive(p, 1, true)
	await _settle(p, 20)
	assert_float(_hp(ahead)).is_equal(40.0 - 18.0)


func test_punch_hits_near_the_arc_edge() -> void:
	var p: Player = _rig()
	var near_edge: Walker = _walker(_at(-42, 50))  # outside the 30 degree assist cone
	await _drive(p, 1, true)
	await _settle(p, 20)
	assert_float(_hp(near_edge)).is_equal(40.0 - 18.0)


func test_punch_misses_outside_the_arc_angle() -> void:
	var p: Player = _rig()
	var side: Walker = _walker(_at(60, 35))  # outside 45 degrees and the 30 degree assist cone
	var behind: Walker = _walker(_at(180, 30))
	await _drive(p, 1, true)
	await _settle(p, 20)
	assert_float(_hp(side)).is_equal(40.0)
	assert_float(_hp(behind)).is_equal(40.0)


func test_punch_misses_beyond_56_px_even_when_the_bodies_overlap() -> void:
	var p: Player = _rig()
	# Center at 62 px: its 12 px hurtbox overlaps the 56 px circle, but the
	# arc check uses the target's center.
	var far: Walker = _walker(_at(0, 62))
	await _drive(p, 1, true)
	await _settle(p, 20)
	assert_float(_hp(far)).is_equal(40.0)


func test_punch_follows_the_aim_keys() -> void:
	var p: Player = _rig()
	var below: Walker = _walker(_at(90, 40))
	await _drive(p, 1, true, false, Vector2.ZERO, Vector2.DOWN)
	await _settle(p, 20)
	assert_float(_hp(below)).is_equal(22.0)


func test_punch_damage_lands_after_the_windup_not_before() -> void:
	var p: Player = _rig()
	var w: Walker = _walker(_at(0, 30))
	await _drive(p, 1, true)
	await _drive(p, 4)  # 5 ticks = 0.083 s, still winding up
	assert_float(_hp(w)).is_equal(40.0)
	assert_bool(_kit(p).punch_hitbox.is_active()).is_false()
	await _settle(p, 12)
	assert_float(_hp(w)).is_equal(22.0)


func test_one_punch_hits_each_target_once() -> void:
	var p: Player = _rig()
	var w: Walker = _walker(_at(0, 30))
	await _drive(p, 1, true)
	await _settle(p, 25)  # the whole active window and then some
	assert_float(_hp(w)).is_equal(22.0)


func test_punch_hitbox_switches_off_after_the_active_window() -> void:
	var p: Player = _rig()
	await _drive(p, 1, true)
	await _settle(p, 6)
	assert_bool(_kit(p).punch_hitbox.is_active()).is_true()
	await _settle(p, 8)
	assert_bool(_kit(p).punch_hitbox.is_active()).is_false()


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


# --- attack interval ---

func test_attack_interval_is_0_45_s_start_to_start() -> void:
	Tuning.globals.attack_buffer = 0.0  # no buffer: a press counts only when ready
	var p: Player = _rig()
	var punches: Array = _count(_kit(p).punched)
	await _drive(p, 1, true)
	await _drive(p, 25)
	await _drive(p, 1, true)   # the 27th tick (0.433 s): too early, ignored
	assert_int(punches.size()).is_equal(1)
	await _drive(p, 1)
	await _drive(p, 1, true)   # the 29th tick: interval elapsed
	assert_int(punches.size()).is_equal(2)


func test_tapping_faster_than_the_interval_does_not_punch_faster() -> void:
	var p: Player = _rig()
	var punches: Array = _count(_kit(p).punched)
	for i: int in 9:  # tap every 3 ticks for 0.45 s
		await _drive(p, 1, true)
		await _drive(p, 2)
	assert_int(punches.size()).is_equal(1)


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


# --- aim-assist ---

func test_punch_bends_toward_an_enemy_inside_the_assist_cone() -> void:
	var p: Player = _rig()
	var w: Walker = _walker(_at(25, 45))
	var got: Array = _count(_kit(p).punched)
	await _drive(p, 1, true)
	var dir: Vector2 = got[0] as Vector2
	assert_float(rad_to_deg(dir.angle())).is_equal_approx(25.0, 0.01)
	await _settle(p, 20)
	assert_float(_hp(w)).is_equal(22.0)


func test_punch_is_not_bent_toward_an_enemy_outside_the_cone() -> void:
	var p: Player = _rig()
	_walker(_at(40, 45))
	var got: Array = _count(_kit(p).punched)
	await _drive(p, 1, true)
	assert_vector(got[0] as Vector2).is_equal(Vector2.RIGHT)


func test_punch_assist_ignores_dead_enemies() -> void:
	var p: Player = _rig()
	var dead: Walker = _walker(_at(20, 40))
	dead.health.damage(1000.0)
	dead.alive = false
	var got: Array = _count(_kit(p).punched)
	await _drive(p, 1, true)
	assert_vector(got[0] as Vector2).is_equal(Vector2.RIGHT)


func test_punch_direction_is_locked_when_the_punch_starts() -> void:
	var p: Player = _rig()
	var w: Walker = _walker(_at(0, 30))
	await _drive(p, 1, true, false, Vector2.ZERO, Vector2.RIGHT)
	# Turn to aim behind during the wind-up: the punch still goes right.
	await _drive(p, 15, false, false, Vector2.ZERO, Vector2.LEFT)
	assert_float(_hp(w)).is_equal(22.0)


# --- knockback ---

func test_punch_knocks_the_target_away() -> void:
	var p: Player = _rig()
	var w: Walker = _walker(_at(0, 30))
	await _drive(p, 1, true)
	await _settle(p, 12)
	assert_float(_hp(w)).is_equal(22.0)
	p.global_position = ORIGIN + Vector2(-2000, 0)  # far away, so the Walker chases left
	var before: float = w.global_position.x
	for i: int in 12:  # 0.2 s: knockback +24 px, chasing -14 px
		w.step(DT)
	assert_float(w.global_position.x - before).is_equal_approx(24.0 - 14.0, 0.5)


# --- shockwave: tap ---

func test_tap_fires_a_small_cone_toward_the_aim() -> void:
	var p: Player = _rig()
	var ahead: Walker = _walker(_at(0, 75))
	var cone_edge: Walker = _walker(_at(58, 70))
	var behind: Walker = _walker(_at(180, 40))
	var too_far: Walker = _walker(_at(0, 100))
	var waves: Array = _count(_kit(p).shockwave_released)
	await _drive(p, 10, false, true)
	await _drive(p, 1)
	assert_array(waves).is_equal([false])
	await _settle(p, 10)
	assert_float(_hp(ahead)).is_equal(20.0)
	assert_float(_hp(cone_edge)).is_equal(20.0)
	assert_float(_hp(behind)).is_equal(40.0)
	assert_float(_hp(too_far)).is_equal(40.0)


func test_tap_does_not_break_a_shield() -> void:
	var p: Player = _rig()
	var stub: Walker = _walker(_at(0, 50))
	stub.shield = ShieldState.new(Vector2.LEFT)
	await _drive(p, 5, false, true)
	await _drive(p, 1)
	await _settle(p, 10)
	# It was hit, on its intact front (since chunk 7 the shield absorbs 60%).
	assert_float(_hp(stub)).is_equal_approx(40.0 - 20.0 * 0.4, 0.0001)
	assert_bool(stub.shield.is_broken()).is_false()


func test_47_ticks_of_hold_is_still_a_tap() -> void:
	var p: Player = _rig()
	var waves: Array = _count(_kit(p).shockwave_released)
	await _drive(p, 47, false, true)
	await _drive(p, 1)
	assert_array(waves).is_equal([false])


# --- shockwave: charged ---

func test_48_ticks_of_hold_fires_the_charged_wave() -> void:
	var p: Player = _rig()
	var waves: Array = _count(_kit(p).shockwave_released)
	await _charged_release(p)
	assert_array(waves).is_equal([true])


func test_nothing_fires_while_still_holding() -> void:
	var p: Player = _rig()
	var waves: Array = _count(_kit(p).shockwave_released)
	await _drive(p, 120, false, true)
	assert_array(waves).is_empty()
	assert_bool(_kit(p).charge.is_charging()).is_true()


func test_charged_wave_is_a_120_degree_cone_of_130_px_for_35() -> void:
	# Chunk 9b: the charged wave is a cone along the aim, not a ring.
	var p: Player = _rig()
	var ahead: Walker = _walker(_at(0, 120))
	var edge: Walker = _walker(_at(60, 100))
	var behind: Walker = _walker(_at(180, 125))
	var above: Walker = _walker(_at(-90, 60))
	var too_far: Walker = _walker(_at(0, 140))
	await _charged_release(p)
	await _settle(p, 10)
	assert_float(_hp(ahead)).is_equal(5.0)
	assert_float(_hp(edge)).is_equal(5.0)
	assert_float(_hp(behind)).is_equal(40.0)
	assert_float(_hp(above)).is_equal(40.0)
	assert_float(_hp(too_far)).is_equal(40.0)


func test_charged_wave_breaks_a_stub_shield_for_6_s() -> void:
	var p: Player = _rig()
	var stub: Walker = _walker(_at(0, 60))
	stub.shield = ShieldState.new(Vector2.LEFT)
	await _charged_release(p)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_bool(stub.shield.is_broken()).is_true()
	var left: float = stub.shield.broken_remaining
	assert_float(left).is_equal_approx(6.0, 0.0001)
	stub.shield.tick(5.9)
	assert_bool(stub.shield.is_broken()).is_true()
	stub.shield.tick(0.1)
	assert_bool(stub.shield.is_broken()).is_false()


func test_shield_break_duration_follows_tuning() -> void:
	var p: Player = _rig()
	Tuning.globals.shield_break_duration = 3.5
	var stub: Walker = _walker(_at(0, 60))
	stub.shield = ShieldState.new(Vector2.LEFT)
	await _charged_release(p)
	await _settle(p, 3)
	assert_float(stub.shield.broken_remaining).is_equal_approx(3.5, 0.0001)


func test_a_broken_shield_restores_as_its_enemy_ticks() -> void:
	var p: Player = _rig()
	var stub: Walker = _walker(_at(0, 60))
	stub.shield = ShieldState.new(Vector2.LEFT)
	await _charged_release(p)
	await _settle(p, 3)
	p.global_position = ORIGIN + Vector2(5000, 5000)
	for i: int in 359:
		stub.step(DT)
	assert_bool(stub.shield.is_broken()).is_true()
	stub.step(DT)
	stub.step(DT)
	assert_bool(stub.shield.is_broken()).is_false()


func test_a_wave_hits_each_target_once() -> void:
	var p: Player = _rig()
	var w: Walker = _walker(_at(0, 50))
	await _charged_release(p)
	await _settle(p, 20)
	assert_float(_hp(w)).is_equal(5.0)
	assert_bool(_kit(p).wave_hitbox.is_active()).is_false()


# --- charge slow ---

func test_charging_halves_move_speed() -> void:
	var p: Player = _rig()
	await _drive(p, 1, false, true)  # start the charge
	var start: Vector2 = p.global_position
	await _drive(p, 30, false, true, Vector2.RIGHT)  # 0.5 s at 75 px/s
	assert_float(p.global_position.x - start.x).is_equal_approx(37.5, 0.5)
	assert_float(_kit(p).move_mult()).is_equal(0.5)


func test_full_speed_again_after_release() -> void:
	var p: Player = _rig()
	await _drive(p, 10, false, true)
	await _drive(p, 1)
	assert_float(_kit(p).move_mult()).is_equal(1.0)
	var start: Vector2 = p.global_position
	await _drive(p, 30, false, false, Vector2.RIGHT)
	assert_float(p.global_position.x - start.x).is_equal_approx(75.0, 0.5)


func test_charge_slow_follows_tuning() -> void:
	var p: Player = _rig()
	Tuning.hero(&"brute").charge_move_mult = 0.25
	await _drive(p, 1, false, true)
	var start: Vector2 = p.global_position
	await _drive(p, 60, false, true, Vector2.RIGHT)
	assert_float(p.global_position.x - start.x).is_equal_approx(37.5, 0.5)


func test_dash_is_not_slowed_by_charging() -> void:
	var p: Player = _rig()
	await _drive(p, 1, false, true)
	var start: Vector2 = p.global_position
	p.step(DT, Vector2.RIGHT, Vector2.ZERO, true, false, false, true)
	await _drive(p, 9, false, true)
	assert_float(p.global_position.x - start.x).is_equal_approx(90.0, 2.0)


func test_cannot_punch_while_charging() -> void:
	var p: Player = _rig()
	var punches: Array = _count(_kit(p).punched)
	await _drive(p, 30, true, true)
	assert_array(punches).is_empty()


# --- skill cooldown ---

func test_skill_cooldown_starts_on_release_not_on_press() -> void:
	var p: Player = _rig()
	var slot: HeroSlot = p.party.slots[0]
	await _drive(p, 40, false, true)
	assert_bool(slot.skill_cd.is_ready()).is_true()
	await _drive(p, 1)
	assert_float(slot.skill_cd.remaining).is_equal_approx(6.0 - DT, 0.0001)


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


func test_stowed_brute_kit_is_not_driven_while_the_gunslinger_is_active() -> void:
	var p: Player = _rig()
	p.step(DT, Vector2.ZERO, Vector2.ZERO, false, true)  # to the Gunslinger
	var punches: Array = _count(_kit(p).punched)
	await _drive(p, 30, true, false)
	assert_array(punches).is_empty()
	assert_object(p.active_kit()).is_instanceof(GunslingerKit)


# --- swap and rest cancel ---

func test_swapping_mid_charge_drops_the_charge_without_a_cooldown() -> void:
	var p: Player = _rig()
	var kit: BruteKit = _kit(p)
	var waves: Array = _count(kit.shockwave_released)
	await _drive(p, 30, false, true)
	p.step(DT, Vector2.ZERO, Vector2.ZERO, false, true, false, true)  # swap while holding
	assert_bool(kit.charge.is_charging()).is_false()
	await _drive(p, 5)
	assert_array(waves).is_empty()
	assert_bool(p.party.slots[0].skill_cd.is_ready()).is_true()


func test_swapping_mid_punch_switches_the_hitbox_off() -> void:
	var p: Player = _rig()
	var w: Walker = _walker(_at(0, 30))
	var kit: BruteKit = _kit(p)
	await _drive(p, 1, true)
	await _drive(p, 2)
	p.step(DT, Vector2.ZERO, Vector2.ZERO, false, true)  # swap during the wind-up
	await _settle(p, 20)
	assert_bool(kit.punch_hitbox.is_active()).is_false()
	assert_bool(kit.is_punching()).is_false()
	assert_float(_hp(w)).is_equal(40.0)


func test_rest_cancels_a_charge() -> void:
	var p: Player = _rig()
	await _drive(p, 20, false, true)
	p.rest()
	assert_bool(_kit(p).charge.is_charging()).is_false()


# --- input actions ---

func test_attack_action_punches() -> void:
	var runner: GdUnitSceneRunner = scene_runner(RIG)
	var p: Player = runner.scene() as Player
	var punches: Array = _count(_kit(p).punched)
	runner.simulate_action_press("p1_attack")
	await runner.simulate_frames(2)
	runner.simulate_action_release("p1_attack")
	await runner.simulate_frames(1)
	assert_int(punches.size()).is_equal(1)


func test_skill_action_hold_and_release_fires_a_charged_wave() -> void:
	var runner: GdUnitSceneRunner = scene_runner(RIG)
	var p: Player = runner.scene() as Player
	var waves: Array = _count(_kit(p).shockwave_released)
	runner.simulate_action_press("p1_skill")
	for i: int in 60:
		await get_tree().physics_frame
	assert_bool(_kit(p).charge.is_charging()).is_true()
	runner.simulate_action_release("p1_skill")
	for i: int in 3:
		await get_tree().physics_frame
	assert_array(waves).is_equal([true])


func test_skill_action_tap_fires_a_small_wave() -> void:
	var runner: GdUnitSceneRunner = scene_runner(RIG)
	var p: Player = runner.scene() as Player
	var waves: Array = _count(_kit(p).shockwave_released)
	runner.simulate_action_press("p1_skill")
	for i: int in 3:
		await get_tree().physics_frame
	runner.simulate_action_release("p1_skill")
	for i: int in 3:
		await get_tree().physics_frame
	assert_array(waves).is_equal([false])
