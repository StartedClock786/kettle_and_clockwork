extends GdUnitTestSuite
## Slice 4 chunk 6 (plan section 4.8 quest 1; Side Quests doc, Side Quest 6):
## *Collateral*'s dialogue, run headless through DialogueContext for every
## branch and every hero in the game (the Brute, the Gunslinger, the
## Vampire). Each hero says only their own lines; the return's two choices
## set one choice flag each and say the same Core line; the slip line shows
## only while the slip has room; the ledger shows the entry once the Matron
## has read it, and PAID after Ivy. The file sets nothing but the choice
## (the rule 2 search test covers rewards).

const FILE: String = Collateral.DIALOGUE
const QUEST: StringName = Collateral.QUEST
const HEROES: Array[String] = ["brute", "gunslinger", "vampire"]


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


## A save with the quest at stage index [param stage] (-1 not started,
## 4 done) and the flags the earlier stages set.
func _data(stage: int) -> SaveData:
	var data := SaveData.new()
	if stage >= 0:
		data.quests[QUEST] = {"stage": stage, "done": stage >= Collateral.STAGE_COUNT}
	if stage > Collateral.WINDOW_STAGE:
		data.set_flag(Collateral.LEFT_FLAG, true)
	return data


func _ctx(hero: String, data: SaveData) -> DialogueContext:
	var ctx := DialogueContext.make(hero, data)
	ctx.quest_handler = func(_id: StringName) -> void: pass
	return ctx


static func _by(lines: Array[String], speaker: String) -> Array:
	return lines.filter(func(l: String) -> bool: return l.begins_with(speaker + ":"))


static func _has(lines: Array[String], part: String) -> bool:
	return lines.any(func(l: String) -> bool: return l.contains(part))


## Each hero answers in [param title] at [param stage] at least
## [param min_own] times; the others never do. Returns the lines per hero.
func _check_reactions(title: String, stage: int, min_own: int = 1) -> Dictionary:
	var out: Dictionary = {}
	for hero: String in HEROES:
		var lines: Array[String] = await _run(_ctx(hero, _data(stage)), title)
		assert_int(_by(lines, hero.capitalize()).size()) \
			.override_failure_message("%s %d %s: %s" % [title, stage, hero, lines]).is_greater_equal(min_own)
		for other: String in HEROES:
			if other != hero:
				assert_array(_by(lines, other.capitalize())).is_empty()
		out[hero] = lines
	return out


# --- Edmund ---

func test_edmund_asks_for_the_loaf_to_be_taken_to_ivy() -> void:
	var lines: Dictionary = await _check_reactions("edmund", -1)
	for hero: String in HEROES:
		var l: Array[String] = lines[hero]
		assert_str(l[0]).starts_with("Edmund: Morning.")
		assert_bool(l.has("Edmund: Would you take this to the Collateral Ward? For a girl named Ivy.")).is_true()
		assert_bool(l.has("Edmund: Well. She'd be grown now.")).is_true()
		assert_str(l[-1]).is_equal("Edmund: Just the loaf. Don't ask me why.")
	assert_bool((lines["brute"] as Array).has("Brute: Bread delivery. Easy.")).is_true()
	assert_bool(_has(lines["gunslinger"], "That's a confession.")).is_true()
	assert_bool(_has(lines["vampire"], "what it cost him to learn to")).is_true()


func test_edmund_while_the_loaf_is_out_points_up_the_row() -> void:
	for stage: int in [1, 2]:
		for hero: String in HEROES:
			var lines: Array[String] = await _run(_ctx(hero, _data(stage)), "edmund")
			assert_array(lines).is_equal(["Edmund: The Ward's up the row. The door with the bars on the inside.",
				"Edmund: Ask for Ivy."])


