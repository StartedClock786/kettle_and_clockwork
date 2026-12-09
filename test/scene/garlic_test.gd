extends GdUnitTestSuite
## Slice 3 chunk 5: garlic in play (plan section 4.5). The ring zeroes the
## bite's life-steal inside it, follows its carrier and vanishes on death; a
## garlic bullet blocks the Vampire's bleed for 3 s while stacks already on
## enemies keep ticking; a censer cloud makes him take x1.2, also under two
## clouds; the Brute and the Gunslinger feel none of it; the icons over his
## head show and clear; any base can carry garlic; the Garlic-Censer Monk is
## a Walker with a cloud.
##
## The player and the enemies have their own physics processing switched
## off, so only the ticks the test drives happen.

const DT: float = 1.0 / 60.0
const RIG: String = "res://scenes/player_rig.tscn"
const WALKER: String = "res://scenes/walker.tscn"
const SHOOTER: String = "res://scenes/shooter.tscn"
const HEAVY: String = "res://scenes/heavy.tscn"
const MONK: String = "res://scenes/garlic_censer_monk.tscn"
const ORIGIN: Vector2 = Vector2(400, 400)
## A bite deals 16 to a Walker (matchup 1.0) and heals half.
const BITE_HEAL: float = 8.0


func after_test() -> void:
	Tuning.load_all()


## A frozen rig at ORIGIN; [param first] is active.
func _rig(first: StringName = &"vampire", second: StringName = &"brute") -> Player:
	var p: Player = scene_runner(RIG).scene() as Player
	p.set_physics_process(false)
	p.global_position = ORIGIN
	var ids: Array[StringName] = [first, second]
	p.setup_party(ids)
	return p


## A frozen enemy from [param scene] at [param offset] from ORIGIN, carrying
## [param garlic].
func _enemy(scene: String, offset: Vector2,
		garlic: GarlicRules.Kind = GarlicRules.Kind.NONE) -> Enemy:
	var e: Enemy = auto_free(load(scene).instantiate()) as Enemy
	if garlic != GarlicRules.Kind.NONE:
		e.garlic = garlic
	add_child(e)
	e.set_physics_process(false)
	e.global_position = ORIGIN + offset
	return e


func _hp(p: Player) -> float:
	return p.party.active_slot().health.current


## Hurts the active hero by [param amount] without going through a hit.
func _hurt(p: Player, amount: float) -> void:
	p.party.active_slot().health.damage(amount)


## An enemy hit from [param source_id] for [param damage].
func _hit(damage: float, source_id: StringName = &"walker", bullet: bool = false,
		garlic: bool = false) -> Hitbox:
	var hb: Hitbox = auto_free(Hitbox.new()) as Hitbox
	hb.source_id = source_id
	hb.damage = damage
	hb.enemy_bullet = bullet
	hb.garlic = garlic
	return hb


## Kills [param e] with a big hit from [param p].
func _kill(e: Enemy, p: Player) -> void:
	var hb: Hitbox = auto_free(Hitbox.new()) as Hitbox
	hb.source = p
	hb.source_id = &"brute"
	hb.damage = 10000.0
	e.receive_hit(hb)


func _steps(p: Player, ticks: int) -> void:
	for i: int in ticks:
		p.step(DT, Vector2.ZERO, Vector2.ZERO, false)


func _kit(p: Player) -> VampireKit:
	return p.kits[0] as VampireKit


# --- the component ---

func test_an_enemy_without_garlic_has_no_source() -> void:
	var w: Enemy = _enemy(WALKER, Vector2(300, 0))
	assert_int(w.garlic).is_equal(GarlicRules.Kind.NONE)
	assert_object(w.garlic_source).is_null()


func test_any_base_can_carry_garlic_as_a_child_component() -> void:
	var w: Enemy = _enemy(WALKER, Vector2(300, 0), GarlicRules.Kind.RING)
	var h: Enemy = _enemy(HEAVY, Vector2(-300, 0), GarlicRules.Kind.RING)
	var s: Enemy = _enemy(SHOOTER, Vector2(0, 300), GarlicRules.Kind.BULLETS)
	for e: Enemy in [w, h, s]:
		assert_object(e.garlic_source).is_not_null()
		assert_bool(e.garlic_source.get_parent() == e).is_true()
		assert_bool(e.garlic_source.is_in_group(GarlicSource.GROUP)).is_true()
	assert_bool(w.garlic_source.has_ring()).is_true()
	assert_bool(h.garlic_source.has_ring()).is_true()
	assert_bool(s.garlic_source.has_ring() or s.garlic_source.has_cloud()).is_false()


