extends GdUnitTestSuite
## Slice 3 chunk 0: the new tuning resources load with the plan's defaults
## (sections 4.2 to 4.6 and 4.11), and the matchup table has a row for every
## hero against every enemy.

const HEROES: Array[StringName] = [&"brute", &"gunslinger", &"vampire"]
const ENEMIES: Array[StringName] = [&"walker", &"shielded", &"flyer", &"digger",
	&"shooter", &"heavy"]

## Plan sections 4.2 to 4.4: [dealt, taken] per hero/enemy.
const PLAN_MATCHUPS: Dictionary = {
	"brute/walker": [1.0, 0.85], "brute/shielded": [1.0, 1.0],
	"brute/flyer": [0.8, 1.2], "brute/digger": [1.0, 1.0],
	"brute/shooter": [1.0, 1.2], "brute/heavy": [1.0, 0.85],
	"gunslinger/walker": [1.0, 1.2], "gunslinger/shielded": [1.0, 1.0],
	"gunslinger/flyer": [1.2, 0.9], "gunslinger/digger": [1.15, 1.15],
	"gunslinger/shooter": [1.15, 1.0], "gunslinger/heavy": [0.8, 1.2],
	"vampire/walker": [1.0, 1.0], "vampire/shielded": [0.85, 1.0],
	"vampire/flyer": [1.15, 0.9], "vampire/digger": [1.0, 1.0],
	"vampire/shooter": [1.0, 1.2], "vampire/heavy": [1.0, 1.15],
}

var _tuning: Node


func before_test() -> void:
	_tuning = auto_free(load("res://src/autoload/tuning.gd").new())
	_tuning.load_all()


func test_every_new_resource_loads() -> void:
	for id: StringName in HEROES:
		assert_str(String(_tuning.hero(id).hero_id)).is_equal(String(id))
	for id: StringName in ENEMIES:
		assert_str(String(_tuning.enemy(id).enemy_id)).is_equal(String(id))
	assert_object(_tuning.garlic).is_not_null()
	assert_object(_tuning.tax_collector).is_not_null()
	assert_object(_tuning.citizens).is_not_null()
	var live: Node = Engine.get_main_loop().root.get_node_or_null("Tuning")
	assert_object(live.get("garlic")).is_not_null()
	assert_object(live.get("tax_collector")).is_not_null()
	assert_object(live.get("citizens")).is_not_null()
	assert_object(live.call("hero", &"vampire")).is_not_null()
	assert_object(live.call("enemy", &"heavy")).is_not_null()


func test_vampire_defaults_match_plan() -> void:
	var v: HeroStats = _tuning.hero(&"vampire")
	assert_float(v.max_hp).is_equal(100.0)
	assert_float(v.move_speed).is_equal(175.0)
	assert_float(v.dash_distance).is_equal(130.0)
	assert_float(v.dash_duration).is_equal(0.18)
	assert_float(v.dash_cooldown).is_equal(1.2)
	# Claw.
	assert_float(v.attack_arc_deg).is_equal(70.0)
	assert_float(v.attack_range).is_equal(44.0)
	assert_float(v.attack_windup).is_equal(0.06)
	assert_float(v.attack_active).is_equal(0.10)
	assert_float(v.attack_damage).is_equal(9.0)
	assert_float(v.attack_interval).is_equal(0.30)
	assert_int(v.punch_max_targets).is_equal(1)
	assert_int(v.claw_bleed_stacks).is_equal(1)
	# Bleed.
	assert_float(v.bleed_dps_per_stack).is_equal(3.0)
	assert_float(v.bleed_duration).is_equal(4.0)
	assert_int(v.bleed_max_stacks).is_equal(3)
	assert_float(v.bleed_tick).is_equal(0.5)
	# Bite.
	assert_float(v.bite_range).is_equal(56.0)
	assert_float(v.bite_damage).is_equal(16.0)
	assert_float(v.bite_heal_fraction).is_equal(0.5)
	# Dash-strike.
	assert_float(v.strike_hold_time).is_equal(0.4)
	assert_float(v.strike_distance).is_equal(160.0)
	assert_float(v.strike_duration).is_equal(0.2)
	assert_float(v.strike_damage).is_equal(14.0)
	assert_int(v.strike_bleed_stacks).is_equal(1)
	assert_float(v.skill_cooldown).is_equal(5.0)
	# Slice 2 lines exist for every hero.
	assert_str(v.bark_line).is_not_empty()
	assert_int(v.poop_quips.size()).is_equal(2)


