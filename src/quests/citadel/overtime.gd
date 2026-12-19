class_name Overtime
extends RefCounted
## *Overtime* (Slice 4 plan section 4.8 quest 10; Side Quests doc, Citadel
## Side Quest 10). Engineer-locked and after the boss: it starts only once
## the Clockwork Engineer is recruited (or recruited as an F1 stand-in,
## [QuestGate]) and the Tax Collector is beaten. The quest itself is data
## ([code]quest_overtime.tres[/code], run by QuestRules):
##
## - Stage 0, TALK Crier Pettibone on the Grand Stair. Before the quest can
##   start he only croaks the hours (his own [code]pettibone.dialogue[/code]).
## - Stage 1, TALK the hatch behind the gears in the Great Tally Works
##   ([constant HATCH]): it opens into the bell train room
##   ([method hatch_open], a gate to the room from then on).
## - Stage 2, COUNT [constant REPAIRS] = 3: the Drive Wheel, the Escapement
##   and the Hammer Line, in any order. Built as **stand-ins** (tagged
##   [code]hero_standin[/code]): one Interact each by the Engineer (the
##   rig's hero, F1 Pretend active counts) ([method repair]). Which are done
##   is saved beside the count ([constant REPAIR_MASK]). The first touch of
##   a gear wakes the room's three Clockwork Sentries.
## - Stage 3, TALK Pettibone: the bells ring; the chime choice
##   ([constant CHOICES], flavour only); 1 Core. From then on the bells call
##   the phase and he sleeps on his bench ([ResidentRules]), and the
##   Engineer's bell hammer is at camp.
##
## Pure data and rules (no scene objects).

const QUEST: StringName = &"quest_overtime"
const DIALOGUE: String = "res://dialogue/citadel/overtime.dialogue"
const PETTIBONE: StringName = &"pettibone"
const HATCH: StringName = &"tally_hatch"
## The hero the quest waits for (and the one who repairs).
const ENGINEER: StringName = &"engineer"

## The COUNT stage's counter (repairs done) and the mask of which.
const REPAIRS: StringName = &"bell_repairs"
const REPAIR_MASK: StringName = &"bell_repair_mask"

## Stage indices.
const OFFER_STAGE: int = 0
const HATCH_STAGE: int = 1
const REPAIRS_STAGE: int = 2
const RETURN_STAGE: int = 3
const STAGE_COUNT: int = 4

## The three repairs (bit index = order in [constant REPAIR_IDS]).
const DRIVE_WHEEL: int = 0
const ESCAPEMENT: int = 1
const HAMMER_LINE: int = 2
const REPAIR_COUNT: int = 3
const REPAIR_IDS: Array[StringName] = [&"drive_wheel", &"escapement", &"hammer_line"]
const REPAIR_NAMES: Array[String] = ["Drive Wheel", "Escapement", "Hammer Line"]

## The chime choice (flavour only): the old Citadel hour chime or the
## Kettle tune.
const CITADEL_CHIME: StringName = &"citadel"
const KETTLE_TUNE: StringName = &"kettle"
const CHOICES: Array[StringName] = [CITADEL_CHIME, KETTLE_TUNE]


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


## True while the repairs stage runs.
static func repairs_run(data: SaveData) -> bool:
	return stage_runs(data, REPAIRS_STAGE)


## True once the hatch is open (the repairs stage reached, or the quest
## done): the gate to the bell train works from then on.
static func hatch_open(data: SaveData) -> bool:
	return is_done(data) or stage(data) >= REPAIRS_STAGE


## True once the bells ring again (every repair done: the return stage, or
## the quest done).
static func bells_ringing(data: SaveData) -> bool:
	return is_done(data) or stage(data) >= RETURN_STAGE


## The saved mask of repairs done (bit n = [constant REPAIR_IDS][n]).
static func mask(data: SaveData) -> int:
	return data.counter(REPAIR_MASK) if data != null else 0


static func is_repaired(data: SaveData, which: int) -> bool:
	if which < 0 or which >= REPAIR_COUNT:
		return false
	if bells_ringing(data):
		return true
	return mask(data) & (1 << which) != 0


## True when [param hero] (the rig's hero; F1 Pretend active counts) may
## make a repair: the Engineer.
static func can_repair(hero: StringName) -> bool:
	return hero == ENGINEER


## Makes repair [param which]: once each, only while the repairs stage
## runs. Sets its bit and the stage's COUNT to the number done (the third
## completes the stage). True when it was made now.
static func repair(rules: QuestRules, which: int) -> bool:
	if rules == null or which < 0 or which >= REPAIR_COUNT:
		return false
	var data: SaveData = rules.data
	if not repairs_run(data) or mask(data) & (1 << which) != 0:
		return false
	var m: int = mask(data) | (1 << which)
	data.set_counter(REPAIR_MASK, m)
	rules.set_count(REPAIRS, repairs_done(m))
	return true


## The number of repairs in [param m].
static func repairs_done(m: int) -> int:
	var n: int = 0
	for i: int in REPAIR_COUNT:
		if m & (1 << i) != 0:
			n += 1
	return n


## The chime chosen ([constant CHOICES]), or empty before the choice.
static func chime(data: SaveData) -> StringName:
	if data == null:
		return &""
	for c: StringName in CHOICES:
		if data.flag(QuestRules.choice_flag(QUEST, c)):
			return c
	return &""


## Pettibone's quest lines run (instead of his croak) while the quest has
## started and is not done, or [param can_start] says it may start now.
static func pettibone_runs_quest(data: SaveData, can_start: bool) -> bool:
	if is_done(data):
		return false
	return has_started(data) or can_start