func test_the_monk_is_a_walker_with_a_censer_cloud() -> void:
	var m: Enemy = _enemy(MONK, Vector2(300, 0))
	assert_bool(m is Walker).is_true()
	assert_str(String(m.enemy_id)).is_equal("walker")
	assert_float(m.stats.max_hp).is_equal(Tuning.enemy(&"walker").max_hp)
	assert_int(m.garlic).is_equal(GarlicRules.Kind.CENSER)
	assert_bool(m.garlic_source.has_cloud()).is_true()


# --- ring ---

func test_bite_inside_a_ring_steals_no_life() -> void:
	var p: Player = _rig()
	_hurt(p, 50.0)
	var w: Enemy = _enemy(WALKER, Vector2(40, 0), GarlicRules.Kind.RING)
	var healed: float = _kit(p).try_bite(Vector2.RIGHT)
	assert_float(healed).is_equal(0.0)
	assert_float(_hp(p)).is_equal(50.0)
	# The bite itself still lands.
	assert_float(w.health.current).is_equal(w.stats.max_hp - 16.0)


func test_bite_outside_every_ring_heals_normally() -> void:
	var p: Player = _rig()
	_hurt(p, 50.0)
	_enemy(WALKER, Vector2(-100, 0), GarlicRules.Kind.RING)
	_enemy(WALKER, Vector2(40, 0))
	assert_float(_kit(p).try_bite(Vector2.RIGHT)).is_equal(BITE_HEAL)


func test_another_enemy_in_the_ring_also_gives_nothing() -> void:
	var p: Player = _rig()
	_hurt(p, 50.0)
	_enemy(WALKER, Vector2(-60, 0), GarlicRules.Kind.RING)
	_enemy(WALKER, Vector2(40, 0))
	assert_float(_kit(p).try_bite(Vector2.RIGHT)).is_equal(0.0)


func test_the_ring_follows_its_carrier() -> void:
	var p: Player = _rig()
	var w: Enemy = _enemy(WALKER, Vector2(200, 0), GarlicRules.Kind.RING)
	p.refresh_garlic()
	assert_bool(p.garlic.in_ring).is_false()
	w.global_position = ORIGIN + Vector2(60, 0)
	p.refresh_garlic()
	assert_bool(p.garlic.in_ring).is_true()
	assert_vector(w.garlic_source.global_position).is_equal(w.global_position)


func test_the_ring_vanishes_when_its_carrier_dies() -> void:
	var p: Player = _rig()
	_hurt(p, 50.0)
	var ring: Enemy = _enemy(WALKER, Vector2(-40, 0), GarlicRules.Kind.RING)
	_enemy(WALKER, Vector2(40, 0))
	_kill(ring, p)
	assert_bool(ring.garlic_source.has_ring()).is_false()
	var centers: Dictionary = GarlicSource.centers(get_tree())
	assert_array(centers.rings).is_empty()
	assert_float(_kit(p).try_bite(Vector2.RIGHT)).is_equal(BITE_HEAL)


func test_live_ring_tuning_applies() -> void:
	var p: Player = _rig()
	_hurt(p, 50.0)
	Tuning.garlic.ring_lifesteal_mult = 0.5
	_enemy(WALKER, Vector2(40, 0), GarlicRules.Kind.RING)
	assert_float(_kit(p).try_bite(Vector2.RIGHT)).is_equal(BITE_HEAL * 0.5)


# --- garlic bullets ---

func test_a_garlic_shooter_fires_garlic_bullets_and_a_plain_one_does_not() -> void:
	var gs: Shooter = _enemy(SHOOTER, Vector2(300, 0), GarlicRules.Kind.BULLETS) as Shooter
	var ps: Shooter = _enemy(SHOOTER, Vector2(-300, 0)) as Shooter
	var gb: EnemyBullet = gs.fire_at(ORIGIN)
	var pb: EnemyBullet = ps.fire_at(ORIGIN)
	gb.set_physics_process(false)
	pb.set_physics_process(false)
	assert_bool(gb.garlic).is_true()
	assert_bool(pb.garlic).is_false()
	gb.queue_free()
	pb.queue_free()


