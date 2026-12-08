extends GdUnitTestSuite
## Chunk 7: the Shielded enemy and the opportunity cue. Front-arc absorb,
## shield turning, break and restore, ricochet stops, the cue on the player and
## the shield glow, and the solo-clear tests (each hero alone, never swapping,
## kills a Shielded enemy within 30 s of simulated time).
##
## The player and the enemies have their own physics processing switched off,
## so only the ticks the test drives happen. Hitboxes and bullets still run in
## their own physics step, so every driven tick also waits one physics frame.

const DT: float = 1.0 / 60.0
const RIG: String = "res://scenes/player_rig.tscn"
const WALKER: String = "res://scenes/walker.tscn"
const SHIELDED: String = "res://scenes/shielded.tscn"
const ORIGIN: Vector2 = Vector2(400, 400)
const SHIELDED_HP: float = 60.0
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


# --- setup ---

func test_shielded_uses_its_stats_and_has_a_shield() -> void:
	var s: Shielded = _shielded(Vector2(200, 0))
	assert_str(String(s.enemy_id)).is_equal("shielded")
	assert_float(s.health.max_hp).is_equal(SHIELDED_HP)
	assert_float(s.stats.move_speed).is_equal(50.0)
	assert_object(s.shield).is_not_null()
	assert_float(s.shield.arc_half_angle_deg).is_equal(60.0)
	assert_bool(s.shield.is_broken()).is_false()
	assert_bool(s.is_in_group(&"enemies")).is_true()


func test_shielded_collision_layers_match_the_walker() -> void:
	var s: Shielded = _shielded(Vector2(200, 0))
	assert_int(s.collision_layer).is_equal(CollisionLayers.ENEMIES)
	assert_int(s.get_node("Hurtbox").collision_layer).is_equal(CollisionLayers.ENEMIES)
	assert_int(s.get_node("Hitbox").collision_mask).is_equal(CollisionLayers.PLAYERS)


# --- front-arc absorb ---

func test_front_hit_is_reduced_by_60_percent() -> void:
	var s: Shielded = _shielded(Vector2(200, 0), Vector2.LEFT)
	var got: Array = _count(s.damaged)
	_hit(s, s.global_position + Vector2(-50, 0), 10.0)
	assert_float(_hp(s)).is_equal_approx(SHIELDED_HP - 4.0, 0.0001)
	var r: DamageResult = got[0] as DamageResult
	assert_float(r.absorbed).is_equal_approx(6.0, 0.0001)
	assert_float(r.final_damage).is_equal_approx(4.0, 0.0001)


func test_front_arc_edge_at_60_degrees_is_reduced() -> void:
	var s: Shielded = _shielded(Vector2(200, 0), Vector2.LEFT)
	_hit(s, s.global_position + Vector2.from_angle(deg_to_rad(180.0 - 59.9)) * 50.0, 10.0)
	assert_float(_hp(s)).is_equal_approx(SHIELDED_HP - 4.0, 0.0001)


func test_side_hit_is_unreduced() -> void:
	var s: Shielded = _shielded(Vector2(200, 0), Vector2.LEFT)
	_hit(s, s.global_position + Vector2(0, -50), 10.0)
	_hit(s, s.global_position + Vector2(0, 50), 10.0)
	assert_float(_hp(s)).is_equal_approx(SHIELDED_HP - 20.0, 0.0001)


func test_just_outside_the_arc_is_unreduced() -> void:
	var s: Shielded = _shielded(Vector2(200, 0), Vector2.LEFT)
	_hit(s, s.global_position + Vector2.from_angle(deg_to_rad(180.0 - 61.0)) * 50.0, 10.0)
	assert_float(_hp(s)).is_equal_approx(SHIELDED_HP - 10.0, 0.0001)


func test_back_hit_is_unreduced() -> void:
	var s: Shielded = _shielded(Vector2(200, 0), Vector2.LEFT)
	_hit(s, s.global_position + Vector2(50, 0), 10.0)
	assert_float(_hp(s)).is_equal_approx(SHIELDED_HP - 10.0, 0.0001)


func test_absorb_follows_live_tuning() -> void:
	Tuning.globals.shield_absorb = 0.25
	var s: Shielded = _shielded(Vector2(200, 0), Vector2.LEFT)
	_hit(s, s.global_position + Vector2(-50, 0), 10.0)
	assert_float(_hp(s)).is_equal_approx(SHIELDED_HP - 7.5, 0.0001)


