class_name TuningParams
extends RefCounted
## The values the F1 tuning panel exposes (plan section 4.6) and how to read,
## write and print them. Pure: callers pass the live [GlobalTuning],
## [MatchupTable] and hero stats (id -> [HeroStats]) from the Tuning autoload,
## so a reload of the tuning data never leaves the panel writing into stale
## copies.
##
## Matchup keys look like "dealt/brute/walker" and "taken/gunslinger/flyer".
##
## Slice 2 (plan section 4.9) adds the basic attack values, every
## [LootTuning] and [RunnerStats] value and the challenge time limit. Those
## live in resources outside the three above: callers pass them in
## [code]extra[/code], a Dictionary with "loot" ([LootTuning]), "runner"
## ([RunnerStats]) and "challenges" (challenge id -> [ChallengeDef]), as
## [method extra_from] builds it. Slice 2 keys look like "loot/cap",
## "runner/flee_speed", "challenge/test_field_c4/seconds" and
## "brute/punch_max_targets".

const HERO_IDS: Array[String] = ["brute", "gunslinger"]
const ENEMY_IDS: Array[String] = ["walker", "shielded", "flyer", "digger"]
const MATCHUP_SIDES: Array[String] = ["dealt", "taken"]
## Heroes with a block in "Print values" (Slice 3 adds the Vampire).
const PRINT_HERO_IDS: Array[String] = ["brute", "gunslinger", "vampire"]
## Enemies with a block in "Print values" (Slice 3 adds the Shooter and the
## Heavy).
const PRINT_ENEMY_IDS: Array[String] = ["shooter", "heavy"]
## Matchup tables in "Print values": the Slice 1 sides plus the bleed table.
const PRINT_MATCHUP_SIDES: Array[String] = ["dealt", "taken", "bleed"]
## Enemies the Vampire has matchup rows against (Slice 3 section 4.2).
const VAMPIRE_ENEMY_IDS: Array[String] = ["walker", "shielded", "flyer", "digger",
	"shooter", "heavy"]
## Matchup slider range. The design band is about 15 to 25 % either way, so
## 0.5 to 1.5 leaves plenty of room to experiment.
const MATCHUP_MIN: float = 0.5
const MATCHUP_MAX: float = 1.5
const MATCHUP_STEP: float = 0.05
## What each Gunsmith move costs (Slice 4.5 plan section 4.2), in catalog
## order, and the top of each resource's slider.
const MOVE_COSTS: Dictionary = {
	"gs_ricochet_2": ["cores", "brass_scrap", "coins"],
	"gs_ricochet_3": ["cores", "brass_scrap", "coins"],
	"gs_heavy_rounds": ["cores", "brass_scrap", "coins"],
	"gs_wide_volley": ["cores", "wax_seal", "coins"],
	"gs_flare_round": ["cores", "brass_scrap", "coins"],
}
const MOVE_COST_MAX: Dictionary = {
	"cores": 20.0, "brass_scrap": 50.0, "wax_seal": 10.0, "coins": 500.0,
}


## The Slice 2 extras Dictionary from the live tuning data (the Tuning
## autoload or a test's own instance).
static func extra_from(tuning: Object) -> Dictionary:
	return {
		"loot": tuning.get(&"loot"),
		"runner": tuning.get(&"runner"),
		"challenges": tuning.get(&"challenges"),
		"enemies": tuning.get(&"enemies"),
		"garlic": tuning.get(&"garlic"),
		"citizens": tuning.get(&"citizens"),
		"tax_collector": tuning.get(&"tax_collector"),
		"day_night": tuning.get(&"day_night"),
		"flare": tuning.get(&"flare"),
		"quest_minigames": tuning.get(&"quest_minigames"),
		"ame1": tuning.get(&"ame1"),
		"brassbottom": tuning.get(&"brassbottom"),
		"economy": tuning.get(&"economy"),
		"art": tuning.get(&"art"),
		"guide": tuning.get(&"guide"),
		"upgrades": tuning.get(&"upgrades"),
	}


## Every panel value: the Slice 1 values ([method slice1]), then the Slice 2
## values ([method slice2]), then the Slice 3 values ([method slice3]), then
## the Slice 4 values ([method slice4]), then the Slice 4.5 values
## ([method slice4_5]), then the Slice 5 values ([method slice5]),
## then the Slice 5.5 values ([method slice5_5]).
static func all() -> Array[TuningParam]:
	var out: Array[TuningParam] = slice1()
	out.append_array(slice2())
	out.append_array(slice3())
	out.append_array(slice4())
	out.append_array(slice4_5())
	out.append_array(slice5())
	out.append_array(slice5_5())
	return out


## The Slice 5.5 values (plan section 4.7): every value of guide_tuning.tres,
## keys "guide/<field>".
static func slice5_5() -> Array[TuningParam]:
	var out: Array[TuningParam] = []
	for row: Array in [
			["trail_length", 100.0, 2000.0, 50.0],
			["trail_time", 0.5, 15.0, 0.5],
			["step_text_time", 0.5, 15.0, 0.5],
			["near_distance", 0.0, 600.0, 10.0],
			["carriage_hint_distance", 0.0, 10000.0, 100.0]]:
		out.append(TuningParam.of("guide", row[0] as String, row[1] as float,
			row[2] as float, row[3] as float).in_group("Guide"))
	return out


## The Slice 5 values (plan section 4.9): every value of art_tuning.tres, keys
## "art/<field>".
static func slice5() -> Array[TuningParam]:
	var out: Array[TuningParam] = []
	for row: Array in [
			["bullet_lift", 0.0, 100.0, 1.0],
			["shoot_pose_time", 0.0, 1.0, 0.01],
			["behind_alpha", 0.0, 1.0, 0.05],
			["shield_arc_radius", 10.0, 60.0, 1.0],
			["effect_shape_alpha", 0.0, 1.0, 0.05]]:
		out.append(TuningParam.of("art", row[0] as String, row[1] as float,
			row[2] as float, row[3] as float).in_group("Art"))
	return out


