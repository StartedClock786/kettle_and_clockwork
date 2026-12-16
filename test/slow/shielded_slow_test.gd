extends GdUnitTestSuite
## Chunk 7: the Shielded enemy and the opportunity cue. Front-arc absorb,
## shield turning, break and restore, ricochet stops, the cue on the player and
## the shield glow, and the solo-clear tests (each hero alone, never swapping,
## kills a Shielded enemy within 30 s of simulated time).
##
## The player and the enemies have their own physics processing switched off,
## so only the ticks the test drives happen. Hitboxes and bullets still run in
## their own physics step, so every driven tick also waits one physics frame.
##
## Slow half: tests here take 1 s or more each. The rest of this suite is
## in test/scene/shielded_test.gd; tools/test.sh dev leaves this folder out.

const DT: float = 1.0 / 60.0
const RIG: String = "res://scenes/player_rig.tscn"
const WALKER: String = "res://scenes/walker.tscn"
const SHIELDED: String = "res://scenes/shielded.tscn"
const ORIGIN: Vector2 = Vector2(400, 400)
const SHIELDED_HP: float = 60.0
const WALKER_HP: float = 40.0


func after_test() -> void:
	Tuning.load_all()


## A frozen rig at ORIGIN. [param first] is the hero active from the start.
func _rig(first: StringName = &"brute") -> Player:
	var p: Player = scene_runner(RIG).scene() as Player
	p.set_physics_process(false)
	p.global_position = ORIGIN
	if first != &"brute":
		var ids: Array[StringName] = [first, &"brute"]
		p.setup_party(ids)
	return p


## A frozen Shielded enemy at [param offset] from ORIGIN, shield facing
## [param facing].
func _shielded(offset: Vector2, facing: Vector2 = Vector2.LEFT) -> Shielded:
	var s: Shielded = auto_free(load(SHIELDED).instantiate()) as Shielded
	add_child(s)
	s.set_physics_process(false)
	s.global_position = ORIGIN + offset
	s.shield.facing = facing.normalized()
	return s


func _walker(offset: Vector2) -> Walker:
	var w: Walker = auto_free(load(WALKER).instantiate()) as Walker
	add_child(w)
	w.set_physics_process(false)
	w.global_position = ORIGIN + offset
	return w


func _drive(p: Player, ticks: int, attack: bool = false, skill: bool = false,
		aim: Vector2 = Vector2.ZERO, swap: bool = false) -> void:
	for i: int in ticks:
		p.step(DT, Vector2.ZERO, aim, false, swap and i == 0, attack, skill)
		await get_tree().physics_frame


func _settle(p: Player, ticks: int = 70) -> void:
	await _drive(p, ticks)


func _hp(e: Enemy) -> float:
	return e.health.current


func _count(sig: Signal) -> Array:
	var got: Array = []
	sig.connect(func(arg: Variant) -> void: got.append(arg))
	return got


# --- ricochet ---

func _gunslinger_rig() -> Player:
	return _rig(&"gunslinger")


## A bare hit from a source standing at [param from].
func _hit(target: Enemy, from: Vector2, damage: float, source_id: StringName = &"brute") -> void:
	var src: Node2D = auto_free(Node2D.new()) as Node2D
	add_child(src)
	src.global_position = from
	var hb: Hitbox = auto_free(Hitbox.new()) as Hitbox
	hb.source = src
	hb.source_id = source_id
	hb.damage = damage
	target.receive_hit(hb)


func test_front_hit_bullet_does_not_chain() -> void:
	var p: Player = _gunslinger_rig()
	var s: Shielded = _shielded(Vector2(150, 0), Vector2.LEFT)
	var w: Walker = _walker(Vector2(150, 70))
	await _drive(p, 1, true, false, Vector2.RIGHT)
	await _settle(p)
	assert_float(_hp(s)).is_equal_approx(SHIELDED_HP - 4.0, 0.0001)
	assert_float(_hp(w)).is_equal(WALKER_HP)


func test_back_hit_bullet_chains() -> void:
	var p: Player = _gunslinger_rig()
	var s: Shielded = _shielded(Vector2(150, 0), Vector2.RIGHT)
	var w: Walker = _walker(Vector2(150, 70))
	await _drive(p, 1, true, false, Vector2.RIGHT)
	await _settle(p)
	assert_float(_hp(s)).is_equal_approx(SHIELDED_HP - 10.0, 0.0001)
	assert_float(_hp(w)).is_equal_approx(WALKER_HP - 8.0, 0.0001)


