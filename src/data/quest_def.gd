class_name QuestDef
extends Resource
## A quest: an id, a name and its stages, run in order. Slice 3 plan
## section 4.8. QuestState (chunk 8) saves the progress; this is only data.

@export var quest_id: StringName = &""
@export var display_name: String = ""
@export var stages: Array[QuestStageDef] = []
## A main quest: first in the Quest Log, and followed next when the followed
## quest ends (Slice 5.5 plan section 2 rows 8 and 9).
@export var main: bool = false
## What must hold before the quest can start (Slice 4 plan section 3 rule
## 2), or null for none.
@export var start_conditions: QuestStartConditions = null
## No "?" over its giver, because finding the start is part of the quest
## (Slice 5.5 plan section 2 row 17).
@export var unmarked: bool = false

## Named kill rules a start condition may use (Slice 4: Kill #34's Tobin).
const KILL_RULES: Array[StringName] = [&"tobin_tagged"]


## Who starts it when talked to, or empty when no talk does: the first step's
## TALK target, or for a FLAG that a talk sets, the one its first goal names.
func giver() -> StringName:
	if stages.is_empty() or stages[0] == null:
		return &""
	var first: QuestStageDef = stages[0]
	match first.objective:
		QuestStageDef.Objective.TALK:
			return first.target_id
		QuestStageDef.Objective.FLAG:
			if not first.guide_goals.is_empty() and first.guide_goals[0] != null:
				return first.guide_goals[0].node
	return &""


## One line per problem; empty when the quest is valid. [param known_heroes]
## are the hero ids a recruit reward may name.
func validate(known_heroes: Array[StringName] = []) -> PackedStringArray:
	var problems: PackedStringArray = []
	var label: String = String(quest_id) if quest_id != &"" else "(no id)"
	if quest_id == &"":
		problems.append("%s: empty quest id" % label)
	if display_name.strip_edges() == "":
		problems.append("%s: empty name" % label)
	if stages.is_empty():
		problems.append("%s: no stages" % label)
	if start_conditions != null and start_conditions.kill_rule != &"" \
			and not KILL_RULES.has(start_conditions.kill_rule):
		problems.append("%s: unknown kill rule '%s'" % [label, start_conditions.kill_rule])
	# Items the player can hold by the time each stage completes: given by an
	# earlier stage or collected by a COLLECT stage up to this one.
	var held: Array[StringName] = []
	for i: int in stages.size():
		var s: QuestStageDef = stages[i]
		var where: String = "%s stage %d" % [label, i]
		if s == null:
			problems.append("%s: missing" % where)
			continue
		if s.objective == QuestStageDef.Objective.HAVE_ALL:
			if s.target_items.is_empty() or s.target_items.has(&""):
				problems.append("%s: HAVE_ALL objective without items" % where)
		elif s.target_id == &"":
			problems.append("%s: %s objective without a target" % [where,
					QuestStageDef.objective_name(s.objective)])
		if s.objective == QuestStageDef.Objective.COUNT and s.target_count < 1:
			problems.append("%s: COUNT objective with a target count below 1" % where)
		if s.short_text.strip_edges() == "":
			problems.append("%s: empty Errands text" % where)
		if s.reward_cores < 0 or s.reward_shards < 0:
			problems.append("%s: negative reward" % where)
		if s.recruit_hero != &"" and not known_heroes.is_empty() \
				and not known_heroes.has(s.recruit_hero):
			problems.append("%s: recruits unknown hero '%s'" % [where, s.recruit_hero])
		for goal: GuideGoal in s.guide_goals:
			var wrong: String = goal.problem(s.guide_mode) if goal != null else "missing goal"
			if wrong != "":
				problems.append("%s: %s" % [where, wrong])
		if s.objective == QuestStageDef.Objective.COLLECT and not held.has(s.target_id):
			held.append(s.target_id)
		if s.objective == QuestStageDef.Objective.HAVE_ALL:
			for item: StringName in s.target_items:
				if item != &"" and not held.has(item):
					held.append(item)
		for item: StringName in s.take_items:
			if not held.has(item):
				problems.append("%s: takes '%s', which the quest never gives or collects" % [where, item])
			held.erase(item)
		for item: StringName in s.give_items:
			if item == &"":
				problems.append("%s: gives an empty item id" % where)
			elif not held.has(item):
				held.append(item)
	return problems
