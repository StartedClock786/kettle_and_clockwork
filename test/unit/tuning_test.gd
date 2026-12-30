extends GdUnitTestSuite

var _tuning: Node


func before_test() -> void:
	_tuning = auto_free(load("res://src/autoload/tuning.gd").new())
	_tuning.load_all()


func test_autoload_is_registered_and_loaded() -> void:
	var live: Node = Engine.get_main_loop().root.get_node_or_null("Tuning")
	assert_object(live).is_not_null()
	assert_object(live.get("globals")).is_not_null()


func test_all_resources_load() -> void:
	for id: StringName in [&"brute", &"gunslinger"]:
		assert_object(_tuning.hero(id)).is_not_null()
		assert_str(String(_tuning.hero(id).hero_id)).is_equal(String(id))
	for id: StringName in [&"walker", &"shielded", &"flyer", &"digger"]:
		assert_object(_tuning.enemy(id)).is_not_null()
		assert_str(String(_tuning.enemy(id).enemy_id)).is_equal(String(id))
	assert_object(_tuning.matchups).is_not_null()
	assert_object(_tuning.globals).is_not_null()


func test_hero_defaults_match_plan() -> void:
	var b: HeroStats = _tuning.hero(&"brute")
	assert_float(b.max_hp).is_equal(140.0)
	assert_float(b.move_speed).is_equal(150.0)
	assert_float(b.dash_distance).is_equal(90.0)
	assert_float(b.dash_duration).is_equal(0.15)
	assert_float(b.dash_cooldown).is_equal(1.2)
	assert_float(b.attack_damage).is_equal(18.0)
	assert_float(b.attack_interval).is_equal(0.45)
	assert_float(b.attack_range).is_equal(56.0)
	assert_float(b.attack_arc_deg).is_equal(90.0)
	assert_float(b.attack_windup).is_equal(0.10)
	assert_float(b.attack_active).is_equal(0.12)
	assert_float(b.knockback).is_equal(120.0)
	assert_float(b.skill_cooldown).is_equal(6.0)
	assert_float(b.tap_cone_deg).is_equal(120.0)
	assert_float(b.tap_radius).is_equal(80.0)
	assert_float(b.tap_damage).is_equal(20.0)
	assert_float(b.charge_time).is_equal(0.8)
	assert_float(b.charge_radius).is_equal(130.0)
	assert_float(b.charge_damage).is_equal(35.0)
	assert_float(b.charge_move_mult).is_equal(0.5)
	var g: HeroStats = _tuning.hero(&"gunslinger")
	assert_float(g.max_hp).is_equal(80.0)
	assert_float(g.move_speed).is_equal(190.0)
	assert_float(g.dash_distance).is_equal(90.0)
	assert_float(g.dash_cooldown).is_equal(1.2)
	assert_float(g.attack_damage).is_equal(10.0)
	assert_float(g.attack_interval).is_equal(0.30)
	assert_float(g.attack_range).is_equal(360.0)
	assert_float(g.projectile_speed).is_equal(420.0)
	assert_float(g.skill_cooldown).is_equal(7.0)
	assert_int(g.fan_count).is_equal(5)
	assert_float(g.fan_spread_deg).is_equal(60.0)
	assert_float(g.fan_damage).is_equal(8.0)


func test_enemy_defaults_match_plan() -> void:
	var w: EnemyStats = _tuning.enemy(&"walker")
	assert_float(w.max_hp).is_equal(40.0)
	assert_float(w.move_speed).is_equal(70.0)
	assert_float(w.windup).is_equal(0.4)
	assert_float(w.damage).is_equal(10.0)
	assert_float(w.attack_interval).is_equal(1.2)
	var s: EnemyStats = _tuning.enemy(&"shielded")
	assert_float(s.max_hp).is_equal(60.0)
	assert_float(s.move_speed).is_equal(50.0)
	assert_float(s.windup).is_equal(0.5)
	assert_float(s.damage).is_equal(12.0)
	assert_float(s.attack_interval).is_equal(1.4)
	assert_float(s.shield_turn_rate_deg).is_equal(180.0)
	var f: EnemyStats = _tuning.enemy(&"flyer")
	assert_float(f.max_hp).is_equal(25.0)
	assert_float(f.move_speed).is_equal(90.0)
	assert_float(f.windup).is_equal(0.5)
	assert_float(f.damage).is_equal(8.0)
	assert_float(f.attack_interval).is_equal(1.6)
	assert_float(f.hover_height).is_equal(14.0)
	var d: EnemyStats = _tuning.enemy(&"digger")
	assert_float(d.max_hp).is_equal(35.0)
	assert_float(d.move_speed).is_equal(110.0)
	assert_float(d.damage).is_equal(14.0)
	assert_float(d.surface_trigger_distance).is_equal(48.0)
	assert_float(d.telegraph_time).is_equal(0.5)
	assert_float(d.surfaced_time).is_equal(2.5)