## The Slice 4.5 values (plan section 4.8) under one heading: every value of
## economy_tuning.tres, keys "economy/<field>", then the moves' costs
## ([method move_costs]).
static func slice4_5() -> Array[TuningParam]:
	var out: Array[TuningParam] = []
	for row: Array in [
			["coin_none_chance", 0.0, 1.0, 0.01, false],
			["coin_small_min", 0.0, 100.0, 1.0, true],
			["coin_small_max", 0.0, 100.0, 1.0, true],
			["coin_medium_min", 0.0, 100.0, 1.0, true],
			["coin_medium_max", 0.0, 100.0, 1.0, true],
			["coin_large_min", 0.0, 100.0, 1.0, true],
			["coin_large_max", 0.0, 100.0, 1.0, true],
			["purse_base", 0.0, 5000.0, 10.0, true],
			["purse_step", 0.0, 1000.0, 10.0, true],
			["purse_price", 0.0, 500.0, 1.0, true],
			["stall_2_price", 0.0, 500.0, 1.0, true],
			["stall_3_price", 0.0, 500.0, 1.0, true],
			["campfire_2_price", 0.0, 500.0, 1.0, true],
			["campfire_3_price", 0.0, 500.0, 1.0, true],
			["embers_radius", 0.0, 600.0, 5.0, false],
			["embers_heal", 0.0, 1.0, 0.01, false],
			["embers_time", 0.0, 60.0, 0.5, false],
			["certificate_price", 0.0, 500.0, 1.0, true],
			["certificate_share", 0.0, 1.0, 0.01, false],
			["tonic_price", 0.0, 500.0, 1.0, true],
			["tonic_heal", 0.0, 1.0, 0.01, false],
			["tonic_max", 1.0, 3.0, 1.0, true],
			["tonic_gap", 0.0, 10.0, 0.1, false],
			["pot_price", 0.0, 500.0, 1.0, true],
			["soup_price", 0.0, 500.0, 1.0, true],
			["soup_share", 0.0, 1.0, 0.01, false],
			["candle_price", 0.0, 500.0, 1.0, true],
			["candle_radius", 0.0, 1000.0, 10.0, false],
			["salts_price", 0.0, 500.0, 1.0, true],
			["salts_heal", 0.01, 1.0, 0.01, false],
			["salts_safety", 0.0, 10.0, 0.1, false],
			["eels_price", 0.0, 500.0, 1.0, true],
			["eels_heal", 0.0, 1.0, 0.01, false],
			["eel_licence_price", 0.0, 500.0, 1.0, true],
			["eel_stage_points", 1.0, 50.0, 1.0, true],
			["eel_rest_points", 0.0, 50.0, 1.0, true],
			["eel_bought_points", 0.0, 50.0, 1.0, true],
			["eel_licence_points", 0.0, 50.0, 1.0, true],
			["eel_min_rests", 1.0, 20.0, 1.0, true],
			["mud_iou_price", 0.0, 500.0, 1.0, true],
			["mud_stage_points", 1.0, 50.0, 1.0, true],
			["mud_rest_points", 0.0, 50.0, 1.0, true],
			["mud_glint_points", 0.0, 50.0, 1.0, true],
			["mud_iou_points", 0.0, 50.0, 1.0, true],
			["mud_job_points", 0.0, 50.0, 1.0, true],
			["mud_min_rests", 1.0, 20.0, 1.0, true],
			["gag_eel_price", 0.0, 500.0, 1.0, true],
			["gag_hat_price", 0.0, 500.0, 1.0, true],
			["gag_shoe_price", 0.0, 500.0, 1.0, true],
			["gag_dent_price", 0.0, 500.0, 1.0, true],
			["gag_stamp_price", 0.0, 500.0, 1.0, true],
			["gag_wig_price", 0.0, 500.0, 1.0, true],
			["build_1_price", 0.0, 500.0, 1.0, true],
			["build_2_price", 0.0, 500.0, 1.0, true],
			["pond_heal_1", 0.0, 1.0, 0.01, false],
			["pond_heal_2", 0.0, 1.0, 0.01, false],
			["stage_swap_mult_1", 0.1, 1.0, 0.05, false],
			["stage_swap_mult_2", 0.1, 1.0, 0.05, false],
			["stone_safety_1", 0.0, 10.0, 0.1, false],
			["stone_safety_2", 0.0, 10.0, 0.1, false]]:
		out.append(TuningParam.of("economy", row[0] as String, row[1] as float,
			row[2] as float, row[3] as float, row[4] as bool).in_group("Economy"))
	out.append_array(move_costs())
	return out


## What every Gunsmith move costs (section 4.2, in upgrade_catalog.tres),
## keys "upgrade/<move id>/cost:<wallet id>".
static func move_costs() -> Array[TuningParam]:
	var out: Array[TuningParam] = []
	for id: String in MOVE_COSTS:
		for resource: String in MOVE_COSTS[id]:
			out.append(TuningParam.upgrade_cost(id, resource,
				MOVE_COST_MAX[resource] as float).in_group("Economy"))
	return out


## The Slice 4 values added so far (plan section 4.11): day and night
## (section 4.1, chunk 1: every value of day_night_tuning.tres, keys
## "day_night/<field>"; a tint is three sliders, one per channel, keys
## "day_night/night_tint:r" and so on). Later chunks append theirs.
static func slice4() -> Array[TuningParam]:
	var out: Array[TuningParam] = _slice4_day_night()
	out.append_array(_slice4_flare())
	out.append_array(_slice4_clipboard())
	out.append_array(_slice4_death_and_taxes())
	out.append_array(_slice4_heritage_tour())
	out.append_array(_slice4_light_tax())
	out.append_array(_slice4_en_garde())
	out.append_array(_slice4_skeleton_closet())
	out.append_array(_slice4_5_structurally_unsound())
	return out


## Slice 4.5 chunk 6: *Structurally Unsound* (in quest_minigame_tuning.tres).
static func _slice4_5_structurally_unsound() -> Array[TuningParam]:
	var group: String = "Structurally Unsound"
	var out: Array[TuningParam] = []
	for row: Array in [
			["digger_lose_distance", 50.0, 1500.0, 10.0],
			["shooter_lose_distance", 50.0, 1500.0, 10.0],
			["heavy_lose_distance", 50.0, 1500.0, 10.0],
			["crown_wake_radius", 0.0, 600.0, 10.0],
			["footstep_still_time", 0.0, 5.0, 0.05],
			["crown_arrive_radius", 20.0, 600.0, 5.0],
			["crown_respawn_time", 0.0, 60.0, 0.5],
			["house_respawn_time", 0.0, 60.0, 0.5],
			["post_margin", 0.0, 200.0, 2.0],
			["debris_interval", 0.1, 10.0, 0.1],
			["debris_telegraph", 0.1, 5.0, 0.05],
			["debris_radius", 5.0, 200.0, 1.0],
			["debris_damage", 0.0, 100.0, 1.0],
			["collapse_time", 1.0, 60.0, 0.5]]:
		out.append(TuningParam.of("quest_minigames", row[0] as String, row[1] as float,
			row[2] as float, row[3] as float).in_group(group))
	out.append(TuningParam.of("quest_minigames", "post_bullets", 1.0, 20.0, 1.0, true).in_group(group))
	return out