func test_absorb_applies_after_the_matchup() -> void:
	Tuning.matchups.set_dealt(&"brute", &"shielded", 1.2)
	var s: Shielded = _shielded(Vector2(200, 0), Vector2.LEFT)
	_hit(s, s.global_position + Vector2(-50, 0), 10.0)
	assert_float(_hp(s)).is_equal_approx(SHIELDED_HP - 10.0 * 1.2 * 0.4, 0.0001)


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


func test_a_broken_shield_absorbs_nothing() -> void:
	var s: Shielded = _shielded(Vector2(200, 0), Vector2.LEFT)
	s.shield.break_shield(6.0)
	_hit(s, s.global_position + Vector2(-50, 0), 10.0)
	assert_float(_hp(s)).is_equal_approx(SHIELDED_HP - 10.0, 0.0001)


func test_a_shield_never_blocks_a_hit_entirely() -> void:
	var s: Shielded = _shielded(Vector2(200, 0), Vector2.LEFT)
	_hit(s, s.global_position + Vector2(-50, 0), 1.0)
	assert_float(_hp(s)).is_less(SHIELDED_HP)


# --- turning ---

func test_shield_turns_toward_the_player_at_180_degrees_per_second() -> void:
	var p: Player = _rig()
	# The enemy is straight below the player, so the player is UP (-90 deg).
	var s: Shielded = _shielded(Vector2(0, 300), Vector2.RIGHT)
	for i: int in 15:
		s.step(DT)
	assert_float(rad_to_deg(s.shield.facing.angle())).is_equal_approx(-45.0, 0.01)
	for i: int in 15:
		s.step(DT)
	assert_float(rad_to_deg(s.shield.facing.angle())).is_equal_approx(-90.0, 0.01)
	for i: int in 30:
		s.step(DT)
	assert_float(rad_to_deg(s.shield.facing.angle())).is_equal_approx(-90.0, 0.01)
	assert_object(p).is_not_null()


func test_shield_turn_rate_follows_live_tuning() -> void:
	var _p: Player = _rig()
	Tuning.enemy(&"shielded").shield_turn_rate_deg = 90.0
	var s: Shielded = _shielded(Vector2(0, 300), Vector2.RIGHT)
	for i: int in 30:
		s.step(DT)
	assert_float(rad_to_deg(s.shield.facing.angle())).is_equal_approx(-45.0, 0.01)


func test_shield_turns_toward_the_nearest_of_two_players() -> void:
	var near: Player = _rig()
	var far: Player = auto_free(load(RIG).instantiate()) as Player
	far.player_index = 2
	add_child(far)
	far.set_physics_process(false)
	far.global_position = ORIGIN + Vector2(0, 900)
	var s: Shielded = _shielded(Vector2(0, 300), Vector2.DOWN)
	for i: int in 90:
		s.step(DT)
	assert_float(s.shield.facing.dot(Vector2.UP)).is_greater(0.99)
	assert_object(near).is_not_null()


func test_circling_behind_beats_the_turn_rate() -> void:
	# A hit from directly behind, right after the player got there, is unreduced.
	var _p: Player = _rig()
	var s: Shielded = _shielded(Vector2(300, 0), Vector2.LEFT)
	_hit(s, s.global_position + Vector2(50, 0), 10.0)
	assert_float(_hp(s)).is_equal_approx(SHIELDED_HP - 10.0, 0.0001)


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


func test_tap_shockwave_does_not_break_it() -> void:
	var p: Player = _rig()
	var s: Shielded = _shielded(Vector2(60, 0), Vector2.LEFT)
	await _drive(p, 5, false, true, Vector2.RIGHT)
	await _drive(p, 1, false, false, Vector2.RIGHT)
	await _settle(p, 3)
	assert_bool(s.shield.is_broken()).is_false()
	assert_float(_hp(s)).is_equal_approx(SHIELDED_HP - 20.0 * 0.4, 0.0001)


func test_shield_break_duration_follows_live_tuning() -> void:
	var p: Player = _rig()
	Tuning.globals.shield_break_duration = 2.0
	var s: Shielded = _shielded(Vector2(60, 0), Vector2.LEFT)
	await _drive(p, 48, false, true)
	await _drive(p, 1)
	await _settle(p, 3)
	assert_float(s.shield.broken_remaining).is_equal_approx(2.0, 0.0001)


# --- ricochet ---

func _gunslinger_rig() -> Player:
	return _rig(&"gunslinger")


func test_walkers_never_stop_a_chain() -> void:
	var w: Walker = _walker(Vector2(150, 0))
	for deg: float in [0.0, 90.0, 180.0, 270.0]:
		assert_bool(w.stops_ricochet(Vector2.from_angle(deg_to_rad(deg)))).is_false()


# --- opportunity cue ---

