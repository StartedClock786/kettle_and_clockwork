extends GdUnitTestSuite
## Slice 4 chunk 11 (plan section 4.8 quest 6; Side Quests doc, Side Quest
## 5): *The Glorious Heritage Tour*'s dialogue, run headless through
## DialogueContext for every branch and every hero in the game (the Brute,
## the Gunslinger, the Vampire). Dossie's welcome (the script's lines and
## the heroes' own reactions), her line at each stop, the honest tour with
## its two choices setting one choice flag each, both endings; each
## exhibit's truth at its stop only (with each hero's reaction); each
## plaque's three faces (needs the exhibit, chalks, shows the chalk) agreeing
## with [TourRoute]'s rule, and washed clean after the lies; the after-boss
## line first only before the quest; the file pays nothing and sets only
## the choice.

const FILE: String = HeritageTour.DIALOGUE
const QUEST: StringName = HeritageTour.QUEST
const HEROES: Array[String] = ["brute", "gunslinger", "vampire"]
## The script's stage 1 reactions (Side Quests doc).
const REACTIONS: Dictionary = {
	"brute": "Brute: I like her flag.",
	"gunslinger": "Gunslinger: A Citadel history tour. Bet it's real short on the facts.",
	"vampire": "Vampire: I lived through this history. I'll be heckling.",
}
const STOPS: Array[String] = ["fountain", "hall_of_smiles", "guest_wing", "first_coin"]
## A word of each exhibit's truth (Side Quests doc, "The Stops").
const TRUTHS: Array[String] = ["MANDATORY GRATITUDE", "FINED", "one star", "without a permit"]


func _run(ctx: DialogueContext, title: String, pick: int = 0) -> Array[String]:
	var res: DialogueResource = load(FILE) as DialogueResource
	var out: Array[String] = []
	var line: DialogueLine = await DialogueBox.manager().get_next_dialogue_line(res, title, [ctx])
	while line != null and out.size() < 200:
		out.append("%s: %s" % [line.character, line.text])
		var next: String = line.next_id
		if not line.responses.is_empty():
			var r: DialogueResponse = line.responses[pick] as DialogueResponse
			out.append("> " + r.text)
			next = r.next_id
		line = await DialogueBox.manager().get_next_dialogue_line(res, next, [ctx])
	return out


## A save with the quest at stage index [param stage] (-1 not started, 3
## done), [param plaques] chalked and [param exhibits] inspected.
func _data(stage: int, plaques: int = 0, exhibits: int = 0) -> SaveData:
	var data := SaveData.new()
	if stage >= 0:
		data.quests[QUEST] = {"stage": stage, "done": stage >= HeritageTour.STAGE_COUNT}
	data.set_counter(HeritageTour.PLAQUES, plaques)
	data.set_counter(HeritageTour.EXHIBITS, exhibits)
	return data


func _ctx(hero: String, data: SaveData) -> DialogueContext:
	var ctx := DialogueContext.make(hero, data)
	ctx.quest_handler = func(_id: StringName) -> void: pass
	return ctx


static func _by(lines: Array[String], speaker: String) -> Array:
	return lines.filter(func(l: String) -> bool: return l.begins_with(speaker + ":"))


static func _has(lines: Array[String], part: String) -> bool:
	return lines.any(func(l: String) -> bool: return l.contains(part))


func _only(lines: Array[String], hero: String) -> void:
	for other: String in HEROES:
		if other != hero:
			assert_array(_by(lines, other.capitalize())).override_failure_message(str(lines)).is_empty()


func test_the_welcome_has_the_scripts_lines_and_each_hero_answers() -> void:
	for hero: String in HEROES:
		var lines: Array[String] = await _run(_ctx(hero, _data(-1)), "dossie")
		assert_bool(lines.has(
			"Dossie: Please keep your hands inside the tour! Gratitude is mandatory and also free!")) \
			.override_failure_message(str(lines)).is_true()
		assert_bool(lines.has(REACTIONS[hero])).override_failure_message(str(lines)).is_true()
		assert_int(_by(lines, hero.capitalize()).size()).is_equal(1)
		_only(lines, hero)
		assert_bool(_has(lines, "sixty years")).is_true()
		assert_bool(_has(lines, "melted down")).is_true()