## Chunk 14: *The Skeleton in the Closet* (section 4.8 quest 9): the
## Brute's carry speed and the Dance stand-in's beat (in
## quest_minigame_tuning.tres, keys "quest_minigames/<field>", waltz_hits a
## whole number). Mortimer's follow speed is under "Heritage Tour".
static func _slice4_skeleton_closet() -> Array[TuningParam]:
	var group: String = "Skeleton in the Closet"
	var out: Array[TuningParam] = []
	for row: Array in [["carry_speed_mult", 0.1, 1.0, 0.05], ["waltz_beat", 0.2, 3.0, 0.05],
			["waltz_window", 0.02, 1.0, 0.01]]:
		out.append(TuningParam.of("quest_minigames", row[0] as String, row[1] as float,
			row[2] as float, row[3] as float).in_group(group))
	out.append(TuningParam.of("quest_minigames", "waltz_hits", 1.0, 32.0, 1.0, true).in_group(group))
	return out


## Chunk 13: *En Garde, En Gaol* (section 4.8 quest 8 and 4.9): the
## applause rates (in quest_minigame_tuning.tres, keys
## "quest_minigames/<field>", chain_min a whole number) and every value of
## brassbottom_stats.tres (keys "brassbottom/<field>").
static func _slice4_en_garde() -> Array[TuningParam]:
	var group: String = "En Garde"
	var out: Array[TuningParam] = []
	for row: Array in [
			["applause_max", 10.0, 500.0, 5.0], ["applause_start", 0.0, 500.0, 1.0],
			["chain_bonus", 0.0, 100.0, 1.0], ["heavy_kill_bonus", 0.0, 100.0, 1.0],
			["no_hit_bonus", 0.0, 100.0, 1.0], ["no_hit_period", 0.0, 60.0, 0.5],
			["kill_bonus", 0.0, 100.0, 1.0], ["drain_delay", 0.0, 30.0, 0.1],
			["drain_rate", 0.0, 50.0, 0.5], ["rose_threshold", 0.0, 500.0, 1.0],
			["rose_interval", 0.0, 60.0, 0.5], ["rose_heal", 0.0, 200.0, 1.0],
			["rose_drop_radius", 0.0, 600.0, 5.0], ["cabbage_threshold", 0.0, 500.0, 1.0]]:
		out.append(TuningParam.of("quest_minigames", row[0] as String, row[1] as float,
			row[2] as float, row[3] as float).in_group(group))
	out.append(TuningParam.of("quest_minigames", "chain_min", 1.0, 10.0, 1.0, true).in_group(group))
	for row: Array in [
			["max_hp", 10.0, 3000.0, 10.0], ["move_speed", 0.0, 300.0, 5.0],
			["chop_telegraph", 0.0, 5.0, 0.05], ["chop_length", 10.0, 400.0, 5.0],
			["chop_damage", 0.0, 100.0, 1.0], ["stuck_time", 0.0, 10.0, 0.1],
			["stuck_damage_taken_mult", 1.0, 5.0, 0.05], ["cleave_arc_deg", 10.0, 360.0, 5.0],
			["cleave_radius", 10.0, 300.0, 5.0], ["cleave_telegraph", 0.0, 5.0, 0.05],
			["cleave_damage", 0.0, 100.0, 1.0], ["stagger_time", 0.0, 10.0, 0.1],
			["salute_time", 0.0, 5.0, 0.05]]:
		out.append(TuningParam.of("brassbottom", row[0] as String, row[1] as float,
			row[2] as float, row[3] as float).in_group(group))
	return out


## Chunk 12: *Light Tax* (section 4.8 quest 7 and 4.9): the Lamp Wardens'
## snuff time and attack radius (in quest_minigame_tuning.tres, keys
## "quest_minigames/<field>"). The prototype flares' cooldown is under
## "Flare Round" (flare/prototype_cooldown).
static func _slice4_light_tax() -> Array[TuningParam]:
	var group: String = "Light Tax"
	var out: Array[TuningParam] = []
	for row: Array in [["warden_snuff_time", 0.0, 10.0, 0.1], ["warden_attack_radius", 0.0, 300.0, 5.0]]:
		out.append(TuningParam.of("quest_minigames", row[0] as String, row[1] as float,
			row[2] as float, row[3] as float).in_group(group))
	return out


## Chunk 11: *The Glorious Heritage Tour* (section 4.8 quest 6): Dossie's
## follow speed and the distance at which she waits (in
## quest_minigame_tuning.tres, keys "quest_minigames/<field>"; Mortimer
## reads the same two in chunk 14).
static func _slice4_heritage_tour() -> Array[TuningParam]:
	var group: String = "Heritage Tour"
	var out: Array[TuningParam] = []
	for row: Array in [["follow_speed", 0.0, 600.0, 5.0], ["follow_wait_distance", 0.0, 1200.0, 10.0]]:
		out.append(TuningParam.of("quest_minigames", row[0] as String, row[1] as float,
			row[2] as float, row[3] as float).in_group(group))
	return out


## Chunk 10: *Death and Taxes* (section 4.8 quest 5 and 4.9): the pending
## rule (in quest_minigame_tuning.tres, keys "quest_minigames/<field>") and
## every value of ame1_stats.tres (keys "ame1/<field>").
static func _slice4_death_and_taxes() -> Array[TuningParam]:
	var group: String = "Death and Taxes"
	var out: Array[TuningParam] = []
	for row: Array in [
			["pending_time", 0.0, 20.0, 0.1], ["pending_stand_hp", 0.0, 1.0, 0.05],
			["coffin_cart_radius", 0.0, 200.0, 2.0], ["ledge_margin", 0.0, 100.0, 1.0]]:
		out.append(TuningParam.of("quest_minigames", row[0] as String, row[1] as float,
			row[2] as float, row[3] as float).in_group(group))
	for row: Array in [
			["max_hp", 10.0, 3000.0, 10.0], ["move_speed", 0.0, 300.0, 5.0],
			["sweep_arc_deg", 10.0, 360.0, 5.0], ["sweep_radius", 10.0, 300.0, 5.0],
			["sweep_telegraph", 0.0, 5.0, 0.05], ["sweep_damage", 0.0, 100.0, 1.0],
			["refile_time", 0.0, 10.0, 0.1], ["guard_interval", 0.0, 60.0, 0.5],
			["file_time", 0.0, 10.0, 0.1], ["file_damage_taken_mult", 1.0, 5.0, 0.05]]:
		out.append(TuningParam.of("ame1", row[0] as String, row[1] as float, row[2] as float,
			row[3] as float).in_group(group))
	out.append(TuningParam.of("ame1", "guard_count", 0.0, 8.0, 1.0, true).in_group(group))
	return out


## Chunk 8: Crackwell's clipboard cycle (section 4.8 quest 3, in
## quest_minigame_tuning.tres): each look down is one slider, keys
## "quest_minigames/clip_down:0" to ":3", and the look up.
static func _slice4_clipboard() -> Array[TuningParam]:
	var group: String = "Off With His Head"
	var out: Array[TuningParam] = []
	for i: int in 4:
		out.append(TuningParam.of("quest_minigames", "clip_down:%d" % i, 0.1, 10.0, 0.1)
			.in_group(group))
	out.append(TuningParam.of("quest_minigames", "clip_up", 0.1, 10.0, 0.1).in_group(group))
	return out


