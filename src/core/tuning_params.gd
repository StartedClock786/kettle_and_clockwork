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
## Matchup slider range. The design band is about 15 to 25 % either way, so
## 0.5 to 1.5 leaves plenty of room to experiment.
const MATCHUP_MIN: float = 0.5
const MATCHUP_MAX: float = 1.5
const MATCHUP_STEP: float = 0.05


## The Slice 2 extras Dictionary from the live tuning data (the Tuning
## autoload or a test's own instance).
static func extra_from(tuning: Object) -> Dictionary:
	return {
		"loot": tuning.get(&"loot"),
		"runner": tuning.get(&"runner"),
		"challenges": tuning.get(&"challenges"),
	}


## Every panel value: the Slice 1 values ([method slice1]), then the Slice 2
## values ([method slice2]).
static func all() -> Array[TuningParam]:
	var out: Array[TuningParam] = slice1()
	out.append_array(slice2())
	return out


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
		var table: Dictionary = matchups.dealt if param.matchup_side == "dealt" else matchups.taken
		return float(table.get(param.field, 1.0))
	var target: Object = _target(param, globals, heroes, extra)
	return float(target.get(param.field)) if target != null else 0.0


## Writes [param value] into the live resource, clamped to the slider range
## (and rounded for whole-number values such as max_bounces).
static func write(param: TuningParam, globals: GlobalTuning, matchups: MatchupTable,
		value: float, heroes: Dictionary = {}, extra: Dictionary = {}) -> void:
	var v: float = clampf(value, param.min_value, param.max_value)
	if param.is_matchup():
		var table: Dictionary = matchups.dealt if param.matchup_side == "dealt" else matchups.taken
		table[param.field] = v
		return
	var target: Object = _target(param, globals, heroes, extra)
	if target == null:
		return
	if param.is_int:
		target.set(param.field, roundi(v))
	else:
		target.set(param.field, v)


## The resource holding a non-matchup [param param], or null when it is not
## passed in.
static func _target(param: TuningParam, globals: GlobalTuning, heroes: Dictionary,
		extra: Dictionary) -> Object:
	if param.is_hero():
		return heroes.get(StringName(param.hero_id)) as Object
	match param.source:
		"loot", "runner":
			return extra.get(param.source) as Object
		"challenge":
			var defs: Dictionary = extra.get("challenges", {}) as Dictionary
			return defs.get(StringName(param.challenge_id)) as Object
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
	for hero: String in HERO_IDS:
		var stats: HeroStats = heroes.get(StringName(hero)) as HeroStats
		var block: PackedStringArray = []
		for p: TuningParam in all():
			if p.hero_id == hero and stats != null:
				block.append("%s = %s" % [p.field, var_to_str(stats.get(p.field))])
		if not block.is_empty():
			lines.append("[%s_stats.tres]" % hero)
			lines.append_array(block)
	lines.append("[matchups.tres]")
	for side: String in MATCHUP_SIDES:
		lines.append("%s = {" % side)
		var entries: PackedStringArray = []
		for p: TuningParam in all():
			if p.matchup_side == side:
				entries.append("\"%s\": %s" % [p.field, var_to_str(read(p, globals, matchups))])
		lines.append(",\n".join(entries))
		lines.append("}")
	_append_block(lines, "[loot_tuning.tres]", "loot", "", extra.get("loot") as Object)
	_append_block(lines, "[runner_stats.tres]", "runner", "", extra.get("runner") as Object)
	var defs: Dictionary = extra.get("challenges", {}) as Dictionary
	for id: Variant in defs:
		_append_block(lines, "[challenge_%s.tres]" % id, "challenge", String(id),
			defs[id] as Object)
	return "\n".join(lines)


## Appends a "[file]" block with every panel value of [param source] (and
## [param challenge_id]) read from [param target]; nothing when there are
## none or [param target] is null.
static func _append_block(lines: PackedStringArray, header: String, source: String,
		challenge_id: String, target: Object) -> void:
	if target == null:
		return
	var block: PackedStringArray = []
	for p: TuningParam in all():
		if p.source == source and p.challenge_id == challenge_id:
			block.append("%s = %s" % [p.field, var_to_str(target.get(p.field))])
	if block.is_empty():
		return
	lines.append(header)
	lines.append_array(block)
