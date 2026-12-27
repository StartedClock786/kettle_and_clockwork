class_name GuideGoal
extends Resource
## One place a quest step wants the player to go (Slice 5.5 plan section 3
## rule 1). It names things by id and never holds a position (rule 2): people
## move, so the live scene says where [member node] is.
##
## A step may have several goals (three props, three stamps). A goal that is
## finished ([method is_done]), or whose turn has not come, is left out
## ([method is_open]).

## The scene it is in ([constant WorldMap.SCENES]).
@export var scene: StringName = &""
## The person or thing in that scene: an npc, item, cluster or prop id. Empty
## when the goal is the room itself or a whole district.
@export var node: StringName = &""
## The district it is in, also for a building's inside: the Quest Log names it.
## An AREA step leads to its edge.
@export var district: StringName = &""

@export_group("Finished when")
## This key item is held.
@export var done_item: StringName = &""
## This flag is set.
@export var done_flag: StringName = &""
## This stamp is on the Appointment Slip (a [StampBook] source).
@export var done_stamp: StringName = &""
## Bit [member done_bit] of this saved counter is set.
@export var done_mask: StringName = &""
@export var done_bit: int = 0
## The saved counter [member count_id] is at [member count_done] or more.
@export var count_id: StringName = &""
@export var count_done: int = 0

@export_group("Only from")
## ... and only once that counter is at this.
@export var count_from: int = 0
## Only once all these key items are held.
@export var after_items: Array[StringName] = []

@export_group("")
## While this quest is active, its own current step is the goal instead (the
## stamp quests, plan section 2 row 12).
@export var quest: StringName = &""


func is_done(data: SaveData) -> bool:
	if done_item != &"" and data.key_items.has(done_item):
		return true
	if done_flag != &"" and data.flag(done_flag):
		return true
	if done_stamp != &"":
		for source: StringName in data.stamps:
			if StampBook.canonical(source) == done_stamp:
				return true
	if count_id != &"" and data.counter(count_id) >= count_done:
		return true
	return done_mask != &"" and (data.counter(done_mask) & (1 << done_bit)) != 0


## True while there is something to do here: its turn has come and it is not
## finished.
func is_open(data: SaveData) -> bool:
	if count_id != &"" and data.counter(count_id) < count_from:
		return false
	for item: StringName in after_items:
		if not data.key_items.has(item):
			return false
	return not is_done(data)


## What is wrong with this goal in a step of [param mode], or "" when it is
## fine. Whether [member node] is really in the scene is a scene test.
func problem(mode: QuestStageDef.GuideMode) -> String:
	if not WorldMap.has_scene(scene):
		return "goal in unknown scene '%s'" % scene
	if district != &"" and not WorldMap.DISTRICTS.has(district):
		return "goal in unknown district '%s'" % district
	if done_bit < 0:
		return "goal with a negative bit"
	if count_id != &"" and (count_from < 0 or count_done <= count_from):
		return "goal with an empty count range"
	match mode:
		QuestStageDef.GuideMode.SPOT:
			if node == &"":
				return "SPOT goal without a node"
		QuestStageDef.GuideMode.AREA:
			if district == &"":
				return "AREA goal without a district"
		QuestStageDef.GuideMode.PLACE:
			if node == &"" and not WorldMap.is_interior(scene):
				return "PLACE goal outdoors without a node"
	return ""