## Chunk 5: the Flare Round (section 4.6: every value of flare_tuning.tres,
## keys "flare/<field>").
static func _slice4_flare() -> Array[TuningParam]:
	var group: String = "Flare Round"
	var out: Array[TuningParam] = []
	for row: Array in [
			["flare_hold", 0.05, 2.0, 0.01], ["speed", 0.0, 1200.0, 10.0],
			["max_range", 0.0, 1000.0, 10.0], ["burst_radius", 0.0, 400.0, 5.0],
			["burst_damage", 0.0, 100.0, 1.0], ["scare_time", 0.0, 10.0, 0.1],
			["cloud_burn_time", 0.0, 30.0, 0.5], ["light_radius", 0.0, 600.0, 5.0],
			["light_time", 0.0, 20.0, 0.5], ["ignite_radius", 0.0, 400.0, 5.0],
			["prototype_cooldown", 0.0, 10.0, 0.1]]:
		out.append(TuningParam.of("flare", row[0] as String, row[1] as float, row[2] as float,
			row[3] as float).in_group(group))
	return out


## Chunk 1: day and night (section 4.1).
static func _slice4_day_night() -> Array[TuningParam]:
	var group: String = "Day and night"
	var out: Array[TuningParam] = []
	for tint: String in ["night_tint", "dark_street_tint", "dark_zone_tint"]:
		for channel: String in ["r", "g", "b"]:
			out.append(TuningParam.of("day_night", "%s:%s" % [tint, channel], 0.0, 1.0, 0.01)
				.in_group(group))
	out.append(TuningParam.of("day_night", "hero_light_radius", 0.0, 600.0, 5.0).in_group(group))
	out.append(TuningParam.of("day_night", "crier_call_radius", 0.0, 1000.0, 10.0).in_group(group))
	return out


## The Slice 3 values added so far (plan section 4.15): the Vampire's kit
## (section 4.2, chunk 2) and her matchups, including the bleed multiplier
## (key "bleed/vampire/heavy"); the Shooter (section 4.3, chunk 3: every
## value of shooter_stats.tres, keys "shooter/<field>", the global
## dash_bullet_mult and the starters' Shooter matchups); the Heavy (section
## 4.4, chunk 4: its values in heavy_stats.tres, keys "heavy/<field>", and
## the starters' Heavy matchups); garlic (section 4.5, chunk 5: every value
## of garlic_tuning.tres, keys "garlic/<field>"); patrols, leash and
## sleep (section 4.6, chunk 6: the global leash_radius,
## leash_return_speed_mult, patrol_speed_mult and sim_radius; chunk 17:
## link_wake_fraction); citizens
## (section 4.9, chunk 9: every value of citizen_tuning.tres, keys
## "citizens/<field>"); shortcut ride times (section 4.9, chunk 10: the
## global funicular_ride_time and lift_ride_time); the Tax Collector
## (section 4.11, chunk 13: every value of tax_collector_stats.tres, keys
## "tax_collector/<field>"); the Citadel's Audit Notice time limits (chunk 17,
## "challenge/citadel_wharf_c1/seconds" and the Outer Ward's). Later chunks
## append theirs.
static func slice3() -> Array[TuningParam]:
	var out: Array[TuningParam] = _slice3_vampire()
	out.append_array(_slice3_shooter())
	out.append_array(_slice3_heavy())
	out.append_array(_slice3_garlic())
	out.append_array(_slice3_patrols())
	out.append_array(_slice3_citizens())
	out.append_array(_slice3_shortcuts())
	out.append_array(_slice3_tax_collector())
	out.append_array(_slice3_audit_notices())
	return out


## Chunk 17: the time limits of the Citadel's two TIME_LIMIT Audit Notices
## (area doc section 5), like the Test Field's in Slice 2.
static func _slice3_audit_notices() -> Array[TuningParam]:
	const NOTICES := "Citadel Audit Notices"
	var out: Array[TuningParam] = [
		TuningParam.challenge("citadel_wharf_c1", "seconds", 5.0, 300.0, 1.0),
		TuningParam.challenge("citadel_outer_ward_c1", "seconds", 5.0, 400.0, 1.0),
	]
	for p: TuningParam in out:
		p.in_group(NOTICES)
	return out


## Chunk 13: the Clockwork Tax Collector (section 4.11), every value of
## tax_collector_stats.tres.
static func _slice3_tax_collector() -> Array[TuningParam]:
	const BOSS := "Tax Collector"
	const SRC := "tax_collector"
	var out: Array[TuningParam] = [
		TuningParam.of(SRC, "max_hp", 50.0, 3000.0, 10.0),
		TuningParam.of(SRC, "move_speed", 0.0, 200.0, 5.0),
		TuningParam.of(SRC, "phase2_at", 0.0, 1.0, 0.01),
		TuningParam.of(SRC, "phase3_at", 0.0, 1.0, 0.01),
		TuningParam.of(SRC, "phase3_speed_mult", 1.0, 2.0, 0.05),
		TuningParam.of(SRC, "action_gap", 0.0, 5.0, 0.1),
		TuningParam.of(SRC, "shield_arc_deg", 0.0, 360.0, 5.0),
		TuningParam.of(SRC, "shield_absorb", 0.0, 1.0, 0.05),
		TuningParam.of(SRC, "shield_break_time", 0.0, 20.0, 0.5),
		TuningParam.of(SRC, "slam_radius", 10.0, 200.0, 5.0),
		TuningParam.of(SRC, "slam_telegraph", 0.1, 3.0, 0.05),
		TuningParam.of(SRC, "slam_damage", 0.0, 100.0, 1.0),
		TuningParam.of(SRC, "stamp_count", 1.0, 6.0, 1.0, true),
		TuningParam.of(SRC, "stamp_radius", 10.0, 200.0, 5.0),
		TuningParam.of(SRC, "stamp_telegraph", 0.1, 3.0, 0.05),
		TuningParam.of(SRC, "stamp_damage", 0.0, 100.0, 1.0),
		TuningParam.of(SRC, "stamp_weak_time", 0.0, 6.0, 0.1),
		TuningParam.of(SRC, "coin_count", 1.0, 15.0, 1.0, true),
		TuningParam.of(SRC, "coin_spread_deg", 0.0, 180.0, 5.0),
		TuningParam.of(SRC, "coin_speed", 50.0, 600.0, 10.0),
		TuningParam.of(SRC, "coin_damage", 0.0, 40.0, 1.0),
		TuningParam.of(SRC, "coin_telegraph", 0.0, 2.0, 0.05),
		TuningParam.of(SRC, "coin_range", 100.0, 1200.0, 20.0),
		TuningParam.of(SRC, "weak_time", 0.0, 6.0, 0.1),
		TuningParam.of(SRC, "weak_damage_mult", 1.0, 3.0, 0.05),
		TuningParam.of(SRC, "suction_telegraph", 0.1, 3.0, 0.05),
		TuningParam.of(SRC, "suction_radius", 0.0, 600.0, 10.0),
		TuningParam.of(SRC, "suction_speed", 0.0, 300.0, 5.0),
		TuningParam.of(SRC, "suction_time", 0.0, 8.0, 0.1),
		TuningParam.of(SRC, "patch_tiles", 1.0, 5.0, 1.0, true),
		TuningParam.of(SRC, "patch_dps", 0.0, 50.0, 1.0),
		TuningParam.of(SRC, "patch_max_fraction", 0.0, 1.0, 0.05),
	]
	for p: TuningParam in out:
		p.in_group(BOSS)
	return out


