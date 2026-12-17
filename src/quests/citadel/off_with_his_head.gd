class_name OffWithHisHead
extends RefCounted
## *Off With His Head (Allegedly)*, the third stamp quest (Slice 4 plan
## section 4.8 quest 3; Side Quests doc, Side Quest 3). The quest itself is
## data ([code]quest_off_with_his_head.tres[/code], run by QuestRules):
##
## - Stage 0, TALK Headsman Dimble at the scaffold (Garrison Steps, by day).
## - Stage 1, HAVE_ALL the three props, in any order: the head-sized
##   [constant CABBAGE] (a [QuestProp] guarded by the Kitchen Garden,
##   Outer Ward C2), the [constant JAM] (guarded by the Evidence Yard,
##   Garrison Steps C3) and the [constant KEY] (wound into a Clockwork
##   Sentry on the Outer Ward's west battlements, a quest enemy that stands
##   only while this stage runs; [QuestEnemySpawner]).
## - Stage 2, COUNT [constant SHOW_ACTIONS] = 4: the show ([ScaffoldShow],
##   [ClipboardWatch]); the slip's [constant STAMP] stamp ("QUOTA MET",
##   through StampBook, only while it has room).
## - Stage 3, TALK Dimble (come round from his faint): the cause of death on
##   the certificate, "Cabbage", "Natural Causes" or "Paperwork" (a flavour
##   choice, set by dialogue, framed above his block); 1 Core either way.
##
## The show's progress is the saved counter [constant SHOW_ACTIONS] (actions
## done); a catch sets it back to 0. Pure data and rules (no Node).

const QUEST: StringName = &"quest_off_with_his_head"
const DIALOGUE: String = "res://dialogue/citadel/off_with_his_head.dialogue"
const DIMBLE: StringName = &"dimble"
const STAMP: StringName = StampBook.OFF_WITH_HIS_HEAD

## The props (key items).
const CABBAGE: StringName = &"cabbage"
const JAM: StringName = &"raspberry_jam"
const KEY: StringName = &"trapdoor_key"
const PROPS: Array[StringName] = [CABBAGE, JAM, KEY]
## The clusters guarding the cabbage and the jam.
const CABBAGE_GUARD: StringName = &"outer_ward_c2"
const JAM_GUARD: StringName = &"garrison_c3"

## The show's COUNT counter: actions done.
const SHOW_ACTIONS: StringName = &"show_actions"
const ACTION_COUNT: int = 4

## Stage indices.
const PROBLEM_STAGE: int = 0
const PROPS_STAGE: int = 1
const SHOW_STAGE: int = 2
const CERTIFICATE_STAGE: int = 3
const STAGE_COUNT: int = 4

## The certificate's flavour choice.
const CABBAGE_CAUSE: StringName = &"cabbage"
const NATURAL_CAUSES: StringName = &"natural_causes"
const PAPERWORK: StringName = &"paperwork"
const CAUSES: Array[StringName] = [CABBAGE_CAUSE, NATURAL_CAUSES, PAPERWORK]
## What the frame above the block reads for each.
const CAUSE_TEXT: Dictionary = {
	&"cabbage": "Cabbage",
	&"natural_causes": "Natural Causes",
	&"paperwork": "Paperwork",
}

## Heroes with a stage gag (plan section 4.8: the Brute flexes and the crowd
## looks away; the Vampire's last rites make it weep). The Gunslinger has
## none in the script.
const GAG_HEROES: Array[StringName] = [&"brute", &"vampire"]


static func stage(data: SaveData) -> int:
	return QuestState.new(data.quests).stage(QUEST) if data != null else -1


static func is_done(data: SaveData) -> bool:
	return data != null and QuestState.new(data.quests).is_done(QUEST)


## True while the show runs (stage 2).
static func show_runs(data: SaveData) -> bool:
	return not is_done(data) and stage(data) == SHOW_STAGE


## True while the props are wanted (stage 1).
static func props_wanted(data: SaveData) -> bool:
	return not is_done(data) and stage(data) == PROPS_STAGE


## True from the moment the show is over (the stamp and the faint) to the
## end: stage 3 or done.
static func show_over(data: SaveData) -> bool:
	return is_done(data) or stage(data) >= CERTIFICATE_STAGE


## Actions done in the show (the saved counter, 0 to 4).
static func actions_done(data: SaveData) -> int:
	if data == null:
		return 0
	if show_over(data):
		return ACTION_COUNT
	return clampi(data.counter(SHOW_ACTIONS), 0, ACTION_COUNT)


## A fresh watch for the show at its saved progress, on the live tuning
## ([param tuning] a [QuestMinigameTuning], or the defaults when null).
static func watch(data: SaveData, tuning: QuestMinigameTuning = null) -> ClipboardWatch:
	var t: QuestMinigameTuning = tuning if tuning != null else QuestMinigameTuning.new()
	return ClipboardWatch.new(t.clip_down, t.clip_up, actions_done(data))


## True when [param hero] has a stage gag.
static func has_gag(hero: StringName) -> bool:
	return GAG_HEROES.has(hero)


## An Interact at the spot of [param action] through [param rules] (the
## live QuestRules) and [param w] (the show's watch): only while the show
## runs. A done action or a catch is saved in the counter, so the fourth
## completes the stage. Returns the result (UNKNOWN when the show is not
## running).
static func act(rules: QuestRules, w: ClipboardWatch, action: StringName) -> ClipboardWatch.Result:
	if rules == null or w == null or not show_runs(rules.data):
		return ClipboardWatch.Result.UNKNOWN
	var result: ClipboardWatch.Result = w.act(action)
	if result == ClipboardWatch.Result.DONE or result == ClipboardWatch.Result.CAUGHT:
		rules.set_count(SHOW_ACTIONS, w.done)
	return result


## The certificate's saved cause, or empty.
static func cause(data: SaveData) -> StringName:
	if data == null:
		return &""
	for c: StringName in CAUSES:
		if data.flag(QuestRules.choice_flag(QUEST, c)):
			return c
	return &""
