class_name Kill34
extends RefCounted
## *Kill #34* (Slice 4 plan section 4.8 quest 4; Side Quests doc, Side Quest
## 2). The quest itself is data ([code]quest_kill_34.tres[/code], run by
## QuestRules): six TALK stages. It can start once Tobin is tagged
## ([MilitiaLog], start rule [code]tobin_tagged[/code]). The people are
## [Nell] at the barracks gate (night) and the four [Kill34Clue]s in the
## Garrison interiors. This holds the ids they and the tests share, and the
## world's reading of the ending.
##
## - Stage 0, Nell: the lunch pail.
## - Stage 1, the roster at the Barracks ("Status: pending").
## - Stage 2, the Infirmary's orderly.
## - Stage 3, the helmet at the Lost & Found (the dent of the hero who
##   killed him, his line if that hero is active).
## - Stage 4, the Quartermaster: the pay envelope, 1 Core.
## - Stage 5, Nell again: the truth or a lie (a flavour choice,
##   [code]choice_kill_34_truth[/code] / [code]choice_kill_34_lie[/code], set
##   by dialogue). Truth: Nell goes home and Mara Ashe walks Garrison patrol
##   P1 as one of its Walkers ([MilitiaWatch]). Lie: Nell waits at the gate
##   in both phases from then on, her pail rusty once the bridge is down.
##
## Pure data (no Node).

const QUEST: StringName = MilitiaLog.QUEST
const DIALOGUE: String = "res://dialogue/citadel/kill_34.dialogue"
const NELL: StringName = &"nell"
const ROSTER: StringName = &"barracks_roster"
const ORDERLY: StringName = &"infirmary_orderly"
const HELMET: StringName = &"lost_found_helmet"
const QUARTERMASTER: StringName = &"quartermaster"

## Stage indices.
const PAIL_STAGE: int = 0
const ROSTER_STAGE: int = 1
const ORDERLY_STAGE: int = 2
const HELMET_STAGE: int = 3
const ENVELOPE_STAGE: int = 4
const RETURN_STAGE: int = 5
const STAGE_COUNT: int = 6

## The return's flavour choice.
const TRUTH: StringName = &"truth"
const LIE: StringName = &"lie"
const OPTIONS: Array[StringName] = [TRUTH, LIE]

## Mara Ashe: the patrol she joins and her nameplate.
const MARA_PATROL: StringName = &"garrison_p1"
const MARA_NAMEPLATE: String = "M. ASHE"


static func is_done(data: SaveData) -> bool:
	return data != null and QuestState.new(data.quests).is_done(QUEST)


## The return's saved choice, or empty.
static func choice(data: SaveData) -> StringName:
	if data == null:
		return &""
	for o: StringName in OPTIONS:
		if data.flag(QuestRules.choice_flag(QUEST, o)):
			return o
	return &""


## True once the quest is done with the truth told: Nell has gone home and
## her mother has enlisted.
static func mara_enlisted(data: SaveData) -> bool:
	return is_done(data) and choice(data) == TRUTH


## True when Nell stands at the gate in [param phase]: every night until
## the quest ends; after a lie, day and night for good; after the truth,
## never again.
static func nell_shows(data: SaveData, phase: StringName) -> bool:
	if is_done(data):
		return choice(data) != TRUTH
	return phase == DayPhase.NIGHT


## Nell's phases as a [enum DayPhase.Show]: both after a lie, else night.
static func nell_show(data: SaveData) -> DayPhase.Show:
	if is_done(data) and choice(data) == LIE:
		return DayPhase.Show.BOTH
	return DayPhase.Show.NIGHT


## True once the pail has rusted: she lied to, and the bridge is down
## (the late game).
static func pail_rusty(data: SaveData) -> bool:
	return is_done(data) and choice(data) == LIE and data.flag(ResidentRules.BRIDGE_FLAG)
