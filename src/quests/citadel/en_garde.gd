class_name EnGarde
extends RefCounted
## *En Garde, En Gaol* (Slice 4 plan section 4.8 quest 8; Side Quests doc,
## Side Quest 7). Duelist-locked: it starts only once the Duelist is
## recruited (or recruited as an F1 stand-in, [QuestGate]). The quest itself
## is data ([code]quest_en_garde.tres[/code], run by QuestRules):
##
## - Stage 0, TALK Maestro Florian Pointe in the Tax Arena pit (Gilded
##   Heights), fending off militia with a licensed soup ladle. Herald
##   Trumpington explains the buy-out rule. Before the Duelist joins,
##   Florian is there with his "not now" line.
## - Stage 1, FLAG [constant PARDONED]: the bouts. Herald Trumpington calls
##   each bout ([EnGardeArena]): **the Tithe Twins**, **Brother Pungent**,
##   **Sir Brassbottom** (quest enemies). Three routes end it, same reward:
##   - **Fight:** win the three bouts ([constant BOUTS], saved);
##   - **Crowd:** fill the Applause Meter ([ApplauseMeter]) in any bout:
##     the nobles pardon him on the spot, the remaining bouts are skipped;
##   - **Duel** (stand-in, tagged [code]hero_standin[/code]): before bout 1
##     the Duelist (or F1 Pretend active) invokes the Right of Challenge at
##     the rulebook and fights Sir Brassbottom alone, who salutes before
##     every attack.
##   The route is saved as a flag ([method route_flag]) for the ending.
## - Stage 2, TALK Florian: the pardon read out, the rapier back, the
##   flourish; the ending follows the route; 1 Core. Florian leaves for
##   camp (his piste and his shut stall, chunk 4).
##
## Pure data and rules (no Node).

const QUEST: StringName = &"quest_en_garde"
const DIALOGUE: String = "res://dialogue/citadel/en_garde.dialogue"
const FLORIAN: StringName = &"florian"
const HERALD: StringName = &"herald_trumpington"
## The FLAG that ends the bouts stage (any route).
const PARDONED: StringName = &"florian_pardoned"
## Bouts won on the Fight route (saved, section 4.12 counters).
const BOUTS: StringName = &"en_garde_bouts"
## The hero the quest waits for.
const DUELIST: StringName = &"duelist"

## Stage indices.
const OFFER_STAGE: int = 0
const BOUTS_STAGE: int = 1
const PARDON_STAGE: int = 2
const STAGE_COUNT: int = 3

## The bouts, in order (index = bout).
const TWINS: int = 0
const PUNGENT: int = 1
const BRASSBOTTOM: int = 2
const BOUT_COUNT: int = 3
const BOUT_NAMES: Array[String] = ["The Tithe Twins", "Brother Pungent", "Sir Brassbottom"]
const BOUT_CALLS: Array[String] = ["BOUT ONE", "BOUT TWO", "BOUT THREE"]

## The three ways out (same reward).
const FIGHT: StringName = &"fight"
const CROWD: StringName = &"crowd"
const DUEL: StringName = &"duel"
const ROUTES: Array[StringName] = [FIGHT, CROWD, DUEL]
const ROUTE_PREFIX: String = "en_garde_route_"


static func stage(data: SaveData) -> int:
	return QuestState.new(data.quests).stage(QUEST) if data != null else -1


static func is_done(data: SaveData) -> bool:
	return data != null and QuestState.new(data.quests).is_done(QUEST)


static func has_started(data: SaveData) -> bool:
	return data != null and (is_done(data) or QuestState.new(data.quests).is_active(QUEST))


## True while [param index] is the current stage of the running quest.
static func stage_runs(data: SaveData, index: int) -> bool:
	if data == null or is_done(data):
		return false
	var qs := QuestState.new(data.quests)
	return qs.is_active(QUEST) and qs.stage(QUEST) == index


## True while the bouts run (stage 1): Herald Trumpington calls them.
static func bouts_run(data: SaveData) -> bool:
	return stage_runs(data, BOUTS_STAGE)


## Bouts won on the Fight route so far (saved).
static func bouts_won(data: SaveData) -> int:
	return clampi(data.counter(BOUTS), 0, BOUT_COUNT) if data != null else 0


## The bout the Herald calls next, or -1 when none is left (or the bouts
## stage does not run).
static func next_bout(data: SaveData) -> int:
	if not bouts_run(data):
		return -1
	var n: int = bouts_won(data)
	return n if n < BOUT_COUNT else -1


## True when the Right of Challenge may be invoked: the bouts stage runs and
## no bout is won yet ("before Bout 1"). The hero check is the rulebook's.
static func challenge_open(data: SaveData) -> bool:
	return bouts_run(data) and bouts_won(data) == 0


## The saved flag that records [param route].
static func route_flag(route: StringName) -> StringName:
	return StringName(ROUTE_PREFIX + String(route))


## The route the pardon came by, or empty before it.
static func route(data: SaveData) -> StringName:
	if data == null:
		return &""
	for r: StringName in ROUTES:
		if data.flag(route_flag(r)):
			return r
	return &""


## True once Florian is pardoned (stage 2 or done).
static func pardoned(data: SaveData) -> bool:
	return is_done(data) or stage(data) >= PARDON_STAGE


## True while Florian is in the arena (until the quest is done: then he is
## at camp).
static func florian_in_arena(data: SaveData) -> bool:
	return not is_done(data)


## A Fight-route bout is won: the count goes up (saved); the third pardons
## him. Returns true when the count went up. Nothing outside the bouts
## stage, and never past the third.
static func win_bout(rules: QuestRules, bout: int) -> bool:
	if rules == null:
		return false
	var data: SaveData = rules.data
	if not bouts_run(data) or bout != bouts_won(data):
		return false
	rules.set_count(BOUTS, bouts_won(data) + 1)
	if bouts_won(rules.data) >= BOUT_COUNT:
		pardon(rules, FIGHT)
	return true


## The pardon by [param route]: its flag, then [constant PARDONED] (the
## FLAG event that ends the bouts stage). Once only, and only while the
## bouts run. Returns true when it pardoned him now.
static func pardon(rules: QuestRules, p_route: StringName) -> bool:
	if rules == null or not ROUTES.has(p_route) or not bouts_run(rules.data):
		return false
	rules.data.set_flag(route_flag(p_route), true)
	rules.data.set_flag(PARDONED, true)
	rules.notify(QuestStageDef.Objective.FLAG, PARDONED)
	return true