func test_the_return_offers_tell_or_not_and_sets_one_choice_flag() -> void:
	for pick: int in [0, 1]:
		for hero: String in HEROES:
			var data: SaveData = _data(Collateral.RETURN_STAGE)
			var lines: Array[String] = await _run(_ctx(hero, data), "edmund", pick)
			assert_bool(lines.has("> Tell him" if pick == 0 else "> Don't tell him")).is_true()
			var option: StringName = Collateral.OPTIONS[pick]
			assert_str(String(Collateral.choice(data))).is_equal(String(option))
			assert_bool(data.flag(QuestRules.choice_flag(QUEST, Collateral.OPTIONS[1 - pick]))).is_false()
			# The same Core line whichever choice: the Core is the quest's.
			assert_str(lines[-1]).contains("Twenty years I've been saving it. For when she came home.")
			if pick == 0:
				assert_bool(lines.has("Edmund: Three coppers. I had three coppers by spring.")).is_true()
			else:
				assert_bool(_has(lines, "He wraps a fresh one for tomorrow")).is_true()
				assert_bool(_has(lines, "Three coppers. I had three coppers by spring.")).is_false()
			# Nothing else changed in the save.
			assert_array(data.stamps).is_empty()
			assert_int(data.wallet.cores).is_equal(0)
			assert_array(data.key_items).is_empty()


func test_a_second_choice_replaces_the_first() -> void:
	var data: SaveData = _data(Collateral.RETURN_STAGE)
	await _run(_ctx("brute", data), "edmund", 0)
	await _run(_ctx("brute", data), "edmund", 1)
	assert_str(String(Collateral.choice(data))).is_equal("dont_tell")
	assert_bool(data.flag(&"choice_collateral_tell")).is_false()


func test_edmund_after_the_quest_remembers_the_choice() -> void:
	var told: SaveData = _data(Collateral.STAGE_COUNT)
	told.set_flag(&"choice_collateral_tell", true)
	var a: Array[String] = await _run(_ctx("brute", told), "edmund")
	assert_array(a).has_size(1)
	assert_str(a[0]).contains("She knows where I am.")
	var not_told: SaveData = _data(Collateral.STAGE_COUNT)
	not_told.set_flag(&"choice_collateral_dont_tell", true)
	var b: Array[String] = await _run(_ctx("brute", not_told), "edmund")
	assert_array(b).has_size(1)
	assert_str(b[0]).contains("Somebody might come for it.")


# --- the Matron ---

func test_the_matron_reads_the_ledger_at_stage_one() -> void:
	var lines: Dictionary = await _check_reactions("matron", Collateral.WARD_STAGE, 2)
	for hero: String in HEROES:
		var l: Array[String] = lines[hero]
		assert_str(l[0]).is_equal("Matron: A loaf? For Ivy? From whom?")
		assert_bool(l.has("Matron: Debt: 3 copper, flour, Baker's Row. Paid in collateral: 1 minor, female, age 6. Surrendered by: E. Tallow.")).is_true()
		assert_bool(_has(l, "three coppers short on flour")).is_true()
		assert_bool(l.has("Matron: She waited at the window every day for a year. Said her da was coming back with the coppers. Then she stopped.")).is_true()


func test_the_matron_before_during_and_after() -> void:
	var before: Array[String] = await _run(_ctx("gunslinger", _data(-1)), "matron")
	assert_str(before[-1]).is_equal("Matron: Nobody's been released.")
	var at_window: Array[String] = await _run(_ctx("gunslinger", _data(2)), "matron")
	assert_array(at_window).has_size(1)
	assert_str(at_window[0]).contains("intake window")
	for stage: int in [3, 4]:
		var after: Array[String] = await _run(_ctx("gunslinger", _data(stage)), "matron")
		assert_str(after[0]).is_equal("Matron: Her desk's empty. Twenty years, and it's empty.")
		assert_array(_by(after, "Gunslinger")).is_empty()


# --- Ivy ---

