class_name DeathAndTaxes
extends RefCounted
## *Death and Taxes* (Slice 4 plan section 4.8 quest 5; Side Quests doc,
## Side Quest 4). The quest itself is data
## ([code]quest_death_and_taxes.tres[/code], run by QuestRules):
##
## - Stage 0, TALK the Reaper on the Grand Stair at the Gilded Heights
##   landing (by day): laid off, his scythe impounded, replaced by AME-1.
## - Stage 1, CLEAR [constant SQUAD]: "Nobody Dies". In the Impound Vault
##   Yard ([PendingZone]) enemies at 0 HP go pending ([PendingState]) and
##   must be knocked into a coffin cart or over the ledge; the stage's own
##   Pending Militia squad ([PendingSquad], four scarfed Walkers, quest
##   enemies) must all be finished.
## - Stage 2, DEFEAT [constant AME1]: the mini-boss in the Impound Vault
##   ([Ame1Arena], [Ame1], [DueTag]); the scythe comes off the rack (key
##   item [constant SCYTHE]).
## - Stage 3, TALK the Reaper: his scythe back (the key item taken), the
##   backlog drifts up; AME-1
##   is scrapped or taken on as an intern (a flavour choice,
##   [code]choice_death_and_taxes_scrap[/code] /
##   [code]choice_death_and_taxes_intern[/code], set by dialogue; the intern
##   follows his box at camp by day); 1 Core either way.
##
## Pure data and rules (no Node).

const QUEST: StringName = &"quest_death_and_taxes"
const DIALOGUE: String = "res://dialogue/citadel/death_and_taxes.dialogue"
const REAPER: StringName = &"reaper"
## The stage 1 squad's CLEAR id.
const SQUAD: StringName = &"pending_squad"
## AME-1's DEFEAT id.
const AME1: StringName = &"ame1"
## The key item AME-1's defeat gives (the Reaper's scythe, off the vault's
## rack) and the return takes.
const SCYTHE: StringName = &"reapers_scythe"

## Stage indices.
const LAID_OFF_STAGE: int = 0
const PENDING_STAGE: int = 1
const AME1_STAGE: int = 2
const RETURN_STAGE: int = 3
const STAGE_COUNT: int = 4

## The return's flavour choice.
const SCRAP: StringName = &"scrap"
const INTERN: StringName = &"intern"
const OPTIONS: Array[StringName] = [SCRAP, INTERN]

## The squad: four Walkers.
const SQUAD_SIZE: int = 4


static func stage(data: SaveData) -> int:
	return QuestState.new(data.quests).stage(QUEST) if data != null else -1


static func is_done(data: SaveData) -> bool:
	return data != null and QuestState.new(data.quests).is_done(QUEST)


## True while [param index] is the current stage of the running quest.
static func stage_runs(data: SaveData, index: int) -> bool:
	if data == null or is_done(data):
		return false
	var qs := QuestState.new(data.quests)
	return qs.is_active(QUEST) and qs.stage(QUEST) == index


## True while "Nobody Dies" holds in the yard (stage 1).
static func pending_runs(data: SaveData) -> bool:
	return stage_runs(data, PENDING_STAGE)


## True while AME-1 waits in the Impound Vault (stage 2).
static func ame1_runs(data: SaveData) -> bool:
	return stage_runs(data, AME1_STAGE)


## True once AME-1 is beaten (stage 3 or done): the Reaper has his scythe
## back.
static func scythe_back(data: SaveData) -> bool:
	return is_done(data) or stage(data) >= RETURN_STAGE


## The return's saved choice, or empty.
static func choice(data: SaveData) -> StringName:
	if data == null:
		return &""
	for o: StringName in OPTIONS:
		if data.flag(QuestRules.choice_flag(QUEST, o)):
			return o
	return &""
