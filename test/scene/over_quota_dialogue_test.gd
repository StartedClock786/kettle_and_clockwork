extends GdUnitTestSuite
## Slice 4 chunk 16 (plan section 4.8 quest 12; Side Quests doc, Over
## Quota): Horace's and the candidates' dialogue, run headless through
## DialogueContext for every branch and every hero in the game (the Brute,
## the Gunslinger, the Vampire). The invoice with the script's lines and
## the real poop count; the heroes' reactions; his verdict on each
## candidate auditioned ("Those are raisins...", "Burying it? That's
## fraud."); the piglets and the three signs (each sets its choice flag and
## clears the others) ending on "It's clean. Mostly."; each candidate's
## audition; each hero says only their own lines; the file sets only the
## choice.

const FILE: String = OverQuota.DIALOGUE
const QUEST: StringName = OverQuota.QUEST
const HEROES: Array[String] = ["brute", "gunslinger", "vampire"]
const REACTIONS: Dictionary = {
	"brute": "Brute: ...Sorry, pig.",
	"gunslinger": "Gunslinger: The Citadel's got a contract for *that*? Course it does.",
	"vampire": "Vampire: I have never once considered where it came from. I would like to stop now.",
}
const BELLS: String = "Horace: Every time you lot hit a hundred, I get a bell. DING. Off I go. Do you know how many bells I've had this week?"
const RAISINS: String = "Horace: The sheep. Those are raisins. A professional would see straight through it."
const FRAUD: String = "Horace: The mole. Burying it? That's fraud."
const MOSTLY: String = "Horace: *He hands you a warm paper bag.* For your trouble. It's clean. Mostly."


func _run(ctx: DialogueContext, title: String, pick: int = 0) -> Array[String]:
	var res: DialogueResource = load(FILE) as DialogueResource
	var out: Array[String] = []
	var line: DialogueLine = await DialogueBox.manager().get_next_dialogue_line(res, title, [ctx])
	while line != null and out.size() < 200:
		out.append("%s: %s" % [line.character, line.text])
		var next: String = line.next_id
		if not line.responses.is_empty():
			out.append("> " + (line.responses[pick] as DialogueResponse).text)
			next = (line.responses[pick] as DialogueResponse).next_id
		line = await DialogueBox.manager().get_next_dialogue_line(res, next, [ctx])
	return out


func _data(stage: int, auditioned: Array = []) -> SaveData:
	var data := SaveData.new()
	if stage >= 0:
		data.quests[QUEST] = {"stage": stage, "done": stage >= OverQuota.STAGE_COUNT}
	for k: int in auditioned:
		data.set_flag(OverQuota.auditioned_flag(k), true)
	data.set_counter(OverQuota.AUDITIONS, auditioned.size())
	return data


func _ctx(hero: String, data: SaveData) -> DialogueContext:
	var ctx := DialogueContext.make(hero, data)
	ctx.quest_handler = func(_id: StringName) -> void: pass
	return ctx


func _others(lines: Array[String], hero: String) -> Array[String]:
	var out: Array[String] = []
	for l: String in lines:
		for h: String in HEROES:
			if l.begins_with(h.capitalize() + ":") and h != hero:
				out.append(l)
	return out


func test_the_invoice_has_the_scripts_lines_the_count_and_each_heros_reaction() -> void:
	for hero: String in HEROES:
		var data: SaveData = _data(-1)
		data.poops_dropped = 137
		var lines: Array[String] = await _run(_ctx(hero, data), "horace")
		assert_array(lines).contains([BELLS, REACTIONS[hero]])
		assert_str(lines[0]).contains("MUNICIPAL DEPOSITS - LICENSED SUPPLIER #1")
		assert_str(" ".join(lines)).contains("Total, 137.")
		assert_str(" ".join(lines)).contains("assistant")
		assert_array(_others(lines, hero)).is_empty()


