extends GdUnitTestSuite
## Slice 4 chunk 15 (plan section 4.8 quest 10; Side Quests doc, Citadel
## Side Quest 10): *Overtime*'s dialogue, run headless through
## DialogueContext for every branch and every hero in the game (the Brute,
## the Gunslinger, the Vampire). Pettibone's offer with the script's lines
## and the heroes' reactions; his lines at the hatch and the repairs
## stages; the return with the bells, both chimes (each sets its choice
## flag and clears the other) and "...Bells."; the hatch painted shut, then
## opened at its stage; each hero says only their own lines; the file sets
## only the choice. His "not now" (the croak) is his own file, chunk 4's.

const FILE: String = Overtime.DIALOGUE
const CROAK: String = "res://dialogue/pettibone.dialogue"
const QUEST: StringName = Overtime.QUEST
const HEROES: Array[String] = ["brute", "gunslinger", "vampire"]
## The script's stage 1 reactions (Side Quests doc).
const REACTIONS: Dictionary = {
	"brute": "Brute: Bell man needs a rest. I'll ring it for him.",
	"gunslinger": "Gunslinger: We stopped the clock. Least we can do is give him his bells back.",
	"vampire": "Vampire: I always liked the bells. One knew when to go to bed.",
}
const HOARSE: String = "Pettibone: *Whispering:* Day. Night. Day. Night. Every hour, up and down that stair. The clock had bells, you know. Lovely bells. Before it started counting the dead."
const BELLS: String = "Pettibone: *He sits down on the Grand Stair and listens.* ...Bells."


## Every line of [param title], taking response [param pick] at a choice.
func _run(ctx: DialogueContext, title: String, pick: int = 0, file: String = FILE) -> Array[String]:
	var res: DialogueResource = load(file) as DialogueResource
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


## A save after the boss with the quest at stage index [param stage] (-1
## not started, 4 done) and [param repairs] made.
func _data(stage: int, repairs: int = 0) -> SaveData:
	var data := SaveData.new()
	data.set_flag(QuestGate.BOSS_FLAG, true)
	if stage >= 0:
		data.quests[QUEST] = {"stage": stage, "done": stage >= Overtime.STAGE_COUNT}
	data.set_counter(Overtime.REPAIRS, repairs)
	return data


func _ctx(hero: String, data: SaveData) -> DialogueContext:
	var ctx := DialogueContext.make(hero, data)
	ctx.quest_handler = func(_id: StringName) -> void: pass
	return ctx


func _own(lines: Array[String], hero: String) -> Array[String]:
	var out: Array[String] = []
	for l: String in lines:
		for h: String in HEROES:
			if l.begins_with(h.capitalize() + ":") and h != hero:
				out.append(l)
	return out


func test_the_offer_has_the_scripts_lines_and_each_heros_reaction() -> void:
	for hero: String in HEROES:
		var lines: Array[String] = await _run(_ctx(hero, _data(-1)), "pettibone")
		assert_array(lines).contains([HOARSE, REACTIONS[hero]])
		assert_array(_own(lines, hero)).is_empty()
		assert_str(lines[-1]).contains("Sentries")


func test_the_hatch_stage_points_at_the_works() -> void:
	for hero: String in HEROES:
		var lines: Array[String] = await _run(_ctx(hero, _data(Overtime.HATCH_STAGE)), "pettibone")
		assert_str(lines[0]).contains("hatch behind the gears")
		assert_array(_own(lines, hero)).is_empty()
		assert_array(lines).not_contains([HOARSE])


func test_the_repairs_stage_counts_the_clunks() -> void:
	var expect: Array[String] = ["Three jobs", "A good clunk", "One more"]
	for n: int in 3:
		for hero: String in HEROES:
			var lines: Array[String] = await _run(_ctx(hero, _data(Overtime.REPAIRS_STAGE, n)), "pettibone")
			assert_str(lines[0]).contains(expect[n])
			assert_array(_own(lines, hero)).is_empty()


@warning_ignore("unused_parameter")
func test_the_return_rings_the_bells_and_offers_both_chimes(pick: int, option: String, other: String,
		test_parameters := [[0, "citadel", "kettle"], [1, "kettle", "citadel"]]) -> void:
	for hero: String in HEROES:
		var data: SaveData = _data(Overtime.RETURN_STAGE, 3)
		data.set_flag(QuestRules.choice_flag(QUEST, StringName(other)), true)
		var lines: Array[String] = await _run(_ctx(hero, data), "pettibone", pick)
		assert_str(lines[0]).contains("the bells swing")
		assert_array(lines).contains(["> The old Citadel hour chime", "> The Kettle tune"]
				.slice(pick, pick + 1))
		assert_array(lines).contains([BELLS])
		assert_str(lines[-1]).contains("asleep")
		assert_bool(lines.any(func(l: String) -> bool: return l.contains("presses something into your hand"))).is_true()
		assert_array(_own(lines, hero)).is_empty()
		assert_bool(data.flag(QuestRules.choice_flag(QUEST, StringName(option)))).is_true()
		assert_bool(data.flag(QuestRules.choice_flag(QUEST, StringName(other)))).is_false()
		assert_str(String(Overtime.chime(data))).is_equal(option)


func test_the_kettle_tune_is_the_camp_song() -> void:
	var lines: Array[String] = await _run(_ctx("brute", _data(Overtime.RETURN_STAGE, 3)), "pettibone", 1)
	assert_bool(lines.any(func(l: String) -> bool: return l.contains("camp song"))).is_true()


func test_before_the_engineer_he_only_croaks_the_hours() -> void:
	# His "not now" is his own file (chunk 4): the hours, no quest.
	for hero: String in HEROES:
		var lines: Array[String] = await _run(_ctx(hero, _data(-1)), "start", 0, CROAK)
		assert_str(lines[0]).starts_with("Pettibone: Daaay")
		assert_array(lines).not_contains([HOARSE])


func test_the_hatch_is_painted_shut_until_its_stage() -> void:
	for hero: String in HEROES:
		var shut: Array[String] = await _run(_ctx(hero, _data(-1)), "hatch")
		assert_str(shut[0]).contains("BELL TRAIN")
		assert_array(_own(shut, hero)).is_empty()
		var early: Array[String] = await _run(_ctx(hero, _data(Overtime.OFFER_STAGE)), "hatch")
		assert_str(early[0]).contains("painted over")
		var opens: Array[String] = await _run(_ctx(hero, _data(Overtime.HATCH_STAGE)), "hatch")
		assert_str(opens[1]).contains("swings open")
		assert_array(_own(opens, hero)).is_empty()
		var after: Array[String] = await _run(_ctx(hero, _data(Overtime.STAGE_COUNT)), "hatch")
		assert_array(after).is_equal(["Hatch: *The hatch stands open on the bell train.*"])


func test_the_hatch_before_the_boss_has_no_hero_line() -> void:
	var data := SaveData.new()
	var lines: Array[String] = await _run(_ctx("vampire", data), "hatch")
	assert_array(lines).has_size(1)
	assert_str(lines[0]).contains("BELL TRAIN")


func test_the_file_sets_only_the_choice() -> void:
	var text: String = FileAccess.get_file_as_string(FILE)
	var sets: PackedStringArray = []
	for line: String in text.split("\n"):
		var l: String = line.strip_edges()
		if l.begins_with("do ") or l.begins_with("set "):
			sets.append(l)
	assert_int(sets.size()).is_equal(2)
	for l: String in sets:
		assert_str(l).starts_with("do choose(\"quest_overtime\"")
