extends GdUnitTestSuite
## Slice 4 chunk 9 (plan section 4.8 quest 4; Side Quests doc, Side Quest 2):
## *Kill #34*'s dialogue, run headless through DialogueContext for every
## branch and every hero in the game (the Brute, the Gunslinger, the
## Vampire). Each hero says only their own lines; the helmet's tag shows
## Tobin's real kill number and its dent the hero who killed him, whose line
## comes only when that hero is active; the return's two choices set one
## choice flag each; the file pays nothing (the rule 2 search test covers
## rewards).

const FILE: String = Kill34.DIALOGUE
const QUEST: StringName = Kill34.QUEST
const HEROES: Array[String] = ["brute", "gunslinger", "vampire"]
## The killer's line at the helmet, per hero.
const KILLER_LINES: Dictionary = {
	"brute": "Brute: *holds his gauntlet next to the dent* ...That's my hand.",
	"gunslinger": "Gunslinger: ...That's my round.",
	"vampire": "Vampire: I remember his taste. I did not remember his face.",
}
## The dent, per hero credited.
const DENTS: Dictionary = {
	"brute": "gauntlet", "gunslinger": "ricochet", "vampire": "Claw marks",
	"necromancer": "bones", "engineer": "Turret shrapnel", "duelist": "clean thrust",
}


## Every line of [param title] for [param ctx], as "Speaker: text"; at a
## choice, response [param pick] is taken (and listed as "> text").
func _run(ctx: DialogueContext, title: String, pick: int = 0) -> Array[String]:
	var res: DialogueResource = load(FILE) as DialogueResource
	var out: Array[String] = []
	var line: DialogueLine = await DialogueBox.manager().get_next_dialogue_line(res, title, [ctx])
	while line != null:
		out.append("%s: %s" % [line.character, line.text])
		var next: String = line.next_id
		if not line.responses.is_empty():
			var r: DialogueResponse = line.responses[pick] as DialogueResponse
			out.append("> " + r.text)
			next = r.next_id
		line = await DialogueBox.manager().get_next_dialogue_line(res, next, [ctx])
	return out


## A save with Tobin tagged (kill [param kill], by [param killer]) and the
## quest at stage index [param stage] (-1 not started, 6 done).
func _data(stage: int, kill: int = 37, killer: String = "gunslinger") -> SaveData:
	var data := SaveData.new()
	data.time_phase = SaveData.PHASE_NIGHT
	if kill > 0:
		MilitiaLog.record(data.region(&"citadel"), kill, StringName(killer))
	if stage >= 0:
		data.quests[QUEST] = {"stage": stage, "done": stage >= Kill34.STAGE_COUNT}
	return data


func _ctx(hero: String, data: SaveData) -> DialogueContext:
	var ctx := DialogueContext.make(hero, data)
	ctx.quest_handler = func(_id: StringName) -> void: pass
	return ctx


static func _by(lines: Array[String], speaker: String) -> Array:
	return lines.filter(func(l: String) -> bool: return l.begins_with(speaker + ":"))


static func _has(lines: Array[String], part: String) -> bool:
	return lines.any(func(l: String) -> bool: return l.contains(part))


## No hero but [param hero] speaks in [param lines].
func _only(lines: Array[String], hero: String) -> void:
	for other: String in HEROES:
		if other != hero:
			assert_array(_by(lines, other.capitalize())).override_failure_message(str(lines)).is_empty()


# --- Nell ---

func test_nell_waits_for_her_da_before_tobin() -> void:
	for hero: String in HEROES:
		var lines: Array[String] = await _run(_ctx(hero, _data(-1, 0)), "nell_waiting")
		assert_array(lines).is_equal(["Nell: My da's on patrol. He'll be back for supper.",
			"Nell: *She holds the lunch pail in both hands.*"])