func test_a_garlic_bullet_blocks_bleed_for_3_s() -> void:
	var p: Player = _rig()
	var w: Enemy = _enemy(WALKER, Vector2(300, 0))
	var s: HeroStats = Tuning.hero(&"vampire")
	p.receive_hit(_hit(8.0, &"shooter", true, true))
	w.add_bleed(1, s, p, &"vampire")
	assert_int(w.bleed_stacks()).is_equal(0)
	_steps(p, 170)
	w.add_bleed(1, s, p, &"vampire")
	assert_int(w.bleed_stacks()).is_equal(0)
	_steps(p, 12)
	w.add_bleed(1, s, p, &"vampire")
	assert_int(w.bleed_stacks()).is_equal(1)


func test_a_claw_after_a_garlic_bullet_adds_no_stack() -> void:
	var p: Player = _rig()
	var w: Enemy = _enemy(WALKER, Vector2(30, 0))
	p.receive_hit(_hit(8.0, &"shooter", true, true))
	p.step(DT, Vector2.ZERO, Vector2.RIGHT, false, false, true, false)
	for i: int in 14:
		p.step(DT, Vector2.ZERO, Vector2.RIGHT, false)
		await get_tree().physics_frame
	assert_float(w.health.current).is_less(w.stats.max_hp)
	assert_int(w.bleed_stacks()).is_equal(0)


func test_existing_stacks_keep_ticking_through_the_block() -> void:
	var p: Player = _rig()
	var w: Enemy = _enemy(WALKER, Vector2(300, 0))
	w.add_bleed(1, Tuning.hero(&"vampire"), p, &"vampire")
	p.receive_hit(_hit(8.0, &"shooter", true, true))
	var before: float = w.health.current
	w.tick_bleed(0.5)
	assert_float(w.health.current).is_equal_approx(before - 1.5, 0.0001)
	assert_int(w.bleed_stacks()).is_equal(1)


func test_a_plain_bullet_does_not_block_bleed() -> void:
	var p: Player = _rig()
	var w: Enemy = _enemy(WALKER, Vector2(300, 0))
	p.receive_hit(_hit(8.0, &"shooter", true, false))
	w.add_bleed(1, Tuning.hero(&"vampire"), p, &"vampire")
	assert_int(w.bleed_stacks()).is_equal(1)


func test_a_garlic_bullet_through_the_dash_still_blocks() -> void:
	var p: Player = _rig()
	var w: Enemy = _enemy(WALKER, Vector2(300, 0))
	p.step(DT, Vector2.RIGHT, Vector2.ZERO, true)
	assert_bool(p.bullet_halved_by_dash()).is_true()
	p.receive_hit(_hit(8.0, &"shooter", true, true))
	w.add_bleed(1, Tuning.hero(&"vampire"), p, &"vampire")
	assert_int(w.bleed_stacks()).is_equal(0)


func test_a_garlic_bullet_on_a_starter_blocks_nothing() -> void:
	var p: Player = _rig(&"brute", &"vampire")
	var w: Enemy = _enemy(WALKER, Vector2(300, 0))
	p.receive_hit(_hit(8.0, &"shooter", true, true))
	assert_bool(p.garlic_bleed_blocked(&"vampire")).is_false()
	w.add_bleed(1, Tuning.hero(&"vampire"), p, &"vampire")
	assert_int(w.bleed_stacks()).is_equal(1)


# --- censer ---

func test_inside_a_cloud_the_vampire_takes_1_2() -> void:
	var p: Player = _rig()
	_enemy(MONK, Vector2(80, 0))
	p.receive_hit(_hit(10.0))
	assert_float(_hp(p)).is_equal_approx(100.0 - 12.0, 0.0001)


func test_two_clouds_still_take_1_2() -> void:
	var p: Player = _rig()
	_enemy(MONK, Vector2(80, 0))
	_enemy(MONK, Vector2(-80, 0))
	p.receive_hit(_hit(10.0))
	assert_float(_hp(p)).is_equal_approx(100.0 - 12.0, 0.0001)


