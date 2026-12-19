extends GdUnitTestSuite
## Slice 4 chunk 16 (plan section 4.8 quest 11; Side Quests doc, Just One
## Small Favour, Part 1): Ambrose's dialogue, run headless through
## DialogueContext for every branch and every hero in the game (the Brute,
## the Gunslinger, the Vampire). The offer with the script's lines, the
## running gag and the heroes' first-meeting reactions; his lines while
## you search; the three refusals ("Far too ambitious."); the acceptance of
## the first pebble ("Perfect.") running on into the keepsake; each hero
## says only their own lines; an after-boss first line only before his
## quest; the file sets nothing.

const FILE: String = SmallFavour.DIALOGUE
const QUEST: StringName = SmallFavour.QUEST
const HEROES: Array[String] = ["brute", "gunslinger", "vampire"]
## The script's first-meeting reactions (Side Quests doc).
const REACTIONS: Dictionary = {
	"brute": ["Brute: Man wants pebble. I have pebble.", "Ambrose: Not that one."],
	"gunslinger": ["Gunslinger: Mister, what's the clock for?", "Ambrose: Emergencies."],
	"vampire": ["Vampire: I have lived four centuries and still do not know what this man is."],
}
const GAG: String = "Ambrose: Good day! Ambrose Tuttle. Just one small favour, and then I'll be out of your hair."
const PEBBLE: String = "Ambrose: I need a pebble. Not too round, not too flat. Just... a pebble."
const REFUSED: String = "Ambrose: Far too ambitious."
const PERFECT: String = "Ambrose: Perfect."


func _run(ctx: DialogueContext, title: String) -> Array[String]:
	var res: DialogueResource = load(FILE) as DialogueResource
	var out: Array[String] = []
	var line: DialogueLine = await DialogueBox.manager().get_next_dialogue_line(res, title, [ctx])
	while line != null and out.size() < 200:
		out.append("%s: %s" % [line.character, line.text])
		var next: String = line.next_id
		if not line.responses.is_empty():
			out.append("> " + (line.responses[0] as DialogueResponse).text)
			next = (line.responses[0] as DialogueResponse).next_id
		line = await DialogueBox.manager().get_next_dialogue_line(res, next, [ctx])
	return out


func _data(stage: int, shown: int = 0) -> SaveData:
	var data := SaveData.new()
	if stage >= 0:
		data.quests[QUEST] = {"stage": stage, "done": stage >= SmallFavour.STAGE_COUNT}
	data.set_counter(SmallFavour.SHOWN, shown)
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


func test_the_offer_has_the_scripts_lines_and_each_heros_reaction() -> void:
	for hero: String in HEROES:
		var lines: Array[String] = await _run(_ctx(hero, _data(-1)), "ambrose")
		assert_array(lines).contains([GAG, PEBBLE])
		assert_array(lines).contains(REACTIONS[hero])
		assert_array(_others(lines, hero)).is_empty()
		assert_str(lines[0]).contains("grandfather clock")


func test_while_searching_he_waits_patiently() -> void:
	for shown: int in [0, 2]:
		for hero: String in HEROES:
			var lines: Array[String] = await _run(_ctx(hero, _data(SmallFavour.PEBBLES_STAGE, shown)), "ambrose")
			assert_array(lines).not_contains([GAG, REFUSED, PERFECT])
			assert_array(_others(lines, hero)).is_empty()
			assert_int(lines.size()).is_greater_equal(2)


func test_the_first_three_shows_are_far_too_ambitious() -> void:
	for shown: int in 3:
		for hero: String in HEROES:
			var lines: Array[String] = await _run(_ctx(hero, _data(SmallFavour.PEBBLES_STAGE, shown)), "ambrose_show")
			assert_array(lines).contains([REFUSED])
			assert_array(lines).not_contains([PERFECT])
			assert_array(_others(lines, hero)).is_empty()
			assert_bool(lines.any(func(l: String) -> bool: return l.begins_with(hero.capitalize() + ":"))).is_true()


func test_the_fourth_is_the_first_one_shown_and_runs_on_to_the_keepsake() -> void:
	for hero: String in HEROES:
		var lines: Array[String] = await _run(_ctx(hero, _data(SmallFavour.PEBBLES_STAGE, 3)), "ambrose_show")
		assert_array(lines).contains([PERFECT])
		assert_array(lines).not_contains([REFUSED])
		assert_str(" ".join(lines)).contains("the first one you showed him")
		assert_str(" ".join(lines)).contains("keepsake")
		assert_str(lines[-1]).contains("out of your hair")
		assert_array(_others(lines, hero)).is_empty()


func test_at_the_keepsake_stage_he_says_goodbye() -> void:
	var lines: Array[String] = await _run(_ctx("brute", _data(SmallFavour.RETURN_STAGE, 4)), "ambrose")
	assert_str(lines[0]).contains("keepsake")
	assert_str(lines[-1]).contains("Briar")


func test_an_after_boss_first_line_only_before_his_quest() -> void:
	var before: SaveData = _data(-1)
	before.set_flag(QuestGate.BOSS_FLAG, true)
	var lines: Array[String] = await _run(_ctx("vampire", before), "ambrose")
	assert_str(lines[0]).contains("Collector")
	var during: SaveData = _data(SmallFavour.PEBBLES_STAGE)
	during.set_flag(QuestGate.BOSS_FLAG, true)
	lines = await _run(_ctx("vampire", during), "ambrose")
	assert_str(" ".join(lines)).not_contains("Collector")


func test_the_file_sets_nothing() -> void:
	var data: SaveData = _data(-1)
	var before: Dictionary = data.flags.duplicate()
	for t: String in ["ambrose", "ambrose_show"]:
		await _run(_ctx("brute", data), t)
	assert_dict(data.flags).is_equal(before)
	var text: String = FileAccess.get_file_as_string(FILE)
	assert_str(text).not_contains("set_flag")
	assert_str(text).not_contains("choose(")
	assert_str(text).not_contains("advance_quest")