func test_his_verdict_on_each_candidate_auditioned() -> void:
	var none: Array[String] = await _run(_ctx("brute", _data(OverQuota.AUDITIONS_STAGE)), "horace")
	assert_array(none).not_contains([RAISINS, FRAUD])
	var sheep: Array[String] = await _run(_ctx("gunslinger", _data(OverQuota.AUDITIONS_STAGE, [0])), "horace")
	assert_array(sheep).contains([RAISINS])
	assert_array(sheep).not_contains([FRAUD])
	var two: Array[String] = await _run(_ctx("vampire", _data(OverQuota.AUDITIONS_STAGE, [1, 2])), "horace")
	assert_array(two).contains([FRAUD])
	assert_array(two).not_contains([RAISINS])
	assert_str(" ".join(two)).contains("Bolts")
	for hero: String in HEROES:
		var lines: Array[String] = await _run(_ctx(hero, _data(OverQuota.AUDITIONS_STAGE, [2])), "horace")
		assert_array(_others(lines, hero)).is_empty()


func test_the_piglets_and_each_sign_set_one_choice_and_end_on_the_bag() -> void:
	var signs: Array[StringName] = OverQuota.CHOICES
	for pick: int in signs.size():
		for hero: String in HEROES:
			var data: SaveData = _data(OverQuota.RETURN_STAGE, [0, 1, 2])
			# A choice left from before is cleared.
			data.set_flag(QuestRules.choice_flag(QUEST, signs[(pick + 1) % 3]), true)
			var lines: Array[String] = await _run(_ctx(hero, data), "horace", pick)
			assert_str(" ".join(lines)).contains("TRAINEE")
			assert_str(" ".join(lines)).contains("...You little— Since WHEN?")
			assert_str(lines[-2]).is_equal(MOSTLY)
			assert_array(_others(lines, hero)).is_empty()
			assert_str(String(OverQuota.sign_choice(data))).is_equal(String(signs[pick]))
			for o: StringName in signs:
				assert_bool(data.flag(QuestRules.choice_flag(QUEST, o))).is_equal(o == signs[pick])


func test_the_signs_are_the_scripts_three() -> void:
	var lines: Array[String] = await _run(_ctx("brute", _data(OverQuota.RETURN_STAGE, [0, 1, 2])), "horace")
	var picks: Array = lines.filter(func(l: String) -> bool: return l.begins_with("> "))
	assert_array(picks).is_equal(["> Trufflebottom & Sons"])
	var res: DialogueResource = load(FILE) as DialogueResource
	var text: String = FileAccess.get_file_as_string(FILE)
	for s: String in ["- Trufflebottom & Sons", "- Trufflebottom & Daughters", "- Deposits Unlimited"]:
		assert_str(text).contains(s)
	assert_object(res).is_not_null()


func test_each_candidates_audition() -> void:
	var expect: Dictionary = {
		"woolsworth": "raisins", "clockwork_mule": "brass bolts", "croquet_mole": "buries it",
	}
	for id: String in expect:
		for hero: String in HEROES:
			var lines: Array[String] = await _run(_ctx(hero, _data(OverQuota.AUDITIONS_STAGE)), id)
			assert_str(" ".join(lines).to_lower()).contains(expect[id])
			assert_array(_others(lines, hero)).is_empty()
			assert_int(lines.size()).is_greater_equal(3)


func test_the_file_sets_only_the_choice() -> void:
	var data: SaveData = _data(-1)
	var before: Dictionary = data.flags.duplicate()
	for t: String in ["horace", "woolsworth", "clockwork_mule", "croquet_mole"]:
		await _run(_ctx("brute", data), t)
	assert_dict(data.flags).is_equal(before)
	var text: String = FileAccess.get_file_as_string(FILE)
	assert_str(text).not_contains("set_flag")
	assert_str(text).not_contains("advance_quest")
	assert_int(text.count("do choose(")).is_equal(3)
