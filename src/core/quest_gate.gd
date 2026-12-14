class_name QuestGate
extends RefCounted
## Decides whether a quest can start (Slice 4 plan section 3 rule 2): every
## [QuestStartConditions] of its [QuestDef] must hold on the save. A quest
## with no conditions can always start. QuestRules asks this before it
## starts a quest; a giver whose quest cannot start plays its "not now"
## title (Talkable, DialogueContext.can_start).
##
## The F1 stand-in heroes (Slice 4 section 2) live here too: "recruited"
## means in the roster **or** recruited as a stand-in (the saved flag
## [code]standin_<hero>[/code], set only by the F1 panel). No other code
## reads those flags (search test). [member pretend_hero] is F1's
## "Pretend active": every hero-only check reads it instead of the real
## active hero while it is set; it is session only, never saved, and never
## changes the body, the party or the roster.
## Pure logic (src/core).

## The later heroes F1 can recruit as stand-ins (no kit exists yet).
const STANDIN_HEROES: Array[StringName] = [&"duelist", &"engineer", &"necromancer"]
## F1's Pretend active cycle: none first.
const PRETEND_CYCLE: Array[StringName] = [&"", &"duelist", &"engineer", &"necromancer"]
const STANDIN_PREFIX: String = "standin_"
## Set when the Citadel's Tax Collector falls (BossArena.DEFEATED_FLAG).
const BOSS_FLAG: StringName = &"boss_tax_collector_defeated"
## QuestDef.KILL_RULES: a militia kill at or past 34 is on record.
const KILL_TOBIN: StringName = &"tobin_tagged"

## Why a quest cannot start (one entry per failing condition).
enum Reason { FLAG, HERO, UPGRADE, BOSS, PHASE, KILL_RULE }

var data: SaveData
## F1 Pretend active: a hero id, or empty for none. Session only.
var pretend_hero: StringName = &""


func _init(p_data: SaveData = null) -> void:
	data = p_data if p_data != null else SaveData.new()


## The save flag that recruits [param hero_id] as a stand-in.
static func standin_flag(hero_id: StringName) -> StringName:
	return StringName(STANDIN_PREFIX + String(hero_id))


## In the roster, or recruited as an F1 stand-in (a later hero only).
func is_recruited(hero_id: StringName) -> bool:
	if hero_id == &"":
		return false
	if data.roster.has(hero_id):
		return true
	return STANDIN_HEROES.has(hero_id) and data.flag(standin_flag(hero_id))


## True for a later hero recruited only as a stand-in.
func is_standin(hero_id: StringName) -> bool:
	return STANDIN_HEROES.has(hero_id) and data.flag(standin_flag(hero_id)) \
			and not data.roster.has(hero_id)


## The hero every hero-only check reads: the pretend hero while one is set,
## else [param real_hero] (the rig's real active hero).
func active_hero(real_hero: StringName) -> StringName:
	return pretend_hero if pretend_hero != &"" else real_hero


## The next Pretend active value after the current one (none, duelist,
## engineer, necromancer, none, ...). Sets and returns it.
func cycle_pretend() -> StringName:
	var i: int = PRETEND_CYCLE.find(pretend_hero)
	pretend_hero = PRETEND_CYCLE[(i + 1) % PRETEND_CYCLE.size()]
	return pretend_hero


func boss_beaten() -> bool:
	return data.flag(BOSS_FLAG)


## True when a named kill rule holds on the save.
func kill_rule_holds(rule: StringName) -> bool:
	match rule:
		&"":
			return true
		KILL_TOBIN:
			for id: StringName in data.regions:
				if (data.regions[id] as RegionState).tobin_kill > 0:
					return true
			return false
	return false


## True when [param def] can start now (its conditions all hold). A null
## quest cannot start.
func can_start(def: QuestDef) -> bool:
	return def != null and failing(def).is_empty()


## The conditions of [param def] that do not hold now, in [enum Reason]
## order (empty when it can start).
func failing(def: QuestDef) -> Array[Reason]:
	var out: Array[Reason] = []
	if def == null or def.start_conditions == null:
		return out
	var c: QuestStartConditions = def.start_conditions
	for f: StringName in c.flags:
		if not data.flag(f):
			out.append(Reason.FLAG)
			break
	for h: StringName in c.heroes:
		if not is_recruited(h):
			out.append(Reason.HERO)
			break
	for u: StringName in c.upgrades_owned:
		if not data.upgrades_owned.has(u):
			out.append(Reason.UPGRADE)
			break
	if c.boss_defeated and not boss_beaten():
		out.append(Reason.BOSS)
	if not phase_ok(c.phase):
		out.append(Reason.PHASE)
	if not kill_rule_holds(c.kill_rule):
		out.append(Reason.KILL_RULE)
	return out


func phase_ok(rule: QuestStartConditions.PhaseRule) -> bool:
	match rule:
		QuestStartConditions.PhaseRule.DAY:
			return data.time_phase == SaveData.PHASE_DAY
		QuestStartConditions.PhaseRule.NIGHT:
			return data.time_phase == SaveData.PHASE_NIGHT
	return true
