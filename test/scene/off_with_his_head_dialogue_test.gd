extends GdUnitTestSuite
## Slice 4 chunk 8 (plan section 4.8 quest 3; Side Quests doc, Side Quest 3):
## *Off With His Head*'s dialogue, run headless through DialogueContext for
## every stage and every hero in the game (the Brute, the Gunslinger, the
## Vampire). Each hero says only their own lines (the script's stage 1
## reactions); the props stage says which props are still missing; the
## show stage tips the gag to the heroes who have one; the certificate's
## three causes set one choice flag each and end on the same Core line;
## afterwards Dimble remembers the cause. The file sets nothing but the
## choice (the rule 2 search test covers rewards).

const FILE: String = OffWithHisHead.DIALOGUE
const QUEST: StringName = OffWithHisHead.QUEST
const HEROES: Array[String] = ["brute", "gunslinger", "vampire"]


## Every line of "dimble" for [param ctx], as "Speaker: text"; at a choice,
## response [param pick] is taken (and listed as "> text").
func _run(ctx: DialogueContext, pick: int = 0) -> Array[String]:
	var res: DialogueResource = load(FILE) as DialogueResource
	var out: Array[String] = []
	var line: DialogueLine = await DialogueBox.manager().get_next_dialogue_line(res, "dimble", [ctx])
	while line != null:
		out.append("%s: %s" % [line.character, line.text])
		var next: String = line.next_id
		if not line.responses.is_empty():
			var r: DialogueResponse = line.responses[pick] as DialogueResponse
			out.append("> " + r.text)
			next = r.next_id
		line = await DialogueBox.manager().get_next_dialogue_line(res, next, [ctx])
	return out


## A save with the quest at stage index [param stage] (-1 not started, 4
## done) and the key items [param items].
func _data(stage: int, items: Array[StringName] = []) -> SaveData:
	var data := SaveData.new()
	if stage >= 0:
		data.quests[QUEST] = {"stage": stage, "done": stage >= OffWithHisHead.STAGE_COUNT}
	data.key_items.append_array(items)
	return data


func _ctx(hero: String, data: SaveData) -> DialogueContext:
	var ctx := DialogueContext.make(hero, data)
	ctx.quest_handler = func(_id: StringName) -> void: pass
	return ctx


static func _by(lines: Array[String], speaker: String) -> Array:
	return lines.filter(func(l: String) -> bool: return l.begins_with(speaker + ":"))


static func _has(lines: Array[String], part: String) -> bool:
	return lines.any(func(l: String) -> bool: return l.contains(part))


## Each hero answers at [param stage] at least once; the others never do.
func _check_reactions(stage: int) -> Dictionary:
	var out: Dictionary = {}
	for hero: String in HEROES:
		var lines: Array[String] = await _run(_ctx(hero, _data(stage)))
		assert_int(_by(lines, hero.capitalize()).size()) \
			.override_failure_message("%d %s: %s" % [stage, hero, lines]).is_greater_equal(1)
		for other: String in HEROES:
			if other != hero:
				assert_array(_by(lines, other.capitalize())).is_empty()
		out[hero] = lines
	return out


func test_dimble_tells_the_problem_and_each_hero_reacts() -> void:
	var lines: Dictionary = await _check_reactions(-1)
	for hero: String in HEROES:
		var l: Array[String] = lines[hero]
		assert_bool(l.has("Dimble: Twenty-two years. I've reported four hundred executions. Mostly cabbages. Nobody checks the basket.")).is_true()
		assert_bool(_has(l, "Excessive Sighing in a Public Queue")).is_true()
		# He names the three props and where they are.
		assert_bool(_has(l, "head-sized cabbage")).is_true()
		assert_bool(_has(l, "Evidence Yard")).is_true()
		assert_bool(_has(l, "Clockwork Sentry")).is_true()
	var brute: Array = lines["brute"]
	assert_bool(brute.has("Brute: I can do it for you.")).is_true()
	assert_bool(brute.has("Dimble: THAT'S NOT HELPING.")).is_true()
	assert_bool((lines["gunslinger"] as Array).has(
		"Gunslinger: Man's a headsman who can't head. Citadel hires on merit, I see.")).is_true()
	assert_bool((lines["vampire"] as Array).has(
		"Vampire: I have attended many executions. Usually as the guest of honour.")).is_true()


