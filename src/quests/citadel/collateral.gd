class_name Collateral
extends RefCounted
## *Collateral*, the first stamp quest (Slice 4 plan section 4.8 quest 1;
## Side Quests doc, Side Quest 6). The quest itself is data
## ([code]quest_collateral.tres[/code], run by QuestRules): four TALK stages,
## Edmund, the Matron, Ivy, Edmund again. The people are [Edmund] (Baker's
## Row, by day), [WardMatron], [WardIvy] and the [WardLedger] in the
## Collateral Ward. This holds the ids they and the tests share.
##
## - Stage 0, Edmund: the key item [constant LOAF].
## - Stage 1, the Matron, who reads the ledger.
## - Stage 2, Ivy at her window: the slip's [constant STAMP] stamp (through
##   StampBook, only while it has room), the loaf taken, [constant LEFT_FLAG]
##   set: she walks out of the Ward and her window stays empty.
## - Stage 3, Edmund again: tell him or not (a flavour choice,
##   [code]choice_collateral_tell[/code] / [code]choice_collateral_dont_tell[/code],
##   set by dialogue); 1 Core either way. Ivy lives at camp from then on
##   (CampResidents, resident [code]ivy[/code]).
##
## Pure data (no Node).

const QUEST: StringName = &"quest_collateral"
const DIALOGUE: String = "res://dialogue/citadel/collateral.dialogue"
const EDMUND: StringName = &"edmund"
const MATRON: StringName = &"ward_matron"
const IVY: StringName = &"ivy"
const LEDGER: StringName = &"ward_ledger"
const LOAF: StringName = &"edmunds_loaf"
const STAMP: StringName = StampBook.COLLATERAL
## Set when Ivy's stage completes: she has left the Ward for good.
const LEFT_FLAG: StringName = &"ivy_left_ward"
## The Collateral Ward's scene id.
const WARD: StringName = &"collateral_ward"

## Stage indices.
const LOAF_STAGE: int = 0
const WARD_STAGE: int = 1
const WINDOW_STAGE: int = 2
const RETURN_STAGE: int = 3
const STAGE_COUNT: int = 4

## The return's flavour choice.
const TELL: StringName = &"tell"
const DONT_TELL: StringName = &"dont_tell"
const OPTIONS: Array[StringName] = [TELL, DONT_TELL]


## True while Ivy still works her window (until her stage completes).
static func ivy_at_window(data: SaveData) -> bool:
	return data == null or not data.flag(LEFT_FLAG)


## The return's saved choice, or empty.
static func choice(data: SaveData) -> StringName:
	if data == null:
		return &""
	for o: StringName in OPTIONS:
		if data.flag(QuestRules.choice_flag(QUEST, o)):
			return o
	return &""
