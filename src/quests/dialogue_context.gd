class_name DialogueContext
extends RefCounted
## The only object a .dialogue file sees (Slice 3 plan section 3, rule 3).
##
## Dialogue may read anything here and may set flags and advance a quest
## stage, but it never pays a reward (rule 2): rewards come only from
## QuestRules (chunk 8), from the QuestDef data. Nothing here touches the
## wallet, upgrades, key items, stamps or the roster except to read them.
##
## Hero reactions are conditions on [member active_hero]
## ([code]if active_hero == "brute"[/code]). Hero ids are plain Strings so
## comparisons in .dialogue files read naturally.

## A dialogue set a flag.
signal flag_set(id: StringName)
## A dialogue asked to advance [param quest_id] by one stage.
signal quest_advanced(quest_id: StringName)

## The active hero of the rig that is talking.
var active_hero: String = ""
## That rig's party, active hero first.
var party: Array[String] = []
## Every recruited hero.
var roster: Array[String] = []
## The live save (flags, quests, key items, stamps). Never null: a context
## without a game gets its own empty save.
var data: SaveData = SaveData.new()
## Optional: called with the quest id instead of the plain stage bump below.
## [method GameState.wire_dialogue] sets it, so stage completion and its
## rewards run through QuestRules.
var quest_handler: Callable = Callable()


## A context for [param player]'s active hero and party, reading and writing
## [param p_data] (the game's save; null gives an empty one).
static func for_player(player: Player, p_data: SaveData) -> DialogueContext:
	var ctx := DialogueContext.new()
	if p_data != null:
		ctx.data = p_data
	if player != null and player.party != null:
		ctx.active_hero = String(player.active_hero_id())
		for id: StringName in player.party_ids():
			ctx.party.append(String(id))
	for id: StringName in ctx.data.roster:
		ctx.roster.append(String(id))
	return ctx


## A context with no player (tests and tools).
static func make(p_active_hero: String, p_data: SaveData = null) -> DialogueContext:
	var ctx := DialogueContext.new()
	if p_data != null:
		ctx.data = p_data
	ctx.active_hero = p_active_hero
	ctx.party = [p_active_hero]
	for id: StringName in ctx.data.roster:
		ctx.roster.append(String(id))
	return ctx


func flag(id: String) -> bool:
	return data.flag(StringName(id))


func set_flag(id: String) -> void:
	data.set_flag(StringName(id), true)
	flag_set.emit(StringName(id))


## The quest's current stage index, or -1 if it has not started.
func quest_stage(quest_id: String) -> int:
	var entry: Variant = data.quests.get(StringName(quest_id))
	if not (entry is Dictionary):
		return -1
	return int((entry as Dictionary).get("stage", 0))


## True once the quest is done.
func quest_done(quest_id: String) -> bool:
	var entry: Variant = data.quests.get(StringName(quest_id))
	return entry is Dictionary and bool((entry as Dictionary).get("done", false))


## Advances [param quest_id] by one stage: through [member quest_handler]
## (QuestRules, which starts the quest or completes its current stage and
## pays what the QuestDef says) when set; otherwise (a context without a
## game) it only bumps the saved stage and never pays anything.
func advance_quest(quest_id: String) -> void:
	var id := StringName(quest_id)
	if quest_handler.is_valid():
		quest_handler.call(id)
	else:
		var entry: Dictionary = data.quests.get(id, {"stage": -1, "done": false}) as Dictionary
		data.quests[id] = {"stage": int(entry.get("stage", -1)) + 1, "done": bool(entry.get("done", false))}
	quest_advanced.emit(id)


## The day/night phase, "day" or "night" (Slice 4 plan section 3 rule 4):
## [code]if phase() == "night"[/code].
func phase() -> String:
	return String(data.time_phase)


func has_item(item_id: String) -> bool:
	return data.key_items.has(StringName(item_id))


## Stamps on the Appointment Slip.
func stamps() -> int:
	return data.stamps.size()


## True once [param source_id] has stamped the Appointment Slip (a notary
## asks this about himself). Slice 4: a notary and the quest that replaces
## it count as one source ([method StampBook.canonical]).
func stamped(source_id: String) -> bool:
	return StampBook.new(data).has_stamp(StringName(source_id))


func in_party(hero_id: String) -> bool:
	return party.has(hero_id)


func recruited(hero_id: String) -> bool:
	return roster.has(hero_id)
