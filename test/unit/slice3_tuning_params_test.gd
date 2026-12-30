extends GdUnitTestSuite
## Slice 3 chunk 2 (plan section 4.15), pure parts: the panel's Vampire
## values (every section 4.2 value of vampire_stats.tres and her matchups,
## the bleed multiplier included) read and write the live resources and
## appear in Print values.

var _tuning: Node


func before_test() -> void:
	_tuning = auto_free(load("res://src/autoload/tuning.gd").new())
	_tuning.load_all()


func _m() -> MatchupTable:
	return _tuning.matchups as MatchupTable


func _h() -> Dictionary:
	return _tuning.heroes as Dictionary


func _read(key: String) -> float:
	return TuningParams.read(TuningParams.find(key), _tuning.globals, _m(), _h())


func _write(key: String, value: float) -> void:
	TuningParams.write(TuningParams.find(key), _tuning.globals, _m(), value, _h())


func test_every_section_4_2_value_has_a_slider() -> void:
	for field: String in ["move_speed", "dash_distance", "dash_duration", "dash_cooldown",
			"attack_damage", "attack_interval", "attack_range", "attack_arc_deg",
			"attack_windup", "attack_active", "punch_max_targets", "claw_bleed_stacks",
			"bleed_dps_per_stack", "bleed_duration", "bleed_max_stacks", "bleed_tick",
			"skill_cooldown", "bite_range", "bite_damage", "bite_heal_fraction",
			"strike_hold_time", "strike_distance", "strike_duration", "strike_damage",
			"strike_bleed_stacks"]:
		var p: TuningParam = TuningParams.find("vampire/" + field)
		assert_object(p).override_failure_message(field).is_not_null()
		assert_str(p.hero_id).is_equal("vampire")
		assert_str(p.group).is_equal("Vampire")


func test_every_vampire_matchup_and_the_bleed_row_have_a_slider() -> void:
	for side: String in ["dealt", "taken"]:
		for enemy: String in ["walker", "shielded", "flyer", "digger", "shooter", "heavy"]:
			assert_object(TuningParams.find("%s/vampire/%s" % [side, enemy])).is_not_null()
	var bleed: TuningParam = TuningParams.find("bleed/vampire/heavy")
	assert_str(bleed.matchup_side).is_equal("bleed")
	assert_bool(bleed.is_matchup()).is_true()


func test_slider_values_match_the_shipped_defaults() -> void:
	assert_float(_read("vampire/bite_heal_fraction")).is_equal(0.5)
	assert_float(_read("vampire/strike_hold_time")).is_equal(0.4)
	assert_float(_read("vampire/bleed_tick")).is_equal(0.5)
	assert_float(_read("taken/vampire/shooter")).is_equal(1.2)
	assert_float(_read("dealt/vampire/flyer")).is_equal(1.15)
	assert_float(_read("bleed/vampire/heavy")).is_equal(1.5)


func test_writes_go_to_the_live_resources() -> void:
	_write("vampire/bite_damage", 20.0)
	assert_float((_h()[&"vampire"] as HeroStats).bite_damage).is_equal(20.0)
	_write("vampire/bleed_max_stacks", 4.4)
	assert_int((_h()[&"vampire"] as HeroStats).bleed_max_stacks).is_equal(4)
	_write("bleed/vampire/heavy", 2.0)
	assert_float(_m().get_bleed(&"vampire", &"heavy")).is_equal(2.0)
	_write("dealt/vampire/heavy", 1.1)
	assert_float(_m().get_dealt(&"vampire", &"heavy")).is_equal_approx(1.1, 0.0001)


func test_slice1_and_slice2_keys_are_unchanged_and_come_first() -> void:
	var keys: Array[String] = TuningParams.keys()
	var earlier: int = TuningParams.slice1().size() + TuningParams.slice2().size()
	# Slice 4 values come after the Slice 3 ones (plan section 4.11),
	# and the Slice 4.5, 5 and 5.5 ones after those.
	assert_int(keys.size()).is_equal(earlier + TuningParams.slice3().size()
		+ TuningParams.slice4().size() + TuningParams.slice4_5().size()
		+ TuningParams.slice5().size() + TuningParams.slice5_5().size())
	assert_str(keys[earlier]).is_equal("vampire/move_speed")