func test_starters_have_no_vampire_values() -> void:
	for id: StringName in [&"brute", &"gunslinger"]:
		var h: HeroStats = _tuning.hero(id)
		assert_int(h.claw_bleed_stacks).is_equal(0)
		assert_float(h.bite_damage).is_equal(0.0)
		assert_float(h.strike_damage).is_equal(0.0)


func test_shooter_defaults_match_plan() -> void:
	var s: EnemyStats = _tuning.enemy(&"shooter")
	assert_float(s.max_hp).is_equal(30.0)
	assert_float(s.move_speed).is_equal(60.0)
	assert_float(s.keep_min).is_equal(160.0)
	assert_float(s.keep_max).is_equal(240.0)
	assert_float(s.strafe_speed).is_greater(0.0)
	assert_float(s.strafe_speed).is_less(s.move_speed)
	assert_float(s.windup).is_equal(0.5)
	assert_float(s.bullet_speed).is_equal(180.0)
	assert_float(s.bullet_range).is_equal(400.0)
	assert_float(s.damage).is_equal(8.0)
	assert_float(s.attack_interval).is_equal(2.2)


func test_heavy_defaults_match_plan() -> void:
	var h: EnemyStats = _tuning.enemy(&"heavy")
	assert_float(h.max_hp).is_equal(160.0)
	assert_float(h.move_speed).is_equal(45.0)
	assert_float(h.windup).is_equal(0.9)
	assert_float(h.slam_radius).is_equal(60.0)
	assert_float(h.slam_offset).is_equal(30.0)
	assert_float(h.damage).is_equal(22.0)
	assert_float(h.attack_interval).is_equal(2.5)
	assert_bool(h.knockback_immune).is_true()
	assert_float(h.stagger_time).is_equal(1.2)
	# It starts the slam close enough for the slam circle to reach.
	assert_float(h.attack_range).is_less_equal(h.slam_offset + h.slam_radius)


func test_slice1_enemies_are_not_knockback_immune() -> void:
	for id: StringName in [&"walker", &"shielded", &"flyer", &"digger", &"shooter"]:
		assert_bool(_tuning.enemy(id).knockback_immune).is_false()


func test_garlic_defaults_match_plan() -> void:
	var g: GarlicTuning = _tuning.garlic
	assert_float(g.ring_radius).is_equal(72.0)
	assert_float(g.ring_lifesteal_mult).is_equal(0.0)
	assert_float(g.bullet_bleed_block_time).is_equal(3.0)
	assert_float(g.censer_radius).is_equal(96.0)
	assert_float(g.censer_damage_taken_mult).is_equal(1.2)


func test_world_globals_match_plan() -> void:
	var g: GlobalTuning = _tuning.globals
	assert_float(g.dash_bullet_mult).is_equal(0.5)
	assert_float(g.leash_radius).is_equal(900.0)
	assert_float(g.leash_return_speed_mult).is_equal(1.5)
	assert_float(g.patrol_speed_mult).is_equal(0.7)
	assert_float(g.sim_radius).is_equal(1600.0)
	assert_float(g.link_wake_fraction).is_equal(0.5)


func test_tax_collector_defaults_match_plan() -> void:
	var t: TaxCollectorStats = _tuning.tax_collector
	assert_str(String(t.enemy_id)).is_equal("tax_collector")
	assert_float(t.max_hp).is_equal(900.0)
	assert_float(t.move_speed).is_equal(55.0)
	assert_float(t.phase2_at).is_equal(0.66)
	assert_float(t.phase3_at).is_equal(0.33)
	assert_float(t.phase3_speed_mult).is_equal(1.2)
	assert_float(t.shield_arc_deg).is_equal(120.0)
	assert_float(t.shield_absorb).is_equal(0.6)
	assert_float(t.shield_break_time).is_equal(6.0)
	assert_float(t.slam_radius).is_equal(70.0)
	assert_float(t.slam_telegraph).is_equal(0.8)
	assert_float(t.slam_damage).is_equal(24.0)
	assert_int(t.stamp_count).is_equal(3)
	assert_float(t.stamp_radius).is_equal(55.0)
	assert_float(t.stamp_telegraph).is_equal(0.6)
	assert_float(t.stamp_damage).is_equal(16.0)
	assert_float(t.stamp_weak_time).is_equal(3.0)
	assert_int(t.coin_count).is_equal(7)
	assert_float(t.coin_spread_deg).is_equal(70.0)
	assert_float(t.coin_speed).is_equal(220.0)
	assert_float(t.coin_damage).is_equal(8.0)
	assert_float(t.weak_time).is_equal(2.0)
	assert_float(t.weak_damage_mult).is_equal(1.5)
	assert_float(t.suction_telegraph).is_equal(0.6)
	assert_float(t.suction_radius).is_equal(300.0)
	assert_float(t.suction_speed).is_equal(90.0)
	assert_float(t.suction_time).is_equal(2.5)
	assert_int(t.patch_tiles).is_equal(2)
	assert_float(t.patch_dps).is_equal(10.0)
	assert_float(t.patch_max_fraction).is_equal(0.4)