func test_outside_the_cloud_damage_is_normal() -> void:
	var p: Player = _rig()
	_enemy(MONK, Vector2(120, 0))
	p.receive_hit(_hit(10.0))
	assert_float(_hp(p)).is_equal_approx(90.0, 0.0001)


func test_the_cloud_goes_with_the_monk() -> void:
	var p: Player = _rig()
	var m: Enemy = _enemy(MONK, Vector2(80, 0))
	_kill(m, p)
	p.receive_hit(_hit(10.0))
	assert_float(_hp(p)).is_equal_approx(90.0, 0.0001)


func test_the_censer_takes_the_matchup_too() -> void:
	var p: Player = _rig()
	_enemy(MONK, Vector2(80, 0))
	# Vampire vs Shooter: taken x1.2, then the cloud x1.2.
	p.receive_hit(_hit(10.0, &"shooter"))
	assert_float(_hp(p)).is_equal_approx(100.0 - 14.4, 0.0001)


# --- the starters ---

func test_the_brute_feels_no_garlic() -> void:
	_starter_feels_nothing(&"brute")


func test_the_gunslinger_feels_no_garlic() -> void:
	_starter_feels_nothing(&"gunslinger")


## Ring, censer and garlic bullet on [param hero] (Vampire stowed): normal
## damage, no bleed block, no effects, no icons.
func _starter_feels_nothing(hero: StringName) -> void:
	var p: Player = _rig(hero, &"vampire")
	_enemy(MONK, Vector2(80, 0))
	_enemy(WALKER, Vector2(-40, 0), GarlicRules.Kind.RING)
	var max_hp: float = _hp(p)
	var taken: float = Tuning.matchups.get_taken(hero, &"walker")
	p.receive_hit(_hit(10.0))
	assert_float(_hp(p)).is_equal_approx(max_hp - 10.0 * taken, 0.0001)
	p.receive_hit(_hit(1.0, &"shooter", true, true))
	assert_bool(p.garlic_bleed_blocked(hero)).is_false()
	assert_bool(p.garlic_bleed_blocked(&"vampire")).is_false()
	_steps(p, 1)
	assert_array(p.garlic_effects()).is_empty()
	assert_bool(p.garlic_icons.visible).is_false()


# --- icons ---

func test_icons_show_each_effect_on_the_vampire_and_clear() -> void:
	var p: Player = _rig()
	assert_bool(p.garlic_icons.visible).is_false()
	var ring: Enemy = _enemy(WALKER, Vector2(40, 0), GarlicRules.Kind.RING)
	_enemy(MONK, Vector2(-80, 0))
	_steps(p, 1)
	assert_array(p.garlic_icons.shown).is_equal([GarlicRules.EFFECT_RING,
		GarlicRules.EFFECT_CENSER])
	assert_bool(p.garlic_icons.visible).is_true()
	p.receive_hit(_hit(1.0, &"shooter", true, true))
	assert_array(p.garlic_icons.shown).is_equal([GarlicRules.EFFECT_RING,
		GarlicRules.EFFECT_BULLETS, GarlicRules.EFFECT_CENSER])
	_kill(ring, p)
	p.global_position = ORIGIN + Vector2(0, 400)
	_steps(p, 1)
	assert_array(p.garlic_icons.shown).is_equal([GarlicRules.EFFECT_BULLETS])
	_steps(p, 180)
	assert_array(p.garlic_icons.shown).is_empty()
	assert_bool(p.garlic_icons.visible).is_false()


func test_icons_hide_when_a_starter_is_swapped_in() -> void:
	var p: Player = _rig()
	_enemy(WALKER, Vector2(40, 0), GarlicRules.Kind.RING)
	_steps(p, 1)
	assert_array(p.garlic_icons.shown).is_equal([GarlicRules.EFFECT_RING])
	p.step(DT, Vector2.ZERO, Vector2.ZERO, false, true)
	assert_str(String(p.active_hero_id())).is_equal("brute")
	assert_array(p.garlic_icons.shown).is_empty()


func test_a_rest_clears_the_bleed_block() -> void:
	var p: Player = _rig()
	p.receive_hit(_hit(1.0, &"shooter", true, true))
	assert_bool(p.garlic_bleed_blocked(&"vampire")).is_true()
	p.rest()
	assert_bool(p.garlic_bleed_blocked(&"vampire")).is_false()
	assert_array(p.garlic_icons.shown).is_empty()