## Chunk 10: shortcut ride times (section 4.9), global values.
static func _slice3_shortcuts() -> Array[TuningParam]:
	const SHORTCUTS := "Shortcuts"
	var out: Array[TuningParam] = [
		TuningParam.new("funicular_ride_time", "funicular_ride_time", 0.5, 30.0, 0.5),
		TuningParam.new("lift_ride_time", "lift_ride_time", 0.5, 15.0, 0.5),
	]
	for p: TuningParam in out:
		p.in_group(SHORTCUTS)
	return out


## Chunk 9: citizens (section 4.9), every value of citizen_tuning.tres.
static func _slice3_citizens() -> Array[TuningParam]:
	const CITIZENS := "Citizens"
	var out: Array[TuningParam] = [
		TuningParam.of("citizens", "wander_speed", 0.0, 300.0, 5.0),
		TuningParam.of("citizens", "pause_min", 0.0, 10.0, 0.1),
		TuningParam.of("citizens", "pause_max", 0.0, 10.0, 0.1),
		TuningParam.of("citizens", "scatter_radius", 0.0, 600.0, 10.0),
		TuningParam.of("citizens", "scatter_speed", 0.0, 400.0, 5.0),
		TuningParam.of("citizens", "calm_time", 0.0, 15.0, 0.1),
		TuningParam.of("citizens", "ambient_radius", 0.0, 300.0, 5.0),
		TuningParam.of("citizens", "ambient_interval", 0.0, 120.0, 1.0),
		TuningParam.of("citizens", "ambient_line_time", 0.1, 10.0, 0.1),
		TuningParam.of("citizens", "catch_eel", 0.0, 100.0, 1.0),
		TuningParam.of("citizens", "catch_roach", 0.0, 100.0, 1.0),
		TuningParam.of("citizens", "catch_trout", 0.0, 100.0, 1.0),
		TuningParam.of("citizens", "catch_count", 1.0, 10.0, 1.0, true),
		TuningParam.of("citizens", "catch_wait", 0.2, 10.0, 0.1),
		TuningParam.of("citizens", "net_min", 1.0, 10.0, 1.0, true),
		TuningParam.of("citizens", "net_max", 1.0, 10.0, 1.0, true),
		TuningParam.of("citizens", "dig_scoops", 1.0, 10.0, 1.0, true),
		TuningParam.of("citizens", "dig_brass", 0.0, 100.0, 1.0),
		TuningParam.of("citizens", "dig_nothing", 0.0, 100.0, 1.0),
	]
	for p: TuningParam in out:
		p.in_group(CITIZENS)
	return out


## Chunk 6: patrols, leash and sleep (section 4.6), global values.
static func _slice3_patrols() -> Array[TuningParam]:
	const PATROLS := "Patrols, leash and sleep"
	var out: Array[TuningParam] = [
		TuningParam.new("patrol_speed_mult", "patrol_speed_mult", 0.0, 2.0, 0.05),
		TuningParam.new("leash_radius", "leash_radius", 100.0, 3000.0, 25.0),
		TuningParam.new("leash_return_speed_mult", "leash_return_speed_mult", 0.1, 5.0, 0.1),
		TuningParam.new("sim_radius", "sim_radius", 200.0, 5000.0, 50.0),
		TuningParam.new("link_wake_fraction", "link_wake_fraction", 0.0, 1.0, 0.05),
	]
	for p: TuningParam in out:
		p.in_group(PATROLS)
	return out


## Chunk 5: garlic (section 4.5), every value of garlic_tuning.tres.
static func _slice3_garlic() -> Array[TuningParam]:
	const GARLIC := "Garlic"
	var out: Array[TuningParam] = [
		TuningParam.of("garlic", "ring_radius", 0.0, 300.0, 2.0),
		TuningParam.of("garlic", "ring_lifesteal_mult", 0.0, 1.0, 0.05),
		TuningParam.of("garlic", "bullet_bleed_block_time", 0.0, 10.0, 0.1),
		TuningParam.of("garlic", "censer_radius", 0.0, 300.0, 2.0),
		TuningParam.of("garlic", "censer_damage_taken_mult", 1.0, 2.0, 0.05),
	]
	for p: TuningParam in out:
		p.in_group(GARLIC)
	return out


## Chunk 4: the Heavy's values (section 4.4) and the starters' matchups
## against it (the Vampire's, bleed x1.5 included, are under her heading).
## Knockback immunity is a yes/no, not a slider.
static func _slice3_heavy() -> Array[TuningParam]:
	const HEAVY := "Heavy"
	var out: Array[TuningParam] = [
		TuningParam.enemy("heavy", "max_hp", 1.0, 600.0, 5.0),
		TuningParam.enemy("heavy", "move_speed", 0.0, 300.0, 5.0),
		TuningParam.enemy("heavy", "attack_range", 0.0, 300.0, 5.0),
		TuningParam.enemy("heavy", "windup", 0.0, 3.0, 0.05),
		TuningParam.enemy("heavy", "damage", 0.0, 80.0, 1.0),
		TuningParam.enemy("heavy", "attack_interval", 0.1, 10.0, 0.1),
		TuningParam.enemy("heavy", "slam_radius", 5.0, 200.0, 5.0),
		TuningParam.enemy("heavy", "slam_offset", 0.0, 150.0, 5.0),
		TuningParam.enemy("heavy", "stagger_time", 0.0, 5.0, 0.1),
	]
	for p: TuningParam in out:
		p.in_group(HEAVY)
	for side: String in MATCHUP_SIDES:
		for hero: String in HERO_IDS:
			var matchup_key: String = MatchupTable.key(StringName(hero), &"heavy")
			out.append(TuningParam.new("%s/%s" % [side, matchup_key], matchup_key,
				MATCHUP_MIN, MATCHUP_MAX, MATCHUP_STEP, side).in_group("Heavy matchups"))
	return out


