class_name CampResidentDef
extends Resource
## One camp resident or gag that appears once its conditions hold. Slice 4
## plan section 4.3 (architecture rule 5: residents are data). Chunk 4 spawns
## them; no resident logic lives in quest scripts.

enum Phase { DAY, NIGHT, BOTH }

@export var resident_id: StringName = &""
@export var display_name: String = ""
## Every quest listed must be done.
@export var requires_quests_done: Array[StringName] = []
## Every flag listed must be set.
@export var requires_flags: Array[StringName] = []
@export var phase: Phase = Phase.BOTH
## What it does at camp (the plan's table), for the scene and the tests.
@export var note: String = ""