func test_matchup_table_has_every_hero_against_every_enemy() -> void:
	var m: MatchupTable = _tuning.matchups
	for hero: StringName in HEROES:
		for enemy: StringName in ENEMIES:
			var k: String = MatchupTable.key(hero, enemy)
			assert_bool(m.dealt.has(k)).override_failure_message("no dealt row " + k).is_true()
			assert_bool(m.taken.has(k)).override_failure_message("no taken row " + k).is_true()


func test_matchup_values_match_plan() -> void:
	var m: MatchupTable = _tuning.matchups
	for k: String in PLAN_MATCHUPS:
		var parts: PackedStringArray = k.split("/")
		var want: Array = PLAN_MATCHUPS[k]
		assert_float(m.get_dealt(StringName(parts[0]), StringName(parts[1]))) \
				.override_failure_message("dealt " + k).is_equal(float(want[0]))
		assert_float(m.get_taken(StringName(parts[0]), StringName(parts[1]))) \
				.override_failure_message("taken " + k).is_equal(float(want[1]))
	assert_int(m.dealt.size()).is_equal(PLAN_MATCHUPS.size())
	assert_int(m.taken.size()).is_equal(PLAN_MATCHUPS.size())


func test_bleed_multiplier_is_one_and_a_half_on_the_heavy_only() -> void:
	var m: MatchupTable = _tuning.matchups
	assert_float(m.get_bleed(&"vampire", &"heavy")).is_equal(1.5)
	for enemy: StringName in ENEMIES:
		if enemy != &"heavy":
			assert_float(m.get_bleed(&"vampire", enemy)).is_equal(1.0)
	m.set_bleed(&"vampire", &"walker", 2.0)
	assert_float(m.get_bleed(&"vampire", &"walker")).is_equal(2.0)


func test_bosses_and_the_runner_have_no_rows() -> void:
	var m: MatchupTable = _tuning.matchups
	for hero: StringName in HEROES:
		assert_float(m.get_dealt(hero, &"tax_collector")).is_equal(1.0)
		assert_float(m.get_taken(hero, &"tax_collector")).is_equal(1.0)


func test_edits_to_new_resources_do_not_leak_between_loads() -> void:
	_tuning.hero(&"vampire").bite_damage = 99.0
	_tuning.garlic.censer_damage_taken_mult = 3.0
	_tuning.tax_collector.max_hp = 1.0
	_tuning.citizens.scatter_speed = 1.0
	_tuning.matchups.set_bleed(&"vampire", &"heavy", 9.0)
	var other: Node = auto_free(load("res://src/autoload/tuning.gd").new())
	other.load_all()
	assert_float(other.hero(&"vampire").bite_damage).is_equal(16.0)
	assert_float(other.garlic.censer_damage_taken_mult).is_equal(1.2)
	assert_float(other.tax_collector.max_hp).is_equal(900.0)
	assert_float(other.citizens.scatter_speed).is_equal(140.0)
	assert_float(other.matchups.get_bleed(&"vampire", &"heavy")).is_equal(1.5)
	_tuning.load_all()
	assert_float(_tuning.hero(&"vampire").bite_damage).is_equal(16.0)


func test_carriage_styles_load_and_only_change_the_look() -> void:
	var camp: CarriageStyle = load("res://src/data/carriage_style_camp.tres") as CarriageStyle
	var citadel: CarriageStyle = load("res://src/data/carriage_style_citadel.tres") as CarriageStyle
	assert_str(String(camp.style_id)).is_equal("camp")
	assert_str(String(citadel.style_id)).is_equal("citadel")
	assert_bool(camp.body_color == citadel.body_color).is_false()
	# Cosmetic only: every exported field is an id, a name or a colour.
	for p: Dictionary in camp.get_property_list():
		if p["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
			assert_bool(p["type"] in [TYPE_STRING_NAME, TYPE_STRING, TYPE_COLOR]) \
					.override_failure_message("non-cosmetic field " + str(p["name"])).is_true()