## Chunk 3: the Shooter's values (section 4.3), the dash's bullet damage and
## the starters' matchups against the Shooter (the Vampire's are under her
## own heading).
static func _slice3_shooter() -> Array[TuningParam]:
	const SHOOTER := "Shooter"
	const SHOOTER_MATCHUPS := "Shooter matchups"
	var out: Array[TuningParam] = [
		TuningParam.enemy("shooter", "max_hp", 1.0, 200.0, 1.0),
		TuningParam.enemy("shooter", "move_speed", 0.0, 300.0, 5.0),
		TuningParam.enemy("shooter", "keep_min", 0.0, 600.0, 10.0),
		TuningParam.enemy("shooter", "keep_max", 0.0, 600.0, 10.0),
		TuningParam.enemy("shooter", "strafe_speed", 0.0, 200.0, 5.0),
		TuningParam.enemy("shooter", "windup", 0.0, 2.0, 0.05),
		TuningParam.enemy("shooter", "damage", 0.0, 50.0, 1.0),
		TuningParam.enemy("shooter", "attack_interval", 0.1, 10.0, 0.1),
		TuningParam.enemy("shooter", "bullet_speed", 10.0, 800.0, 10.0),
		TuningParam.enemy("shooter", "bullet_range", 10.0, 1200.0, 10.0),
		TuningParam.enemy("shooter", "miss_time", 0.0, 3.0, 0.1),
		TuningParam.new("dash_bullet_mult", "dash_bullet_mult", 0.0, 1.0, 0.05),
	]
	for p: TuningParam in out:
		p.in_group(SHOOTER)
	for side: String in MATCHUP_SIDES:
		for hero: String in HERO_IDS:
			var matchup_key: String = MatchupTable.key(StringName(hero), &"shooter")
			out.append(TuningParam.new("%s/%s" % [side, matchup_key], matchup_key,
				MATCHUP_MIN, MATCHUP_MAX, MATCHUP_STEP, side).in_group(SHOOTER_MATCHUPS))
	return out


## Chunk 2: the Vampire's kit and matchups.
static func _slice3_vampire() -> Array[TuningParam]:
	const VAMPIRE := "Vampire"
	const VAMPIRE_MATCHUPS := "Vampire matchups"
	var out: Array[TuningParam] = [
		_vampire("move_speed", 50.0, 400.0, 5.0),
		_vampire("dash_distance", 0.0, 300.0, 5.0),
		_vampire("dash_duration", 0.05, 1.0, 0.01),
		_vampire("dash_cooldown", 0.0, 5.0, 0.1),
		_vampire("attack_damage", 0.0, 50.0, 1.0),
		_vampire("attack_interval", 0.05, 2.0, 0.05),
		_vampire("attack_range", 8.0, 120.0, 1.0),
		_vampire("attack_arc_deg", 10.0, 180.0, 5.0),
		_vampire("attack_windup", 0.0, 0.5, 0.01),
		_vampire("attack_active", 0.02, 0.5, 0.01),
		_vampire("punch_max_targets", 1.0, 10.0, 1.0, true),
		_vampire("claw_bleed_stacks", 0.0, 5.0, 1.0, true),
		_vampire("bleed_dps_per_stack", 0.0, 20.0, 0.5),
		_vampire("bleed_duration", 0.0, 15.0, 0.5),
		_vampire("bleed_max_stacks", 0.0, 10.0, 1.0, true),
		_vampire("bleed_tick", 0.05, 2.0, 0.05),
		_vampire("skill_cooldown", 0.0, 20.0, 0.5),
		_vampire("bite_range", 8.0, 200.0, 1.0),
		_vampire("bite_damage", 0.0, 60.0, 1.0),
		_vampire("bite_heal_fraction", 0.0, 2.0, 0.05),
		_vampire("strike_hold_time", 0.05, 2.0, 0.05),
		_vampire("strike_distance", 0.0, 400.0, 5.0),
		_vampire("strike_duration", 0.05, 1.0, 0.01),
		_vampire("strike_damage", 0.0, 60.0, 1.0),
		_vampire("strike_bleed_stacks", 0.0, 5.0, 1.0, true),
	]
	for p: TuningParam in out:
		p.in_group(VAMPIRE)
	for side: String in MATCHUP_SIDES:
		for enemy: String in VAMPIRE_ENEMY_IDS:
			var matchup_key: String = MatchupTable.key(&"vampire", StringName(enemy))
			out.append(TuningParam.new("%s/%s" % [side, matchup_key], matchup_key,
				MATCHUP_MIN, MATCHUP_MAX, MATCHUP_STEP, side).in_group(VAMPIRE_MATCHUPS))
	out.append(TuningParam.new("bleed/vampire/heavy", "vampire/heavy", MATCHUP_MIN, 3.0,
		MATCHUP_STEP, "bleed").in_group(VAMPIRE_MATCHUPS))
	return out


static func _vampire(field: String, p_min: float, p_max: float, p_step: float,
		p_is_int: bool = false) -> TuningParam:
	return TuningParam.hero("vampire/%s" % field, "vampire", field, p_min, p_max, p_step, p_is_int)


