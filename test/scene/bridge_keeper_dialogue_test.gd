extends GdUnitTestSuite
## Slice 3 chunk 14 (plan section 4.12): the Bridge-Keeper's dialogue, run
## headless through DialogueContext. Before the Seal: his foreclosed bridge;
## with it: he takes it (the quest does, rule 2) with a reaction from the
## active hero; once the bridge is down: a line of his own. It only starts
## his quest when it has not started; it never pays (the search test covers
## the file).

const KEEPER: String = "res://dialogue/bridge_keeper.dialogue"
const HEROES: Array[String] = ["brute", "gunslinger", "vampire"]


## Every line of [param title] for [param ctx], as "Speaker: text".
func _run(ctx: DialogueContext, title: String = "start") -> Array[String]:
	var res: DialogueResource = load(KEEPER) as DialogueResource
	var out: Array[String] = []
	var line: DialogueLine = await DialogueBox.manager().get_next_dialogue_line(res, title, [ctx])
	while line != null:
		out.append("%s: %s" % [line.character, line.text])
		line = await DialogueBox.manager().get_next_dialogue_line(res, line.next_id, [ctx])
	return out


func _data(seal: bool, lowered: bool = false) -> SaveData:
	var data := SaveData.new()
	if seal:
		data.key_items.append(BossArena.SEAL)
	if lowered:
		data.set_flag(Drawbridge.CITADEL_FLAG, true)
	return data


## A context for [param hero] that records advance_quest calls.
func _ctx(hero: String, data: SaveData, advanced: Array[String]) -> DialogueContext:
	var ctx := DialogueContext.make(hero, data)
	ctx.quest_handler = func(id: StringName) -> void: advanced.append(String(id))
	return ctx


func test_without_the_seal_he_talks_about_his_foreclosed_bridge() -> void:
	for hero: String in HEROES:
		var advanced: Array[String] = []
		var lines: Array[String] = await _run(_ctx(hero, _data(false), advanced))
		assert_str(lines[0]).starts_with("Bridge-Keeper: Bridge is foreclosed.")
		assert_array(advanced).is_empty()
		assert_bool(lines.any(func(l: String) -> bool: return l.begins_with(hero.capitalize() + ":"))) \
				.override_failure_message("%s: %s" % [hero, lines]).is_true()


func test_with_the_seal_he_takes_it_with_a_reaction_from_the_active_hero() -> void:
	var reactions: Dictionary = {}
	for hero: String in HEROES:
		var advanced: Array[String] = []
		var lines: Array[String] = await _run(_ctx(hero, _data(true), advanced))
		assert_str(lines[0]).contains("Foreclosure Seal")
		assert_str(lines[-1]).contains("VOID")
		var own: Array = lines.filter(func(l: String) -> bool: return l.begins_with(hero.capitalize() + ":"))
		assert_array(own).has_size(1)
		reactions[own[0]] = true
		# Only the active hero answers.
		for other: String in HEROES:
			if other != hero:
				assert_bool(lines.any(func(l: String) -> bool: return l.begins_with(other.capitalize() + ":"))).is_false()
		# The quest had not started, so his dialogue starts it.
		assert_array(advanced).is_equal(["quest_bridge_seal"])
	assert_int(reactions.size()).is_equal(3)


func test_with_the_seal_and_the_quest_running_he_does_not_advance_it() -> void:
	var data: SaveData = _data(true)
	data.quests[&"quest_bridge_seal"] = {"stage": 1, "done": false}
	var advanced: Array[String] = []
	await _run(_ctx("brute", data, advanced))
	assert_array(advanced).is_empty()


func test_once_the_bridge_is_down_he_only_chats() -> void:
	var advanced: Array[String] = []
	var lines: Array[String] = await _run(_ctx("gunslinger", _data(false, true), advanced))
	assert_str(lines[0]).contains("stays down")
	assert_array(advanced).is_empty()
	# Even holding a Seal (none should be left) the lowered line wins.
	var again: Array[String] = await _run(_ctx("gunslinger", _data(true, true), advanced))
	assert_str(again[0]).contains("stays down")
	assert_array(advanced).is_empty()


func test_his_dialogue_never_sets_the_flag_or_touches_the_seal() -> void:
	var data: SaveData = _data(true)
	await _run(_ctx("vampire", data, [] as Array[String]))
	assert_bool(data.flag(Drawbridge.CITADEL_FLAG)).is_false()
	assert_bool(data.key_items.has(BossArena.SEAL)).is_true()