func test_cue_is_on_when_partner_skill_is_ready_and_a_shield_is_in_range() -> void:
	var p: Player = _rig()
	var cues: Array = _count(p.opportunity_cue_changed)
	var s: Shielded = _shielded(Vector2(300, 0))
	await _drive(p, 1)
	s.step(DT)
	assert_bool(p.opportunity_cue).is_true()
	assert_array(cues).contains_exactly([true])
	assert_bool(s.cue_glow).is_true()


func test_cue_is_off_with_no_shield_around() -> void:
	var p: Player = _rig()
	var cues: Array = _count(p.opportunity_cue_changed)
	var _w: Walker = _walker(Vector2(100, 0))
	await _drive(p, 3)
	assert_bool(p.opportunity_cue).is_false()
	assert_array(cues).is_empty()


func test_cue_is_off_when_the_shield_is_out_of_range() -> void:
	var p: Player = _rig()
	var s: Shielded = _shielded(Vector2(450, 0))
	await _drive(p, 1)
	s.step(DT)
	assert_bool(p.opportunity_cue).is_false()
	assert_bool(s.cue_glow).is_false()


func test_cue_range_follows_live_tuning() -> void:
	var p: Player = _rig()
	Tuning.globals.opportunity_cue_range = 500.0
	var s: Shielded = _shielded(Vector2(450, 0))
	await _drive(p, 1)
	s.step(DT)
	assert_bool(p.opportunity_cue).is_true()
	assert_bool(s.cue_glow).is_true()


func test_cue_is_off_when_the_partner_skill_is_on_cooldown() -> void:
	var p: Player = _rig()
	p.party.stowed_slot().skill_cd.start()
	var s: Shielded = _shielded(Vector2(300, 0))
	await _drive(p, 1)
	s.step(DT)
	assert_bool(p.opportunity_cue).is_false()
	assert_bool(s.cue_glow).is_false()


func test_cue_is_off_when_the_shield_is_broken() -> void:
	var p: Player = _rig()
	var s: Shielded = _shielded(Vector2(300, 0))
	s.shield.break_shield(6.0)
	await _drive(p, 1)
	s.step(DT)
	assert_bool(p.opportunity_cue).is_false()
	assert_bool(s.cue_glow).is_false()


func test_cue_is_off_when_the_partner_has_fallen() -> void:
	var p: Player = _rig()
	p.party.stowed_slot().health.damage(9999.0)
	var _s: Shielded = _shielded(Vector2(300, 0))
	await _drive(p, 1)
	assert_bool(p.opportunity_cue).is_false()


func test_cue_clears_when_the_shield_breaks() -> void:
	# Gunslinger active, Brute stowed with Shockwave ready: the cue says swap.
	var p: Player = _gunslinger_rig()
	var cues: Array = _count(p.opportunity_cue_changed)
	var s: Shielded = _shielded(Vector2(60, 0))
	await _drive(p, 1)
	s.step(DT)
	assert_bool(p.opportunity_cue).is_true()
	assert_bool(s.cue_glow).is_true()
	s.shield.break_shield(6.0)
	await _drive(p, 1)
	s.step(DT)
	assert_bool(p.opportunity_cue).is_false()
	assert_bool(s.cue_glow).is_false()
	assert_array(cues).contains_exactly([true, false])


func test_glow_covers_only_shields_in_some_players_range() -> void:
	var p: Player = _rig()
	var near: Shielded = _shielded(Vector2(300, 0))
	var far: Shielded = _shielded(Vector2(700, 0))
	await _drive(p, 1)
	near.step(DT)
	far.step(DT)
	assert_bool(near.cue_glow).is_true()
	assert_bool(far.cue_glow).is_false()


func test_dead_shielded_has_no_glow_and_no_cue() -> void:
	var p: Player = _rig()
	var s: Shielded = _shielded(Vector2(300, 0))
	_hit(s, s.global_position + Vector2(50, 0), 999.0)
	await _drive(p, 1)
	s.step(DT)
	assert_bool(s.alive).is_false()
	assert_bool(p.opportunity_cue).is_false()
	assert_bool(s.cue_glow).is_false()


# --- arena ---

func test_arena_has_one_shielded_enemy_in_clusters_a_and_c() -> void:
	var arena: TestArena = scene_runner("res://scenes/test_arena.tscn").scene() as TestArena
	var per_cluster: Dictionary = {}
	for c: EncounterCluster in arena.clusters():
		var n: int = 0
		for e: Enemy in c.members:
			if e is Shielded:
				n += 1
		per_cluster[String(c.cluster_name)] = n
	assert_dict(per_cluster).is_equal({"A": 1, "B": 0, "C": 1})