## The Slice 2 values (plan section 4.9), grouped by panel heading: the basic
## attack (section 4.10), the loot curve and luck smoothing (4.2), pickups
## (4.3), cap legibility (4.4), the challenges and the Audit Notice (4.5) and
## the Loot Runner (4.7).
static func slice2() -> Array[TuningParam]:
	const ATTACK := "Basic attack"
	const CURVE := "Loot curve"
	const PICKUPS := "Pickups"
	const CAP := "Cap legibility"
	const CHALLENGES := "Challenges and Audit Notice"
	const RUNNER := "Loot Runner"
	return [
		TuningParam.new("attack_buffer", "attack_buffer", 0.0, 0.45, 0.01).in_group(ATTACK),
		TuningParam.hero("brute/attack_interval", "brute", "attack_interval", 0.05, 2.0, 0.05).in_group(ATTACK),
		TuningParam.hero("gunslinger/attack_interval", "gunslinger", "attack_interval", 0.05, 2.0, 0.05).in_group(ATTACK),
		TuningParam.hero("brute/punch_max_targets", "brute", "punch_max_targets", 1.0, 10.0, 1.0, true).in_group(ATTACK),

		TuningParam.of("loot", "shard_chance_early", 0.0, 1.0, 0.01).in_group(CURVE),
		TuningParam.of("loot", "shard_chance_late", 0.0, 1.0, 0.01).in_group(CURVE),
		TuningParam.of("loot", "taper_start", 0.0, 200.0, 1.0, true).in_group(CURVE),
		TuningParam.of("loot", "cap", 1.0, 300.0, 1.0, true).in_group(CURVE),
		TuningParam.of("loot", "poop_chance_capped", 0.0, 1.0, 0.01).in_group(CURVE),
		TuningParam.of("loot", "material_chance", 0.0, 1.0, 0.01).in_group(CURVE),
		TuningParam.of("loot", "luck_band", 0.0, 10.0, 0.5).in_group(CURVE),

		TuningParam.of("loot", "magnet_radius", 0.0, 300.0, 4.0).in_group(PICKUPS),
		TuningParam.of("loot", "magnet_speed", 0.0, 1000.0, 10.0).in_group(PICKUPS),
		TuningParam.of("loot", "collect_radius", 1.0, 64.0, 1.0).in_group(PICKUPS),
		TuningParam.of("loot", "health_heal_percent", 0.0, 1.0, 0.01).in_group(PICKUPS),
		TuningParam.of("loot", "health_lifetime", 1.0, 60.0, 0.5).in_group(PICKUPS),
		TuningParam.of("loot", "health_blink", 0.0, 10.0, 0.5).in_group(PICKUPS),
		TuningParam.of("loot", "poop_lifetime", 0.5, 20.0, 0.5).in_group(PICKUPS),
		TuningParam.of("loot", "hop_time", 0.0, 1.0, 0.05).in_group(PICKUPS),
		TuningParam.of("loot", "hop_distance", 0.0, 100.0, 1.0).in_group(PICKUPS),

		TuningParam.of("loot", "bark_kill", 0.0, 300.0, 1.0, true).in_group(CAP),
		TuningParam.of("loot", "speech_time", 0.0, 10.0, 0.1).in_group(CAP),
		TuningParam.of("loot", "quip_interval", 0.0, 30.0, 0.5).in_group(CAP),
		TuningParam.of("loot", "stamp_time", 0.0, 5.0, 0.1).in_group(CAP),

		TuningParam.of("loot", "challenge_shards", 0.0, 20.0, 1.0, true).in_group(CHALLENGES),
		TuningParam.challenge("test_field_c4", "seconds", 5.0, 120.0, 1.0).in_group(CHALLENGES),
		TuningParam.of("loot", "notice_radius", 0.0, 800.0, 10.0).in_group(CHALLENGES),
		TuningParam.of("loot", "notice_rearm_radius", 0.0, 1000.0, 10.0).in_group(CHALLENGES),
		TuningParam.of("loot", "notice_time", 0.0, 10.0, 0.1).in_group(CHALLENGES),

		TuningParam.of("runner", "max_hp", 1.0, 200.0, 1.0).in_group(RUNNER),
		TuningParam.of("runner", "spot_radius", 0.0, 600.0, 10.0).in_group(RUNNER),
		TuningParam.of("runner", "flee_speed", 0.0, 400.0, 5.0).in_group(RUNNER),
		TuningParam.of("runner", "run_time", 0.1, 10.0, 0.1).in_group(RUNNER),
		TuningParam.of("runner", "stumble_time", 0.0, 5.0, 0.1).in_group(RUNNER),
		TuningParam.of("runner", "escape_time", 1.0, 60.0, 0.5).in_group(RUNNER),
		TuningParam.of("runner", "wander_radius", 0.0, 200.0, 5.0).in_group(RUNNER),
	]


## The Slice 1 values, in the order of Slice 1 section 4.6 (globals and the
## Brute's charge cone), then all sixteen matchup multipliers (dealt, then
## taken).
static func slice1() -> Array[TuningParam]:
	var out: Array[TuningParam] = [
		TuningParam.new("shield_absorb", "shield_absorb", 0.0, 1.0, 0.05),
		TuningParam.new("shield_break_duration", "shield_break_duration", 0.0, 15.0, 0.5),
		TuningParam.new("shield_block_half_width", "shield_block_half_width", 0.0, 60.0, 1.0),
		TuningParam.hero("charge_cone_deg", "brute", "charge_cone_deg", 30.0, 360.0, 5.0),
		TuningParam.new("bounce_range", "bounce_range", 0.0, 400.0, 10.0),
		TuningParam.new("bounce_damage_mult", "bounce_damage_mult", 0.0, 1.5, 0.05),
		TuningParam.new("max_bounces", "max_bounces", 0.0, 5.0, 1.0, "", true),
		TuningParam.new("swap_cooldown", "swap_cooldown", 0.0, 5.0, 0.1),
		TuningParam.new("aim_cone_half_angle", "aim_cone_half_angle", 0.0, 90.0, 1.0),
		TuningParam.new("aim_assist_range", "aim_assist_range", 0.0, 600.0, 10.0),
	]
	for side: String in MATCHUP_SIDES:
		for hero: String in HERO_IDS:
			for enemy: String in ENEMY_IDS:
				var matchup_key: String = MatchupTable.key(StringName(hero), StringName(enemy))
				out.append(TuningParam.new("%s/%s" % [side, matchup_key], matchup_key,
					MATCHUP_MIN, MATCHUP_MAX, MATCHUP_STEP, side))
	return out


## Every panel key, in display order.
static func keys() -> Array[String]:
	var out: Array[String] = []
	for p: TuningParam in all():
		out.append(p.key)
	return out


## The parameter with [param key], or null.
static func find(key: String) -> TuningParam:
	for p: TuningParam in all():
		if p.key == key:
			return p
	return null


static func read(param: TuningParam, globals: GlobalTuning, matchups: MatchupTable,
		heroes: Dictionary = {}, extra: Dictionary = {}) -> float:
	if param.is_matchup():
		return float(_table(matchups, param.matchup_side).get(param.field, 1.0))
	var target: Object = _target(param, globals, heroes, extra)
	if target == null:
		return 0.0
	if param.source == "upgrade":
		return float((target as UpgradeDef).cost.get(_cost_id(param), 0))
	var item: Array = _array_item(target, param.field)
	if not item.is_empty():
		var values: PackedFloat32Array = target.get(item[0])
		return float(values[item[1]]) if item[1] < values.size() else 0.0
	return float(target.get_indexed(param.field))


## Writes [param value] into the live resource, clamped to the slider range
## (and rounded for whole-number values such as max_bounces).
static func write(param: TuningParam, globals: GlobalTuning, matchups: MatchupTable,
		value: float, heroes: Dictionary = {}, extra: Dictionary = {}) -> void:
	var v: float = clampf(value, param.min_value, param.max_value)
	if param.is_matchup():
		_table(matchups, param.matchup_side)[param.field] = v
		return
	var target: Object = _target(param, globals, heroes, extra)
	if target == null:
		return
	if param.source == "upgrade":
		(target as UpgradeDef).cost[_cost_id(param)] = roundi(v)
		return
	var item: Array = _array_item(target, param.field)
	if not item.is_empty():
		# A field such as "clip_down:1" is one entry of a float array.
		var values: PackedFloat32Array = target.get(item[0])
		if item[1] < values.size():
			values[item[1]] = v
			target.set(item[0], values)
		return
	if param.is_int:
		target.set_indexed(param.field, roundi(v))
	else:
		# A field such as "night_tint:r" is one channel of a Color.
		target.set_indexed(param.field, v)