func test_side_hit_bullet_chains() -> void:
	var p: Player = _gunslinger_rig()
	var s: Shielded = _shielded(Vector2(150, 0), Vector2.UP)
	var w: Walker = _walker(Vector2(150, 70))
	await _drive(p, 1, true, false, Vector2.RIGHT)
	await _settle(p)
	assert_float(_hp(s)).is_equal_approx(SHIELDED_HP - 10.0, 0.0001)
	assert_float(_hp(w)).is_equal_approx(WALKER_HP - 8.0, 0.0001)


func test_front_hit_chains_after_the_shield_breaks() -> void:
	var p: Player = _gunslinger_rig()
	var s: Shielded = _shielded(Vector2(150, 0), Vector2.LEFT)
	var w: Walker = _walker(Vector2(150, 70))
	s.shield.break_shield(6.0)
	await _drive(p, 1, true, false, Vector2.RIGHT)
	await _settle(p)
	assert_float(_hp(s)).is_equal_approx(SHIELDED_HP - 10.0, 0.0001)
	assert_float(_hp(w)).is_equal_approx(WALKER_HP - 8.0, 0.0001)


func test_a_bounce_arriving_on_the_shield_front_is_absorbed_and_ends_the_chain() -> void:
	Tuning.globals.max_bounces = 2
	var p: Player = _gunslinger_rig()
	var first: Walker = _walker(Vector2(150, 0))
	# The hop comes from the first Walker, straight below the shield.
	var s: Shielded = _shielded(Vector2(150, -80), Vector2.DOWN)
	var last: Walker = _walker(Vector2(150, -180))
	await _drive(p, 1, true, false, Vector2.RIGHT)
	await _settle(p)
	assert_float(_hp(first)).is_equal_approx(WALKER_HP - 10.0, 0.0001)
	assert_float(_hp(s)).is_equal_approx(SHIELDED_HP - 8.0 * 0.4, 0.0001)
	assert_float(_hp(last)).is_equal(WALKER_HP)


func test_a_bounce_arriving_on_the_shield_back_chains_on() -> void:
	Tuning.globals.max_bounces = 2
	var p: Player = _gunslinger_rig()
	var first: Walker = _walker(Vector2(150, 0))
	var s: Shielded = _shielded(Vector2(150, -80), Vector2.UP)
	var last: Walker = _walker(Vector2(150, -180))
	await _drive(p, 1, true, false, Vector2.RIGHT)
	await _settle(p)
	assert_float(_hp(first)).is_equal_approx(WALKER_HP - 10.0, 0.0001)
	assert_float(_hp(s)).is_equal_approx(SHIELDED_HP - 8.0, 0.0001)
	assert_float(_hp(last)).is_equal_approx(WALKER_HP - 6.4, 0.0001)


func test_cue_clears_when_the_partner_uses_its_skill() -> void:
	# Brute active, Gunslinger stowed with Fan Volley ready: cue on. Swap in the
	# Gunslinger and fire the volley; the new partner (Brute) has used nothing,
	# so to see the "skill used" rule, check the stowed Gunslinger afterwards.
	var p: Player = _rig()
	var s: Shielded = _shielded(Vector2(300, 0))
	await _drive(p, 1)
	assert_bool(p.opportunity_cue).is_true()
	await _drive(p, 1, false, true, Vector2.UP, true)  # swap in, volley upward
	assert_str(String(p.active_hero_id())).is_equal("gunslinger")
	assert_bool(p.party.active_slot().skill_cd.is_ready()).is_false()
	# Brute (now the partner) still has Shockwave ready: cue stays on.
	assert_bool(p.opportunity_cue).is_true()
	# Swap back once the swap cooldown allows: the partner is the Gunslinger,
	# whose skill was used, so the cue is off.
	await _drive(p, 121)
	await _drive(p, 1, false, false, Vector2.ZERO, true)
	assert_str(String(p.active_hero_id())).is_equal("brute")
	assert_bool(p.opportunity_cue).is_false()
	s.step(DT)
	assert_bool(s.cue_glow).is_false()
	await _settle(p)


# --- solo clears (each hero alone, never swapping, within 30 s) ---