func test_on_the_tour_she_names_each_stop_and_turns_from_the_chalk() -> void:
	var names: Array[String] = ["Founders' Fountain", "Hall of Smiles", "Guest Wing", "First Coin"]
	for stop: int in 4:
		var lines: Array[String] = await _run(_ctx("brute", _data(1, stop, stop)), "dossie")
		assert_bool(_has(lines, names[stop])).override_failure_message(str(lines)).is_true()
		assert_bool(_has(lines, "inspect the exhibit")).is_true()
		lines = await _run(_ctx("brute", _data(1, stop, stop + 1)), "dossie")
		assert_bool(_has(lines, "chalk")).override_failure_message(str(lines)).is_true()
		assert_bool(_has(lines, "Which tour")).is_false()


func test_the_honest_tour_freezes_her_and_offers_truth_or_lies() -> void:
	for pick: int in [0, 1]:
		for hero: String in HEROES:
			var data: SaveData = _data(HeritageTour.HONEST_STAGE, 4, 4)
			var lines: Array[String] = await _run(_ctx(hero, data), "dossie", pick)
			assert_bool(_has(lines, "She freezes")).is_true()
			assert_bool(_has(lines, "If I say this to anyone, they will melt me.")).is_true()
			assert_int(_by(lines, hero.capitalize()).size()).is_equal(1)
			_only(lines, hero)
			assert_bool(lines.has("> Keep the truth" if pick == 0 else "> Restore the lies")) \
				.override_failure_message(str(lines)).is_true()
			assert_str(String(HeritageTour.choice(data))).is_equal(String(HeritageTour.OPTIONS[pick]))
			assert_bool(data.flag(QuestRules.choice_flag(QUEST, HeritageTour.OPTIONS[1 - pick]))).is_false()
			assert_str(lines[-1]).contains("presses something into your hand")
			assert_bool(_has(lines, "fired" if pick == 0 else "winks")).is_true()
			# Nothing else changed in the save.
			assert_int(data.wallet.cores).is_equal(0)
			assert_array(data.key_items).is_empty()
			assert_int(data.counter(HeritageTour.PLAQUES)).is_equal(4)


func test_after_the_quest_she_runs_the_walk_or_winks() -> void:
	var truth: SaveData = _data(HeritageTour.STAGE_COUNT, 4, 4)
	truth.set_flag(QuestRules.choice_flag(QUEST, HeritageTour.TRUTH), true)
	var lines: Array[String] = await _run(_ctx("brute", truth), "dossie")
	assert_bool(_has(lines, "Citadel Atrocities Walk")).is_true()
	assert_bool(_has(lines, "crowd of three")).is_true()
	var lies: SaveData = _data(HeritageTour.STAGE_COUNT, 4, 4)
	lies.set_flag(QuestRules.choice_flag(QUEST, HeritageTour.LIES), true)
	lines = await _run(_ctx("brute", lies), "dossie")
	assert_bool(_has(lines, "freely gave their coins")).is_true()
	assert_bool(_has(lines, "winks")).is_true()
	assert_bool(_has(lines, "Atrocities")).is_false()