## The wallet id in an upgrade's "cost:<wallet id>" field.
static func _cost_id(param: TuningParam) -> StringName:
	return StringName(param.field.get_slice(":", 1))


## For a field "name:index" whose property is a float array, [name, index];
## else empty ("night_tint:r" is a Color channel, read with get_indexed).
static func _array_item(target: Object, field: String) -> Array:
	if not field.contains(":"):
		return []
	var name: String = field.get_slice(":", 0)
	var index: String = field.get_slice(":", 1)
	if not index.is_valid_int() or not (target.get(name) is PackedFloat32Array):
		return []
	return [name, index.to_int()]


## The matchup Dictionary for [param side] ("dealt", "taken" or "bleed").
static func _table(matchups: MatchupTable, side: String) -> Dictionary:
	match side:
		"dealt":
			return matchups.dealt
		"bleed":
			return matchups.bleed
	return matchups.taken


## The resource holding a non-matchup [param param], or null when it is not
## passed in.
static func _target(param: TuningParam, globals: GlobalTuning, heroes: Dictionary,
		extra: Dictionary) -> Object:
	if param.is_hero():
		return heroes.get(StringName(param.hero_id)) as Object
	match param.source:
		"loot", "runner", "garlic", "citizens", "tax_collector", "day_night", "flare", \
				"quest_minigames", "ame1", "brassbottom", "economy", "art", "guide":
			return extra.get(param.source) as Object
		"enemy":
			var stats: Dictionary = extra.get("enemies", {}) as Dictionary
			return stats.get(StringName(param.enemy_id)) as Object
		"challenge":
			var defs: Dictionary = extra.get("challenges", {}) as Dictionary
			return defs.get(StringName(param.challenge_id)) as Object
		"upgrade":
			var catalog: UpgradeCatalog = extra.get("upgrades") as UpgradeCatalog
			return catalog.get_def(StringName(param.upgrade_id)) if catalog != null else null
	return globals


## The "Print values" text: one block per .tres file, in the files' own
## format, ready to paste back into src/data/. The Slice 2 blocks
## (loot_tuning.tres, runner_stats.tres, the challenge files) appear when
## [param extra] holds their resources.
static func print_text(globals: GlobalTuning, matchups: MatchupTable,
		heroes: Dictionary = {}, extra: Dictionary = {}) -> String:
	var lines: PackedStringArray = []
	lines.append("--- Tuning values (paste into src/data/*.tres) ---")
	lines.append("[global_tuning.tres]")
	for p: TuningParam in all():
		if p.is_global():
			lines.append("%s = %s" % [p.field, var_to_str(globals.get(p.field))])
	for hero: String in PRINT_HERO_IDS:
		var stats: HeroStats = heroes.get(StringName(hero)) as HeroStats
		var block: PackedStringArray = []
		for p: TuningParam in all():
			if p.hero_id == hero and stats != null:
				block.append("%s = %s" % [p.field, var_to_str(stats.get(p.field))])
		if not block.is_empty():
			lines.append("[%s_stats.tres]" % hero)
			lines.append_array(block)
	lines.append("[matchups.tres]")
	for side: String in PRINT_MATCHUP_SIDES:
		var entries: PackedStringArray = []
		for p: TuningParam in all():
			if p.matchup_side == side:
				entries.append("\"%s\": %s" % [p.field, var_to_str(read(p, globals, matchups))])
		if entries.is_empty():
			continue
		lines.append("%s = {" % side)
		lines.append(",\n".join(entries))
		lines.append("}")
	_append_block(lines, "[loot_tuning.tres]", "loot", "", extra.get("loot") as Object)
	_append_block(lines, "[runner_stats.tres]", "runner", "", extra.get("runner") as Object)
	var enemy_stats: Dictionary = extra.get("enemies", {}) as Dictionary
	for id: String in PRINT_ENEMY_IDS:
		_append_block(lines, "[%s_stats.tres]" % id, "enemy", "",
			enemy_stats.get(StringName(id)) as Object, id)
	_append_block(lines, "[garlic_tuning.tres]", "garlic", "", extra.get("garlic") as Object)
	_append_block(lines, "[citizen_tuning.tres]", "citizens", "",
		extra.get("citizens") as Object)
	_append_block(lines, "[tax_collector_stats.tres]", "tax_collector", "",
		extra.get("tax_collector") as Object)
	_append_block(lines, "[day_night_tuning.tres]", "day_night", "",
		extra.get("day_night") as Object)
	_append_block(lines, "[flare_tuning.tres]", "flare", "", extra.get("flare") as Object)
	_append_block(lines, "[quest_minigame_tuning.tres]", "quest_minigames", "",
		extra.get("quest_minigames") as Object)
	_append_block(lines, "[ame1_stats.tres]", "ame1", "", extra.get("ame1") as Object)
	_append_block(lines, "[brassbottom_stats.tres]", "brassbottom", "",
		extra.get("brassbottom") as Object)
	_append_block(lines, "[economy_tuning.tres]", "economy", "",
		extra.get("economy") as Object)
	_append_block(lines, "[art_tuning.tres]", "art", "", extra.get("art") as Object)
	_append_block(lines, "[guide_tuning.tres]", "guide", "", extra.get("guide") as Object)
	var catalog: UpgradeCatalog = extra.get("upgrades") as UpgradeCatalog
	if catalog != null:
		for id: String in MOVE_COSTS:
			_append_block(lines, "[upgrade_catalog.tres, %s]" % id, "upgrade", "",
				catalog.get_def(StringName(id)), "", id)
	var defs: Dictionary = extra.get("challenges", {}) as Dictionary
	for id: Variant in defs:
		_append_block(lines, "[challenge_%s.tres]" % id, "challenge", String(id),
			defs[id] as Object)
	return "\n".join(lines)


## Appends a "[file]" block with every panel value of [param source] (and
## [param challenge_id]) read from [param target]; nothing when there are
## none or [param target] is null.
static func _append_block(lines: PackedStringArray, header: String, source: String,
		challenge_id: String, target: Object, enemy_id: String = "",
		upgrade_id: String = "") -> void:
	if target == null:
		return
	var block: PackedStringArray = []
	var printed: Array[String] = []
	for p: TuningParam in all():
		if p.source == source and p.challenge_id == challenge_id and p.enemy_id == enemy_id \
				and p.upgrade_id == upgrade_id:
			# One line per property: a Color's channel sliders, and the parts
			# of a cost, print it once.
			var field: String = p.field.get_slice(":", 0)
			if printed.has(field):
				continue
			printed.append(field)
			block.append("%s = %s" % [field, var_to_str(target.get(field))])
	if block.is_empty():
		return
	lines.append(header)
	lines.append_array(block)
