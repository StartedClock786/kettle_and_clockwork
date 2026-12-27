class_name QuestStageDef
extends Resource
## One stage of a [QuestDef]: one objective, then what completing it does.
## Slice 3 plan section 4.8. Rewards are only ever paid by QuestRules
## (chunk 8) from this data, never by dialogue (section 3 rule 2).

## TALK npc id, REACH area id, CLEAR cluster id, COLLECT item id,
## DEFEAT boss id, FLAG flag name; all go in [member target_id].
## Slice 4 (plan section 3 rule 3) adds, at the end so saved data keeps its
## numbers: HAVE_ALL (every key item in [member target_items] held, in any
## order) and COUNT (the counter named by [member target_id] reaches
## [member target_count]).
enum Objective { TALK, REACH, CLEAR, COLLECT, DEFEAT, FLAG, HAVE_ALL, COUNT }

## How far the Guide helps with this stage (Slice 5.5 plan section 4.4): to the
## person or thing itself, to the edge of a district, or to the room; never to
## the solution of a puzzle.
enum GuideMode { SPOT, AREA, PLACE }

@export var objective: Objective = Objective.TALK
@export var target_id: StringName = &""
## HAVE_ALL only: the key items that must all be held.
@export var target_items: Array[StringName] = []
## COUNT only: the counter value that completes the stage.
@export var target_count: int = 0
## The stage's line on the Campfire Ledger's Errands page.
@export var short_text: String = ""

@export_group("Guide")
@export var guide_mode: GuideMode = GuideMode.SPOT
## Where to go; several when there is more than one thing to do.
@export var guide_goals: Array[GuideGoal] = []
## When it can be done.
@export var guide_phase: DayPhase.Show = DayPhase.Show.BOTH
## The hero who must be in the party, or empty.
@export var guide_hero: StringName = &""

@export_group("On complete")
@export var set_flags: Array[StringName] = []
## Flags turned off (a world change undone, such as the falls running again
## after the Vampire's rescue). Not an event.
@export var clear_flags: Array[StringName] = []
@export var give_items: Array[StringName] = []
@export var take_items: Array[StringName] = []
@export var reward_cores: int = 0
@export var reward_shards: int = 0
## Stamp source id given through StampBook; empty for none.
@export var reward_stamp: StringName = &""
## Hero id added to the roster; empty for none.
@export var recruit_hero: StringName = &""


static func objective_name(o: Objective) -> String:
	return String(Objective.keys()[o])