func test_global_defaults_match_plan() -> void:
	var g: GlobalTuning = _tuning.globals
	assert_float(g.shield_absorb).is_equal(0.6)
	assert_float(g.shield_break_duration).is_equal(6.0)
	assert_float(g.shield_arc_half_angle_deg).is_equal(60.0)
	assert_float(g.bounce_range).is_equal(140.0)
	assert_float(g.bounce_damage_mult).is_equal(0.8)
	assert_int(g.max_bounces).is_equal(1)
	assert_float(g.swap_cooldown).is_equal(2.0)
	assert_float(g.swap_invulnerability).is_equal(0.15)
	assert_float(g.aim_cone_half_angle).is_equal(30.0)
	assert_float(g.aim_assist_range).is_equal(320.0)
	assert_float(g.cluster_aggro_radius).is_equal(200.0)
	assert_float(g.opportunity_cue_range).is_equal(400.0)


## Slice 3 chunk 0 added rows for the Vampire, Shooter and Heavy (the full
## table is checked in slice3_tuning_test.gd); the sixteen Slice 1 values
## must all still be there.
func test_matchup_table_has_all_sixteen_values() -> void:
	var slice1: Array[String] = []
	for hero: String in ["brute", "gunslinger"]:
		for enemy: String in ["walker", "shielded", "flyer", "digger"]:
			slice1.append("%s/%s" % [hero, enemy])
	for k: String in slice1:
		assert_bool(_tuning.matchups.dealt.has(k)).override_failure_message("dealt " + k).is_true()
		assert_bool(_tuning.matchups.taken.has(k)).override_failure_message("taken " + k).is_true()
	assert_float(_tuning.matchups.get_dealt(&"brute", &"flyer")).is_equal(0.8)
	assert_float(_tuning.matchups.get_taken(&"gunslinger", &"walker")).is_equal(1.2)
	assert_float(_tuning.matchups.get_dealt(&"gunslinger", &"digger")).is_equal(1.15)


func test_missing_matchup_defaults_to_one() -> void:
	# An id with no row (the Vampire had none in Slice 1; she has rows now).
	assert_float(_tuning.matchups.get_dealt(&"vampire", &"runner")).is_equal(1.0)
	assert_float(_tuning.matchups.get_taken(&"nobody", &"walker")).is_equal(1.0)


func test_runtime_edits_do_not_leak_into_other_instances() -> void:
	_tuning.globals.shield_absorb = 0.9
	_tuning.matchups.set_dealt(&"brute", &"walker", 2.0)
	var other: Node = auto_free(load("res://src/autoload/tuning.gd").new())
	other.load_all()
	assert_float(other.globals.shield_absorb).is_equal(0.6)
	assert_float(other.matchups.get_dealt(&"brute", &"walker")).is_equal(1.0)


func test_load_all_discards_runtime_edits() -> void:
	_tuning.globals.bounce_range = 999.0
	_tuning.load_all()
	assert_float(_tuning.globals.bounce_range).is_equal(140.0)


func test_edit_changes_the_next_damage_result() -> void:
	var before: float = DamageCalc.resolve(10.0, 1.0, _tuning.globals.shield_absorb).final_damage
	_tuning.globals.shield_absorb = 0.9
	var after: float = DamageCalc.resolve(10.0, 1.0, _tuning.globals.shield_absorb).final_damage
	assert_float(before).is_equal_approx(4.0, 0.0001)
	assert_float(after).is_equal_approx(1.0, 0.0001)


func test_melee_defaults() -> void:
	var w: EnemyStats = _tuning.enemy(&"walker")
	assert_float(w.attack_range).is_equal(34.0)
	assert_float(w.attack_active).is_equal(0.12)
	assert_float(w.hitbox_reach).is_equal(18.0)
	assert_float(w.hitbox_radius).is_equal(20.0)