func test_the_props_stage_names_only_what_is_still_missing() -> void:
	var none: Array[String] = await _run(_ctx("brute", _data(1)))
	assert_bool(_has(none, "Cabbage: the Kitchen Garden")).is_true()
	assert_bool(_has(none, "Jam: the Evidence Yard")).is_true()
	assert_bool(_has(none, "Key: a Clockwork Sentry")).is_true()
	var two: Array[String] = await _run(_ctx("brute", _data(1, [&"cabbage", &"trapdoor_key"])))
	assert_bool(_has(two, "Cabbage: the Kitchen Garden")).is_false()
	assert_bool(_has(two, "head-sized cabbage if ever I saw one")).is_true()
	assert_bool(_has(two, "Jam: the Evidence Yard")).is_true()
	assert_bool(_has(two, "My key!")).is_true()
	for hero: String in HEROES:
		assert_array(_by(await _run(_ctx(hero, _data(1))), hero.capitalize())).is_empty()


func test_the_show_stage_tips_the_gag_to_the_heroes_who_have_one() -> void:
	var lines: Dictionary = await _check_reactions(2)
	for hero: String in HEROES:
		var l: Array[String] = lines[hero]
		assert_bool(_has(l, "Trapdoor, Fennick, cabbage, jam. In that order.")).is_true()
	assert_bool(_has(lines["brute"], "Up on the stage")).is_true()
	assert_bool(_has(lines["vampire"], "Up on the stage")).is_true()
	assert_bool(_has(lines["gunslinger"], "Up on the stage")).is_false()


func test_the_certificate_offers_three_causes_and_sets_one_choice_flag() -> void:
	var lines: Dictionary = await _check_reactions(3)
	for hero: String in HEROES:
		assert_str((lines[hero] as Array)[0]).contains("Is it over? Did she see?")
	var answers: Array[String] = ["> Cabbage", "> Natural Causes", "> Paperwork"]
	for pick: int in 3:
		for hero: String in HEROES:
			var data: SaveData = _data(OffWithHisHead.CERTIFICATE_STAGE)
			var l: Array[String] = await _run(_ctx(hero, data), pick)
			assert_bool(l.has(answers[pick])).is_true()
			var c: StringName = OffWithHisHead.CAUSES[pick]
			assert_str(String(OffWithHisHead.cause(data))).is_equal(String(c))
			for other: StringName in OffWithHisHead.CAUSES:
				if other != c:
					assert_bool(data.flag(QuestRules.choice_flag(QUEST, other))).is_false()
			# The same Core line whichever cause: the Core is the quest's.
			assert_bool(_has(l, "Twenty-two years of execution fees. Have one back.")).is_true()
			assert_str(l[-1]).starts_with("Dimble: Next week, twelve.")
			# Nothing else changed in the save.
			assert_array(data.stamps).is_empty()
			assert_int(data.wallet.cores).is_equal(0)
			assert_array(data.key_items).is_empty()


func test_a_second_choice_replaces_the_first() -> void:
	var data: SaveData = _data(OffWithHisHead.CERTIFICATE_STAGE)
	await _run(_ctx("brute", data), 0)
	await _run(_ctx("brute", data), 2)
	assert_str(String(OffWithHisHead.cause(data))).is_equal("paperwork")
	assert_bool(data.flag(&"choice_off_with_his_head_cabbage")).is_false()


func test_dimble_after_the_quest_remembers_the_cause() -> void:
	var want: Dictionary = {
		&"cabbage": "\"Cabbage.\"", &"natural_causes": "\"Natural Causes.\"",
		&"paperwork": "\"Paperwork.\""}
	for c: StringName in OffWithHisHead.CAUSES:
		var data: SaveData = _data(OffWithHisHead.STAGE_COUNT)
		data.set_flag(QuestRules.choice_flag(QUEST, c), true)
		var l: Array[String] = await _run(_ctx("gunslinger", data))
		assert_array(l).has_size(2)
		assert_str(l[0]).contains(want[c])
		assert_str(l[1]).contains("Fennick sends a postcard")


func test_every_hero_runs_every_branch_to_the_end_and_it_sets_only_the_choice() -> void:
	for stage: int in [-1, 0, 1, 2, 3, 4]:
		for hero: String in HEROES + ["duelist"]:
			var data: SaveData = _data(stage)
			var ctx := _ctx(hero, data)
			var raised: Array[StringName] = []
			ctx.flag_set.connect(func(id: StringName) -> void: raised.append(id))
			var lines: Array[String] = await _run(ctx)
			assert_array(lines).override_failure_message("%d %s" % [stage, hero]).is_not_empty()
			for f: StringName in raised:
				assert_str(String(f)).starts_with("choice_off_with_his_head_")
			if stage != OffWithHisHead.CERTIFICATE_STAGE:
				assert_array(raised).is_empty()