func test_print_values_has_a_vampire_block_and_the_bleed_table() -> void:
	var text: String = TuningParams.print_text(_tuning.globals, _m(), _h())
	assert_str(text).contains("[vampire_stats.tres]")
	assert_str(text).contains("bite_heal_fraction = 0.5")
	assert_str(text).contains("bleed = {")
	assert_str(text).contains("\"vampire/heavy\": 1.5")
	assert_str(text).contains("\"vampire/shooter\": 1.2")


# --- chunk 3: the Shooter (section 4.3) ---

func _x() -> Dictionary:
	return TuningParams.extra_from(_tuning)


func test_every_section_4_3_value_has_a_slider() -> void:
	for field: String in ["max_hp", "move_speed", "keep_min", "keep_max", "strafe_speed",
			"windup", "damage", "attack_interval", "bullet_speed", "bullet_range"]:
		var p: TuningParam = TuningParams.find("shooter/" + field)
		assert_object(p).override_failure_message(field).is_not_null()
		assert_str(p.source).is_equal("enemy")
		assert_str(p.enemy_id).is_equal("shooter")
		assert_str(p.group).is_equal("Shooter")
	var mult: TuningParam = TuningParams.find("dash_bullet_mult")
	assert_bool(mult.is_global()).is_true()
	for side: String in ["dealt", "taken"]:
		for hero: String in ["brute", "gunslinger"]:
			var m: TuningParam = TuningParams.find("%s/%s/shooter" % [side, hero])
			assert_object(m).is_not_null()
			assert_str(m.group).is_equal("Shooter matchups")


func test_shooter_sliders_read_and_write_the_live_stats() -> void:
	var p: TuningParam = TuningParams.find("shooter/keep_max")
	assert_float(TuningParams.read(p, _tuning.globals, _m(), _h(), _x())).is_equal(240.0)
	TuningParams.write(p, _tuning.globals, _m(), 300.0, _h(), _x())
	assert_float((_tuning.enemies[&"shooter"] as EnemyStats).keep_max).is_equal(300.0)
	assert_float(_read("dash_bullet_mult")).is_equal(0.5)
	_write("dash_bullet_mult", 0.3)
	assert_float(_tuning.globals.dash_bullet_mult).is_equal_approx(0.3, 0.0001)
	assert_float(_read("taken/brute/shooter")).is_equal(1.2)
	assert_float(_read("dealt/gunslinger/shooter")).is_equal(1.15)


func test_print_values_has_a_shooter_block() -> void:
	var text: String = TuningParams.print_text(_tuning.globals, _m(), _h(), _x())
	assert_str(text).contains("[shooter_stats.tres]\nmax_hp = 30.0")
	assert_str(text).contains("bullet_range = 400.0")
	assert_str(text).contains("dash_bullet_mult = 0.5")
	assert_str(text).contains("\"brute/shooter\": 1.2")


# --- chunk 4: the Heavy (section 4.4) ---

func test_every_section_4_4_value_has_a_slider() -> void:
	for field: String in ["max_hp", "move_speed", "attack_range", "windup", "damage",
			"attack_interval", "slam_radius", "slam_offset", "stagger_time"]:
		var p: TuningParam = TuningParams.find("heavy/" + field)
		assert_object(p).override_failure_message(field).is_not_null()
		assert_str(p.source).is_equal("enemy")
		assert_str(p.enemy_id).is_equal("heavy")
		assert_str(p.group).is_equal("Heavy")
	for side: String in ["dealt", "taken"]:
		for hero: String in ["brute", "gunslinger"]:
			var m: TuningParam = TuningParams.find("%s/%s/heavy" % [side, hero])
			assert_object(m).is_not_null()
			assert_str(m.group).is_equal("Heavy matchups")


