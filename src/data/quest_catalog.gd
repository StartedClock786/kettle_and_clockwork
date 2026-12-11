class_name QuestCatalog
extends Resource
## Every quest the game knows (Slice 3 plan section 4.8). GameState builds
## its QuestRules from [code]quest_catalog.tres[/code]. A saved quest whose
## id is not listed here is kept in the save but never runs.

@export var quests: Array[QuestDef] = []


## The quest with [param quest_id], or null.
func quest(quest_id: StringName) -> QuestDef:
	for q: QuestDef in quests:
		if q != null and q.quest_id == quest_id:
			return q
	return null
