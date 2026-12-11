class_name QuestState
extends RefCounted
## Quest progress (Slice 3 plan section 4.8): quest id -> stage index and
## done flag, the saved [member SaveData.quests] dictionary itself (shared,
## not copied), so every change is in the save at once.
##
## A quest that has not started has no entry ([method stage] is -1). The
## stage index is the stage to do next; once the last stage completes the
## quest is done and its stage is one past the last.

var entries: Dictionary


## [param p_entries] is the save's quest dictionary (kept by reference).
func _init(p_entries: Dictionary = {}) -> void:
	entries = p_entries


## The current stage index, or -1 before the quest starts.
func stage(quest_id: StringName) -> int:
	var entry: Variant = entries.get(quest_id)
	if not (entry is Dictionary):
		return -1
	return int((entry as Dictionary).get("stage", 0))


func is_started(quest_id: StringName) -> bool:
	return entries.get(quest_id) is Dictionary


func is_done(quest_id: StringName) -> bool:
	var entry: Variant = entries.get(quest_id)
	return entry is Dictionary and bool((entry as Dictionary).get("done", false))


## Started and not done.
func is_active(quest_id: StringName) -> bool:
	return is_started(quest_id) and not is_done(quest_id)


## Starts the quest at stage 0. False if it had already started.
func start(quest_id: StringName) -> bool:
	if is_started(quest_id):
		return false
	entries[quest_id] = {"stage": 0, "done": false}
	return true


## Completes the current stage of an active quest with [param stage_count]
## stages: the next stage becomes current, and after the last the quest is
## done. Returns the index of the stage completed, or -1 when the quest is
## not active.
func complete_stage(quest_id: StringName, stage_count: int) -> int:
	if not is_active(quest_id):
		return -1
	var done_index: int = stage(quest_id)
	var next: int = done_index + 1
	entries[quest_id] = {"stage": next, "done": next >= stage_count}
	return done_index


## Active quests, in the order they started.
func active_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: Variant in entries:
		if is_active(StringName(id)):
			out.append(StringName(id))
	return out