func test_heavy_sliders_read_and_write_the_live_stats() -> void:
	var p: TuningParam = TuningParams.find("heavy/stagger_time")
	assert_float(TuningParams.read(p, _tuning.globals, _m(), _h(), _x())).is_equal(1.2)
	TuningParams.write(p, _tuning.globals, _m(), 2.0, _h(), _x())
	assert_float((_tuning.enemies[&"heavy"] as EnemyStats).stagger_time).is_equal(2.0)
	assert_float(_read("taken/brute/heavy")).is_equal(0.85)
	assert_float(_read("dealt/gunslinger/heavy")).is_equal(0.8)
	assert_float(_read("taken/gunslinger/heavy")).is_equal(1.2)


func test_print_values_has_a_heavy_block() -> void:
	var text: String = TuningParams.print_text(_tuning.globals, _m(), _h(), _x())
	assert_str(text).contains("[heavy_stats.tres]\nmax_hp = 160.0")
	assert_str(text).contains("slam_radius = 60.0")
	assert_str(text).contains("stagger_time = 1.2")
	assert_str(text).contains("\"gunslinger/heavy\": 0.8")


# --- chunk 5: garlic (section 4.5) ---

func test_every_section_4_5_value_has_a_slider() -> void:
	for field: String in ["ring_radius", "ring_lifesteal_mult", "bullet_bleed_block_time",
			"censer_radius", "censer_damage_taken_mult"]:
		var p: TuningParam = TuningParams.find("garlic/" + field)
		assert_object(p).override_failure_message(field).is_not_null()
		assert_str(p.source).is_equal("garlic")
		assert_str(p.group).is_equal("Garlic")


func test_garlic_sliders_read_and_write_the_live_tuning() -> void:
	var p: TuningParam = TuningParams.find("garlic/censer_damage_taken_mult")
	assert_float(TuningParams.read(p, _tuning.globals, _m(), _h(), _x())).is_equal(1.2)
	TuningParams.write(p, _tuning.globals, _m(), 1.15, _h(), _x())
	assert_float((_tuning.garlic as GarlicTuning).censer_damage_taken_mult) \
		.is_equal_approx(1.15, 0.0001)
	var ring: TuningParam = TuningParams.find("garlic/ring_radius")
	assert_float(TuningParams.read(ring, _tuning.globals, _m(), _h(), _x())).is_equal(72.0)


func test_print_values_has_a_garlic_block() -> void:
	var text: String = TuningParams.print_text(_tuning.globals, _m(), _h(), _x())
	assert_str(text).contains("[garlic_tuning.tres]\nring_radius = 72.0")
	assert_str(text).contains("bullet_bleed_block_time = 3.0")
	assert_str(text).contains("censer_damage_taken_mult = 1.2")


# --- chunk 6: patrols, leash and sleep (section 4.6) ---

func test_patrol_leash_and_sleep_values_have_sliders() -> void:
	for field: String in ["patrol_speed_mult", "leash_radius", "leash_return_speed_mult",
			"sim_radius"]:
		var p: TuningParam = TuningParams.find(field)
		assert_object(p).override_failure_message(field).is_not_null()
		assert_bool(p.is_global()).is_true()
		assert_str(p.group).is_equal("Patrols, leash and sleep")


func test_patrol_slider_values_match_the_shipped_defaults_and_write_live() -> void:
	assert_float(_read("patrol_speed_mult")).is_equal_approx(0.7, 0.0001)
	assert_float(_read("leash_radius")).is_equal(900.0)
	assert_float(_read("leash_return_speed_mult")).is_equal(1.5)
	assert_float(_read("sim_radius")).is_equal(1600.0)
	_write("leash_radius", 1200.0)
	assert_float((_tuning.globals as GlobalTuning).leash_radius).is_equal(1200.0)


func test_patrol_values_print_in_the_global_block() -> void:
	var text: String = TuningParams.print_text(_tuning.globals, _m(), _h())
	var global_block: String = text.split("[vampire_stats.tres]")[0]
	for field: String in ["patrol_speed_mult", "leash_radius", "leash_return_speed_mult",
			"sim_radius"]:
		assert_str(global_block).contains(field + " = ")


