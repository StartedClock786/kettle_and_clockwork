class_name ResidentRules
extends RefCounted
## Camp residents and the city after the boss (Slice 4 plan sections 4.3 and
## 4.4). Pure rules: who is at camp, in which phase; who calls the hours in
## the Citadel; what a number reads as when the #34 hero mutters it.
##
## A resident ([CampResidentDef]) is at camp when every quest it lists is
## done and every flag it lists is set (its conditions), and the phase is one
## it keeps. Residents are data (section 3 rule 5): nothing here knows a quest
## script.

## Who calls the phase in the Citadel.
enum Caller { NONE, CRIER, BELLS }

## Crier Pettibone's quest (chunk 15); once done the Tally's bells call the
## hours and he sleeps on his bench.
const OVERTIME_QUEST: StringName = &"quest_overtime"
## The Whipple reveal has played (saved), so it never plays again.
const WHIPPLE_REVEAL_FLAG: StringName = &"whipple_reveal_seen"
## The Citadel bridge's flag (the same as [constant Drawbridge.CITADEL_FLAG]).
const BRIDGE_FLAG: StringName = &"bridge_citadel_lowered"

const _ONES: Array[String] = ["zero", "one", "two", "three", "four", "five", "six",
	"seven", "eight", "nine", "ten", "eleven", "twelve", "thirteen", "fourteen",
	"fifteen", "sixteen", "seventeen", "eighteen", "nineteen"]
const _TENS: Array[String] = ["", "", "twenty", "thirty", "forty", "fifty", "sixty",
	"seventy", "eighty", "ninety"]


## True when every quest [param def] lists is done and every flag is set.
static func conditions_hold(def: CampResidentDef, data: SaveData) -> bool:
	if def == null or data == null:
		return false
	var qs := QuestState.new(data.quests)
	for q: StringName in def.requires_quests_done:
		if not qs.is_done(q):
			return false
	for f: StringName in def.requires_flags:
		if not data.flag(f):
			return false
	return true


## True when [param def] keeps [param phase] (day, night or both).
static func keeps_phase(def: CampResidentDef, phase: StringName) -> bool:
	if def == null:
		return false
	match def.phase:
		CampResidentDef.Phase.DAY:
			return not DayPhase.is_night(phase)
		CampResidentDef.Phase.NIGHT:
			return DayPhase.is_night(phase)
	return true


## True when [param def] is at camp now: its conditions hold and it keeps
## the phase.
static func is_present(def: CampResidentDef, data: SaveData, phase: StringName) -> bool:
	return conditions_hold(def, data) and keeps_phase(def, phase)


## The ids of every resident of [param catalog] at camp now, in catalog
## order.
static func present_ids(catalog: CampResidentCatalog, data: SaveData,
		phase: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	if catalog == null:
		return out
	for def: CampResidentDef in catalog.residents:
		if is_present(def, data, phase):
			out.append(def.resident_id)
	return out


# --- the city after the boss (section 4.4) ---

## True once the Tax Collector is beaten.
static func boss_beaten(data: SaveData) -> bool:
	return data != null and data.flag(QuestGate.BOSS_FLAG)


## True once *Overtime* is done.
static func overtime_done(data: SaveData) -> bool:
	return data != null and QuestState.new(data.quests).is_done(OVERTIME_QUEST)


## Crier Pettibone is in the city: after the boss.
static func crier_shown(data: SaveData) -> bool:
	return boss_beaten(data)


## He sleeps on his bench: after *Overtime*.
static func crier_asleep(data: SaveData) -> bool:
	return crier_shown(data) and overtime_done(data)


## Who calls a phase change: nobody before the boss, Pettibone after it, the
## Tally's bells after *Overtime*.
static func phase_caller(data: SaveData) -> Caller:
	if not boss_beaten(data):
		return Caller.NONE
	return Caller.BELLS if overtime_done(data) else Caller.CRIER


## What Pettibone shouts for [param phase]: "DAY!" or "NIGHT!".
static func call_text(phase: StringName) -> String:
	return "NIGHT!" if DayPhase.is_night(phase) else "DAY!"


## True when the Whipple reveal should play now: the bridge started lowering
## during play and it has not played before.
static func reveal_due(data: SaveData) -> bool:
	return data == null or not data.flag(WHIPPLE_REVEAL_FLAG)


## Once the bridge is down, every coachman admits there are seven of them.
static func coachmen_admit_seven(data: SaveData) -> bool:
	return data != null and data.flag(BRIDGE_FLAG)


# --- the #34 hero ---

## [param n] in words with a capital first letter ("Thirty-four"), for 0 to
## 999; larger numbers as digits.
static func number_words(n: int) -> String:
	if n < 0 or n > 999:
		return str(n)
	var w: String = _words(n)
	return w.substr(0, 1).to_upper() + w.substr(1)


static func _words(n: int) -> String:
	if n < 20:
		return _ONES[n]
	if n < 100:
		var t: String = _TENS[n / 10]
		return t if n % 10 == 0 else "%s-%s" % [t, _ONES[n % 10]]
	var h: String = "%s hundred" % _ONES[n / 100]
	return h if n % 100 == 0 else "%s and %s" % [h, _words(n % 100)]


## The #34 hero's line: "...Thirty-four." with the real number.
static func tobin_line(kill_number: int) -> String:
	return "...%s." % number_words(kill_number)