func test_nell_tells_of_the_lunch_pail_and_each_hero_answers() -> void:
	for hero: String in HEROES:
		var lines: Array[String] = await _run(_ctx(hero, _data(-1)), "nell")
		assert_str(lines[0]).is_equal(
			"Nell: He said one more season and the debt's paid. He's late. He's never late. I brought his lunch.")
		assert_int(_by(lines, hero.capitalize()).size()).is_greater_equal(1)
		_only(lines, hero)
		assert_str(lines[-1]).is_equal("Nell: Tobin Ashe. They keep the names in the Barracks.")
	assert_bool((await _run(_ctx("brute", _data(-1)), "nell")).has("Brute: We'll find your dad.")).is_true()
	assert_bool((await _run(_ctx("gunslinger", _data(-1)), "nell")).has(
		"Gunslinger: Militia, huh. ...Which patrol?")).is_true()
	assert_bool((await _run(_ctx("vampire", _data(-1)), "nell")).has(
		"Vampire: Soldiers seldom come home, child. ...Forgive me. We will look.")).is_true()


func test_nell_while_you_search() -> void:
	for stage: int in range(1, Kill34.RETURN_STAGE):
		var lines: Array[String] = await _run(_ctx("brute", _data(stage)), "nell")
		assert_array(lines).is_equal(["Nell: Did they know where he is?",
			"Nell: *She doesn't wait for an answer. She goes back to watching the road.*"])


func test_the_return_offers_the_truth_or_a_lie_and_sets_one_choice_flag() -> void:
	for pick: int in [0, 1]:
		for hero: String in HEROES:
			var data: SaveData = _data(Kill34.RETURN_STAGE)
			var lines: Array[String] = await _run(_ctx(hero, data), "nell", pick)
			assert_bool(lines.has("Nell: Did you find him? Did he say anything?")).is_true()
			assert_bool(lines.has("> Tell the truth" if pick == 0 else "> Lie (\"We didn't find him.\")")) \
				.override_failure_message(str(lines)).is_true()
			assert_str(String(Kill34.choice(data))).is_equal(String(Kill34.OPTIONS[pick]))
			assert_bool(data.flag(QuestRules.choice_flag(QUEST, Kill34.OPTIONS[1 - pick]))).is_false()
			if pick == 0:
				assert_bool(lines.has("Nell: *Then she takes the helmet.* Thank you for telling me.")).is_true()
			else:
				assert_bool(lines.has("Nell: *She nods.* Then I'll wait.")).is_true()
			# Nothing else changed in the save.
			assert_int(data.wallet.cores).is_equal(0)
			assert_array(data.key_items).is_empty()
			assert_array(data.stamps).is_empty()


func test_after_a_lie_she_keeps_waiting() -> void:
	var data: SaveData = _data(Kill34.STAGE_COUNT)
	data.set_flag(QuestRules.choice_flag(QUEST, Kill34.LIE), true)
	var lines: Array[String] = await _run(_ctx("vampire", data), "nell")
	assert_array(lines).is_equal(["Nell: He said one more season.",
		"Nell: *She holds the lunch pail in both hands and watches the road.*"])


func test_nells_after_boss_line_comes_first_only_before_her_quest() -> void:
	var before: SaveData = _data(-1)
	before.set_flag(QuestGate.BOSS_FLAG, true)
	var lines: Array[String] = await _run(_ctx("brute", before), "nell")
	assert_str(lines[0]).contains("the Collector's gone")
	var during: SaveData = _data(2)
	during.set_flag(QuestGate.BOSS_FLAG, true)
	lines = await _run(_ctx("brute", during), "nell")
	assert_bool(_has(lines, "Collector")).is_false()
	var waiting: SaveData = _data(-1, 0)
	waiting.set_flag(QuestGate.BOSS_FLAG, true)
	lines = await _run(_ctx("brute", waiting), "nell_waiting")
	assert_str(lines[0]).contains("Collector's gone")


# --- the paper trail ---