# --- chunk 9: citizens (section 4.9) ---

func test_every_section_4_9_citizen_value_has_a_slider() -> void:
	for field: String in ["wander_speed", "pause_min", "pause_max", "scatter_radius",
			"scatter_speed", "calm_time", "ambient_radius", "ambient_interval",
			"ambient_line_time", "catch_eel", "catch_roach", "catch_trout", "catch_count",
			"catch_wait", "net_min", "net_max", "dig_scoops", "dig_brass", "dig_nothing"]:
		var p: TuningParam = TuningParams.find("citizens/" + field)
		assert_object(p).override_failure_message(field).is_not_null()
		assert_str(p.source).is_equal("citizens")
		assert_str(p.group).is_equal("Citizens")


func test_citizen_sliders_read_and_write_the_live_tuning() -> void:
	var p: TuningParam = TuningParams.find("citizens/scatter_radius")
	assert_float(TuningParams.read(p, _tuning.globals, _m(), _h(), _x())).is_equal(200.0)
	TuningParams.write(p, _tuning.globals, _m(), 250.0, _h(), _x())
	assert_float((_tuning.citizens as CitizenTuning).scatter_radius).is_equal(250.0)
	var speed: TuningParam = TuningParams.find("citizens/scatter_speed")
	assert_float(TuningParams.read(speed, _tuning.globals, _m(), _h(), _x())).is_equal(140.0)


func test_print_values_has_a_citizen_block() -> void:
	var text: String = TuningParams.print_text(_tuning.globals, _m(), _h(), _x())
	assert_str(text).contains("[citizen_tuning.tres]\nwander_speed = 50.0")
	assert_str(text).contains("scatter_speed = 140.0")
	assert_str(text).contains("ambient_interval = 20.0")


# --- chunk 10: shortcut ride times (section 4.9) ---

func test_shortcut_ride_times_have_sliders() -> void:
	for field: String in ["funicular_ride_time", "lift_ride_time"]:
		var p: TuningParam = TuningParams.find(field)
		assert_object(p).override_failure_message(field).is_not_null()
		assert_bool(p.is_global()).is_true()
		assert_str(p.group).is_equal("Shortcuts")


func test_ride_time_sliders_match_the_defaults_and_write_live() -> void:
	assert_float(_read("funicular_ride_time")).is_equal(8.0)
	assert_float(_read("lift_ride_time")).is_equal(3.0)
	_write("lift_ride_time", 2.0)
	assert_float((_tuning.globals as GlobalTuning).lift_ride_time).is_equal(2.0)


func test_ride_times_print_in_the_global_block() -> void:
	var text: String = TuningParams.print_text(_tuning.globals, _m(), _h())
	var global_block: String = text.split("[vampire_stats.tres]")[0]
	assert_str(global_block).contains("funicular_ride_time = 8.0")
	assert_str(global_block).contains("lift_ride_time = 3.0")


# --- chunk 13: the Tax Collector (section 4.11) ---

const BOSS_FIELDS: Array[String] = ["max_hp", "move_speed", "phase2_at", "phase3_at",
	"phase3_speed_mult", "action_gap", "shield_arc_deg", "shield_absorb",
	"shield_break_time", "slam_radius", "slam_telegraph", "slam_damage", "stamp_count",
	"stamp_radius", "stamp_telegraph", "stamp_damage", "stamp_weak_time", "coin_count",
	"coin_spread_deg", "coin_speed", "coin_damage", "coin_telegraph", "coin_range",
	"weak_time", "weak_damage_mult",
	"suction_telegraph", "suction_radius", "suction_speed", "suction_time", "patch_tiles",
	"patch_dps", "patch_max_fraction"]


