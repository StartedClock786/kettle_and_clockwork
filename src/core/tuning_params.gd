class_name TuningParams
extends RefCounted
## The values the F1 tuning panel exposes (plan section 4.6) and how to read,
## write and print them. Pure: callers pass the live [GlobalTuning],
## [MatchupTable] and hero stats (id -> [HeroStats]) from the Tuning autoload,
## so a reload of the tuning data never leaves the panel writing into stale
## copies.
##
## Matchup keys look like "dealt/brute/walker" and "taken/gunslinger/flyer".

const HERO_IDS: Array[String] = ["brute", "gunslinger"]
const ENEMY_IDS: Array[String] = ["walker", "shielded", "flyer", "digger"]
const MATCHUP_SIDES: Array[String] = ["dealt", "taken"]
## Matchup slider range. The design band is about 15 to 25 % either way, so
## 0.5 to 1.5 leaves plenty of room to experiment.
const MATCHUP_MIN: float = 0.5
const MATCHUP_MAX: float = 1.5
const MATCHUP_STEP: float = 0.05


## Every panel value, in the order of section 4.6 (globals and the Brute's
## charge cone), then all sixteen matchup multipliers (dealt, then taken).
static func all() -> Array[TuningParam]:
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
		heroes: Dictionary = {}) -> float:
	if param.is_hero():
		var stats: HeroStats = heroes.get(StringName(param.hero_id)) as HeroStats
		return float(stats.get(param.field)) if stats != null else 0.0
	if param.is_matchup():
		var table: Dictionary = matchups.dealt if param.matchup_side == "dealt" else matchups.taken
		return float(table.get(param.field, 1.0))
	return float(globals.get(param.field))


## Writes [param value] into the live resource, clamped to the slider range
## (and rounded for whole-number values such as max_bounces).
static func write(param: TuningParam, globals: GlobalTuning, matchups: MatchupTable,
		value: float, heroes: Dictionary = {}) -> void:
	var v: float = clampf(value, param.min_value, param.max_value)
	if param.is_hero():
		var stats: HeroStats = heroes.get(StringName(param.hero_id)) as HeroStats
		if stats != null:
			stats.set(param.field, v)
	elif param.is_matchup():
		var table: Dictionary = matchups.dealt if param.matchup_side == "dealt" else matchups.taken
		table[param.field] = v
	elif param.is_int:
		globals.set(param.field, roundi(v))
	else:
		globals.set(param.field, v)


## The "Print values" text: one block per .tres file, in the files' own
## format, ready to paste back into src/data/.
static func print_text(globals: GlobalTuning, matchups: MatchupTable,
		heroes: Dictionary = {}) -> String:
	var lines: PackedStringArray = []
	lines.append("--- Tuning values (paste into src/data/*.tres) ---")
	lines.append("[global_tuning.tres]")
	for p: TuningParam in all():
		if not p.is_matchup() and not p.is_hero():
			lines.append("%s = %s" % [p.field, var_to_str(globals.get(p.field))])
	for hero: String in HERO_IDS:
		var block: PackedStringArray = []
		for p: TuningParam in all():
			if p.hero_id == hero:
				block.append("%s = %s" % [p.field, var_to_str(read(p, globals, matchups, heroes))])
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
	return "\n".join(lines)