const SOLO_LIMIT_TICKS: int = 30 * 60


## Fights a Shielded enemy with only the active hero. Each tick the hero aims
## at the enemy and presses attack every other tick (one press = one attack,
## Slice 2 chunk 0b); [param keep_at] is the distance it closes to.
## The enemy is live (chases, turns its shield, attacks). Returns the ticks used.
func _solo_fight(p: Player, s: Shielded, keep_at: float) -> int:
	var swaps: Array = _count(p.swapped)
	var ticks: int = 0
	while s.alive and ticks < SOLO_LIMIT_TICKS:
		var to: Vector2 = s.global_position - p.global_position
		var move: Vector2 = to if to.length() > keep_at else Vector2.ZERO
		p.step(DT, move, to, false, false, ticks % 2 == 0, false)
		s.step(DT)
		await get_tree().physics_frame
		ticks += 1
	assert_array(swaps).is_empty()
	return ticks


func test_brute_alone_kills_a_shielded_within_30_s() -> void:
	var p: Player = _rig(&"brute")
	var s: Shielded = _shielded(Vector2(200, 0))
	var ticks: int = await _solo_fight(p, s, 40.0)
	assert_bool(s.alive).is_false()
	assert_int(ticks).is_less_equal(SOLO_LIMIT_TICKS)
	assert_str(String(p.active_hero_id())).is_equal("brute")
	assert_bool(p.party.active_slot().is_dead()).is_false()


func test_gunslinger_alone_kills_a_shielded_within_30_s() -> void:
	var p: Player = _rig(&"gunslinger")
	var s: Shielded = _shielded(Vector2(200, 0))
	var ticks: int = await _solo_fight(p, s, 9999.0)
	await _settle(p)
	assert_bool(s.alive).is_false()
	assert_int(ticks).is_less_equal(SOLO_LIMIT_TICKS)
	assert_str(String(p.active_hero_id())).is_equal("gunslinger")
	assert_bool(p.party.active_slot().is_dead()).is_false()


func test_a_real_brute_punch_from_the_front_is_reduced() -> void:
	var p: Player = _rig()
	var s: Shielded = _shielded(Vector2(40, 0), Vector2.LEFT)
	await _drive(p, 1, true, false, Vector2.RIGHT)
	await _settle(p, 20)
	assert_float(_hp(s)).is_equal_approx(SHIELDED_HP - 18.0 * 0.4, 0.0001)


func test_a_real_brute_punch_from_behind_is_unreduced() -> void:
	var p: Player = _rig()
	var s: Shielded = _shielded(Vector2(40, 0), Vector2.RIGHT)
	await _drive(p, 1, true, false, Vector2.RIGHT)
	await _settle(p, 20)
	assert_float(_hp(s)).is_equal_approx(SHIELDED_HP - 18.0, 0.0001)


# --- break and restore ---

func test_charged_shockwave_breaks_it_for_6_s_then_it_restores() -> void:
	var p: Player = _rig()
	var s: Shielded = _shielded(Vector2(60, 0), Vector2.LEFT)
	await _drive(p, 48, false, true)
	await _drive(p, 1)
	await _settle(p, 3)
	assert_bool(s.shield.is_broken()).is_true()
	assert_float(s.shield.broken_remaining).is_equal_approx(6.0, 0.0001)
	# Chunk 9b: the breaking hit on the front arc is soaked whole by the shield.
	assert_float(_hp(s)).is_equal(SHIELDED_HP)
	p.global_position = ORIGIN + Vector2(-5000, 0)
	for i: int in 359:
		s.step(DT)
	assert_bool(s.shield.is_broken()).is_true()
	s.step(DT)
	s.step(DT)
	assert_bool(s.shield.is_broken()).is_false()
	var before: float = _hp(s)
	_hit(s, s.global_position + s.shield.facing * 50.0, 10.0)
	assert_float(_hp(s)).is_equal_approx(before - 4.0, 0.0001)


func test_shield_break_duration_follows_live_tuning() -> void:
	var p: Player = _rig()
	Tuning.globals.shield_break_duration = 2.0
	var s: Shielded = _shielded(Vector2(60, 0), Vector2.LEFT)
	await _drive(p, 48, false, true)
	await _drive(p, 1)
	await _settle(p, 3)
	assert_float(s.shield.broken_remaining).is_equal_approx(2.0, 0.0001)