func test_every_tax_collector_value_has_a_slider() -> void:
	for field: String in BOSS_FIELDS:
		var p: TuningParam = TuningParams.find("tax_collector/" + field)
		assert_object(p).override_failure_message(field).is_not_null()
		assert_str(p.source).is_equal("tax_collector")
		assert_str(p.group).is_equal("Tax Collector")
	# Every exported number of the resource is covered.
	for prop: Dictionary in TaxCollectorStats.new().get_property_list():
		if int(prop.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE == 0:
			continue
		if int(prop.type) in [TYPE_INT, TYPE_FLOAT]:
			assert_bool(BOSS_FIELDS.has(String(prop.name))) \
				.override_failure_message(String(prop.name)).is_true()


func test_tax_collector_sliders_read_and_write_the_live_resource() -> void:
	var p: TuningParam = TuningParams.find("tax_collector/slam_damage")
	assert_float(TuningParams.read(p, _tuning.globals, _m(), _h(), _x())).is_equal(24.0)
	TuningParams.write(p, _tuning.globals, _m(), 30.0, _h(), _x())
	assert_float((_tuning.tax_collector as TaxCollectorStats).slam_damage).is_equal(30.0)
	var count: TuningParam = TuningParams.find("tax_collector/coin_count")
	assert_bool(count.is_int).is_true()
	TuningParams.write(count, _tuning.globals, _m(), 9.4, _h(), _x())
	assert_int((_tuning.tax_collector as TaxCollectorStats).coin_count).is_equal(9)


func test_print_values_has_a_tax_collector_block() -> void:
	var text: String = TuningParams.print_text(_tuning.globals, _m(), _h(), _x())
	assert_str(text).contains("[tax_collector_stats.tres]")
	assert_str(text).contains("weak_damage_mult = 1.5")
	assert_str(text).contains("patch_max_fraction = 0.4")


# --- chunk 17: linked wake (section 2, section 4.6) ---

func test_link_wake_fraction_has_a_slider_in_the_patrols_heading() -> void:
	var p: TuningParam = TuningParams.find("link_wake_fraction")
	assert_object(p).is_not_null()
	assert_bool(p.is_global()).is_true()
	assert_str(p.group).is_equal("Patrols, leash and sleep")
	assert_float(_read("link_wake_fraction")).is_equal(0.5)
	var text: String = TuningParams.print_text(_tuning.globals, _m(), _h())
	assert_str(text.split("[vampire_stats.tres]")[0]).contains("link_wake_fraction = 0.5")
	_write("link_wake_fraction", 0.25)
	assert_float((_tuning.globals as GlobalTuning).link_wake_fraction).is_equal(0.25)


func test_the_citadel_time_limits_have_sliders() -> void:
	for id: String in ["citadel_wharf_c1", "citadel_outer_ward_c1"]:
		var p: TuningParam = TuningParams.find("challenge/%s/seconds" % id)
		assert_object(p).override_failure_message(id).is_not_null()
		assert_str(p.group).is_equal("Citadel Audit Notices")
	var tide: TuningParam = TuningParams.find("challenge/citadel_wharf_c1/seconds")
	assert_float(TuningParams.read(tide, _tuning.globals, _m(), _h(), _x())).is_equal(60.0)
	TuningParams.write(tide, _tuning.globals, _m(), 45.0, _h(), _x())
	assert_float((_tuning.challenges[&"citadel_wharf_c1"] as ChallengeDef).seconds).is_equal(45.0)
	var bell: TuningParam = TuningParams.find("challenge/citadel_outer_ward_c1/seconds")
	assert_float(TuningParams.read(bell, _tuning.globals, _m(), _h(), _x())).is_equal(150.0)


func test_the_citadels_four_audit_notices_load() -> void:
	var ids: Array = []
	for def: ChallengeDef in _tuning.challenges.values():
		if def.region_id == &"citadel":
			ids.append(def.challenge_id)
			assert_str(String(def.cluster_name)).ends_with("_c1")
	assert_array(ids).contains_exactly_in_any_order([&"citadel_wharf_c1",
		&"citadel_garrison_c1", &"citadel_gilded_c1", &"citadel_outer_ward_c1"])