func test_the_roster_shows_him_pending_once_you_look() -> void:
	var lines: Array[String] = await _run(_ctx("brute", _data(1)), "roster")
	assert_array(lines).is_equal(
		["Roster: ASHE, T. Walker, City Patrol. Enlisted against family debt. Status: pending."])
	lines = await _run(_ctx("brute", _data(-1)), "roster")
	assert_bool(_has(lines, "ASHE")).is_false()


func test_the_orderly_shrugs_and_each_hero_answers() -> void:
	for hero: String in HEROES:
		var lines: Array[String] = await _run(_ctx(hero, _data(Kill34.ORDERLY_STAGE)), "orderly")
		assert_bool(_has(lines, "Nobody comes back from patrol wounded anymore.")).is_true()
		assert_int(_by(lines, hero.capitalize()).size()).is_equal(1)
		_only(lines, hero)
		assert_str(lines[-1]).is_equal("Orderly: Try the Lost & Found. That's where the helmets go.")
	var idle: Array[String] = await _run(_ctx("brute", _data(-1)), "orderly")
	assert_array(idle).is_equal(["Orderly: Twenty beds. All made. Nobody in them."])


func test_the_helmet_tag_shows_tobins_real_kill_number() -> void:
	for kill: int in [34, 37, 52]:
		var lines: Array[String] = await _run(_ctx("brute", _data(Kill34.HELMET_STAGE, kill)), "helmet")
		assert_bool(lines.has("Shelf: One tag reads: \"Recovered, city patrol. Region count: %d.\"" % kill)) \
			.override_failure_message(str(lines)).is_true()
		assert_bool(_has(lines, "HOME SOON")).is_true()


func test_the_dent_is_the_killers_and_only_the_killer_speaks() -> void:
	for killer: String in DENTS:
		for hero: String in HEROES:
			var lines: Array[String] = await _run(_ctx(hero, _data(Kill34.HELMET_STAGE, 40, killer)), "helmet")
			assert_bool(_has(lines, DENTS[killer])).override_failure_message("%s %s" % [killer, lines]).is_true()
			for other: String in DENTS:
				if other != killer:
					assert_bool(_has(lines, DENTS[other])).is_false()
			if hero == killer:
				assert_str(lines[-1]).is_equal(KILLER_LINES[hero])
			else:
				for h: String in HEROES:
					assert_array(_by(lines, h.capitalize())).is_empty()


func test_the_helmet_before_its_stage_is_a_shelf() -> void:
	var lines: Array[String] = await _run(_ctx("brute", _data(Kill34.ORDERLY_STAGE)), "helmet")
	assert_array(lines).is_equal(["Shelf: A shelf of dented militia helmets, each with a paper tag."])


func test_the_quartermaster_hands_over_the_envelope_at_his_stage_only() -> void:
	var data: SaveData = _data(Kill34.ENVELOPE_STAGE)
	var lines: Array[String] = await _run(_ctx("gunslinger", data), "quartermaster")
	assert_bool(lines.has("Quartermaster: Back pay for T. Ashe. Nobody's claimed it. "
		+ "Finder's fee goes to whoever brings the helmet in. Regulation.")).is_true()
	# The Core is the quest's, not the dialogue's.
	assert_int(data.wallet.cores).is_equal(0)
	lines = await _run(_ctx("gunslinger", _data(-1)), "quartermaster")
	assert_array(lines).is_equal(["Quartermaster: Boots, scarves, helmets. Sign for what you take. Return what's left."])


func test_the_file_sets_only_the_choice() -> void:
	var text: String = FileAccess.get_file_as_string(FILE)
	var sets: PackedStringArray = []
	for line: String in text.split("\n"):
		var l: String = line.strip_edges()
		if l.begins_with("do ") or l.begins_with("set "):
			sets.append(l)
	assert_int(sets.size()).is_equal(2)
	for l: String in sets:
		assert_str(l).starts_with("do choose(\"quest_kill_34\"")