func test_ivys_scene_with_each_hero() -> void:
	var lines: Dictionary = await _check_reactions("ivy", Collateral.WINDOW_STAGE, 2)
	for hero: String in HEROES:
		var l: Array[String] = lines[hero]
		assert_bool(l.has("Ivy: Three coppers. That's what I cost.")).is_true()
		assert_bool(l.has("Ivy: He knows where I am. He's always known.")).is_true()
		assert_bool(_has(l, "on paper she's still ours")).is_true()
		assert_bool(l.has("%s: *puts three coppers on the counter* Debt of E. Tallow. Paid in full." % hero.capitalize())).is_true()
		assert_bool(l.has("Ivy: PAID. *THUNK.*")).is_true()
		assert_bool(l.has("Ivy: Three coppers. Twenty years. It was only ever three coppers.")).is_true()
		assert_str(l[-1]).contains("walks out of the Ward through the front door")
		# With room on the slip, she stamps it too.
		assert_bool(_has(l, "stamps that too")).is_true()
	assert_bool(_has(lines["brute"], "sits down on the floor next to the window")).is_true()
	assert_bool(_has(lines["gunslinger"], "Sorry it was us.")).is_true()
	assert_bool(_has(lines["vampire"], "I have centuries.")).is_true()


func test_ivy_mentions_the_slip_only_while_it_has_room() -> void:
	var full: SaveData = _data(Collateral.WINDOW_STAGE)
	full.stamps.append_array([&"debug_1", &"debug_2", &"debug_3"] as Array[StringName])
	var a: Array[String] = await _run(_ctx("brute", full), "ivy")
	assert_bool(_has(a, "stamps that too")).is_false()
	var crumb: SaveData = _data(Collateral.WINDOW_STAGE)
	crumb.stamps.append(&"notary_bakers_row")
	var b: Array[String] = await _run(_ctx("brute", crumb), "ivy")
	assert_bool(_has(b, "stamps that too")).is_false()
	assert_bool(b.has("Ivy: PAID. *THUNK.*")).is_true()


func test_another_active_hero_still_puts_the_coppers_down() -> void:
	var lines: Array[String] = await _run(_ctx("duelist", _data(Collateral.WINDOW_STAGE)), "ivy")
	assert_bool(lines.has("Ivy: *Three coppers on the counter. Debt of E. Tallow. Paid in full.*")).is_true()
	for hero: String in HEROES:
		assert_array(_by(lines, hero.capitalize())).is_empty()


func test_ivy_before_her_stage_is_only_intake() -> void:
	var before: Array[String] = await _run(_ctx("brute", _data(-1)), "ivy")
	assert_array(before).is_equal(["Ivy: Intake window. Name of the debtor?", "Ivy: No debtor, no intake. Next."])
	var early: Array[String] = await _run(_ctx("brute", _data(1)), "ivy")
	assert_array(early).is_equal(["Ivy: Intake window. Name of the debtor?", "Ivy: Bread isn't a form. Speak to the Matron."])


# --- the ledger ---

func test_the_ledger_shows_the_entry_after_the_matron_and_paid_after_ivy() -> void:
	for stage: int in [-1, 0]:
		var blank: Array[String] = await _run(_ctx("brute", _data(stage)), "ledger")
		assert_array(blank).is_equal(["Ledger: Rows and rows of names, debts and dates. Under Released, every line is blank."])
	for stage: int in [1, 2]:
		var entry: Array[String] = await _run(_ctx("brute", _data(stage)), "ledger")
		assert_array(entry).has_size(1)
		assert_str(entry[0]).contains("Surrendered by: E. Tallow.")
	for stage: int in [3, 4]:
		var paid: Array[String] = await _run(_ctx("brute", _data(stage)), "ledger")
		assert_array(paid).has_size(2)
		assert_str(paid[1]).is_equal("Ledger: Across the entry, in fresh red ink: PAID.")


# --- the file ---

func test_the_file_has_the_four_people_and_sets_nothing_but_the_choice() -> void:
	var res: DialogueResource = load(FILE) as DialogueResource
	for title: String in ["edmund", "matron", "ivy", "ledger"]:
		assert_bool(res.titles.has(title)).override_failure_message(title).is_true()
	var text: String = FileAccess.get_file_as_string(FILE)
	var mutations: Array[String] = []
	for raw: String in text.split("\n"):
		var l: String = raw.strip_edges()
		if l.begins_with("do ") or l.begins_with("set "):
			mutations.append(l)
	for m: String in mutations:
		assert_str(m).starts_with('do choose("quest_collateral", ')
	assert_int(mutations.size()).is_equal(2)
