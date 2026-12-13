class_name QuestStageDef
extends Resource
## One stage of a [QuestDef]: one objective, then what completing it does.
## Slice 3 plan section 4.8. Rewards are only ever paid by QuestRules
## (chunk 8) from this data, never by dialogue (section 3 rule 2).

## TALK npc id, REACH area id, CLEAR cluster id, COLLECT item id,
## DEFEAT boss id, FLAG flag name; all go in [member target_id].
enum Objective { TALK, REACH, CLEAR, COLLECT, DEFEAT, FLAG }

@export var objective: Objective = Objective.TALK
@export var target_id: StringName = &""
## The stage's line on the Campfire Ledger's Errands page.
@export var short_text: String = ""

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
