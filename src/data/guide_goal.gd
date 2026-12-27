class_name GuideGoal
extends Resource
## One place a quest step wants the player to go (Slice 5.5 plan section 3
## rule 1). It names things by id and never holds a position (rule 2): people
## move, so the live scene says where [member node] is.
##
## A step may have several goals (three props, three stamps). A goal that is
## finished ([method is_done]) is left out.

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
	return done_mask != &"" and (data.counter(done_mask) & (1 << done_bit)) != 0


## What is wrong with this goal in a step of [param mode], or "" when it is
## fine. Whether [member node] is really in the scene is a scene test.
func problem(mode: QuestStageDef.GuideMode) -> String:
	if not WorldMap.has_scene(scene):
		return "goal in unknown scene '%s'" % scene
	if district != &"" and not WorldMap.DISTRICTS.has(district):
		return "goal in unknown district '%s'" % district
	if done_bit < 0:
		return "goal with a negative bit"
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
