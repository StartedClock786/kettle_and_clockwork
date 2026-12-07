class_name QuestDef
extends Resource
## A quest: an id, a name and its stages, run in order. Slice 3 plan
## section 4.8. QuestState (chunk 8) saves the progress; this is only data.

@export var quest_id: StringName = &""
@export var display_name: String = ""
@export var stages: Array[QuestStageDef] = []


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
	# Items the player can hold by the time each stage completes: given by an
	# earlier stage or collected by a COLLECT stage up to this one.
	var held: Array[StringName] = []
	for i: int in stages.size():
		var s: QuestStageDef = stages[i]
		var where: String = "%s stage %d" % [label, i]
		if s == null:
			problems.append("%s: missing" % where)
			continue
		if s.target_id == &"":
			problems.append("%s: %s objective without a target" % [where,
					QuestStageDef.objective_name(s.objective)])
		if s.short_text.strip_edges() == "":
			problems.append("%s: empty Errands text" % where)
		if s.reward_cores < 0 or s.reward_shards < 0:
			problems.append("%s: negative reward" % where)
		if s.recruit_hero != &"" and not known_heroes.is_empty() \
				and not known_heroes.has(s.recruit_hero):
			problems.append("%s: recruits unknown hero '%s'" % [where, s.recruit_hero])
		if s.objective == QuestStageDef.Objective.COLLECT and not held.has(s.target_id):
			held.append(s.target_id)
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