func test_each_exhibit_shows_its_truth_only_at_its_stop_and_each_hero_answers() -> void:
	for stop: int in 4:
		var title: String = "exhibit_" + STOPS[stop]
		for hero: String in HEROES:
			var lines: Array[String] = await _run(_ctx(hero, _data(1, stop, stop)), title)
			assert_bool(_has(lines, TRUTHS[stop])).override_failure_message(title + str(lines)).is_true()
			assert_int(_by(lines, hero.capitalize()).size()).is_equal(1)
			_only(lines, hero)
		# Before the tour, and at another stop before it: the official face.
		for data: SaveData in [_data(-1), _data(1, maxi(stop - 1, 0), maxi(stop - 1, 0))]:
			if stop == 0 and data.quests.has(QUEST):
				continue
			var lines: Array[String] = await _run(_ctx("brute", data), title)
			assert_bool(_has(lines, TRUTHS[stop])).override_failure_message(title + str(lines)).is_false()
			for h: String in HEROES:
				assert_array(_by(lines, h.capitalize())).is_empty()
		# Once seen it keeps showing the truth, without the reactions.
		var seen: Array[String] = await _run(_ctx("brute", _data(1, stop, stop + 1)), title)
		assert_bool(_has(seen, TRUTHS[stop])).is_true()
		assert_array(_by(seen, "Brute")).is_empty()


func test_each_plaque_agrees_with_the_tour_rule() -> void:
	for stop: int in 4:
		var title: String = "plaque_" + STOPS[stop]
		# At its stop, before the exhibit: look at the exhibit first.
		var need: SaveData = _data(1, stop, stop)
		assert_int(TourRoute.plaque(stop, stop, stop, true)).is_equal(TourRoute.Plaque.NEED_EXHIBIT)
		var lines: Array[String] = await _run(_ctx("brute", need), title)
		assert_bool(_has(lines, "Look at the exhibit first")).override_failure_message(str(lines)).is_true()
		assert_bool(_has(lines, "You chalk")).is_false()
		# After it: you chalk.
		lines = await _run(_ctx("brute", _data(1, stop, stop + 1)), title)
		assert_bool(_has(lines, "You chalk")).override_failure_message(str(lines)).is_true()
		# Passed: the chalk shows; before the tour: only the official text.
		lines = await _run(_ctx("brute", _data(1, stop + 1, stop + 1)), title)
		assert_bool(_has(lines, "Chalked")).override_failure_message(str(lines)).is_true()
		lines = await _run(_ctx("brute", _data(-1)), title)
		assert_int(lines.size()).is_equal(1)
		assert_str(lines[0]).starts_with("Plaque: ")


func test_the_restored_lies_wash_every_plaque_clean_and_the_truth_keeps_the_chalk() -> void:
	for stop: int in 4:
		var title: String = "plaque_" + STOPS[stop]
		var lies: SaveData = _data(HeritageTour.STAGE_COUNT, 4, 4)
		lies.set_flag(QuestRules.choice_flag(QUEST, HeritageTour.LIES), true)
		var lines: Array[String] = await _run(_ctx("brute", lies), title)
		assert_bool(_has(lines, "Scrubbed clean")).is_true()
		assert_bool(_has(lines, "Chalked")).is_false()
		var truth: SaveData = _data(HeritageTour.STAGE_COUNT, 4, 4)
		truth.set_flag(QuestRules.choice_flag(QUEST, HeritageTour.TRUTH), true)
		lines = await _run(_ctx("brute", truth), title)
		assert_bool(_has(lines, "Chalked")).is_true()


func test_her_after_boss_line_comes_first_only_before_her_quest() -> void:
	var before: SaveData = _data(-1)
	before.set_flag(QuestGate.BOSS_FLAG, true)
	var lines: Array[String] = await _run(_ctx("brute", before), "dossie")
	assert_str(lines[0]).contains("Collector")
	var during: SaveData = _data(1)
	during.set_flag(QuestGate.BOSS_FLAG, true)
	lines = await _run(_ctx("brute", during), "dossie")
	assert_bool(_has(lines, "Collector")).is_false()


func test_the_file_sets_only_the_choice() -> void:
	var text: String = FileAccess.get_file_as_string(FILE)
	var sets: PackedStringArray = []
	for line: String in text.split("\n"):
		var l: String = line.strip_edges()
		if l.begins_with("do ") or l.begins_with("set "):
			sets.append(l)
	assert_int(sets.size()).is_equal(2)
	for l: String in sets:
		assert_str(l).starts_with("do choose(\"quest_heritage_tour\"")
