extends GdUnitTestSuite
## Slice 4 chunk 7 (plan section 4.8 quest 2; Side Quests doc, Side Quest 1):
## *Pending Deceased*'s dialogue, run headless through DialogueContext for
## every branch and every hero in the game (the Brute, the Gunslinger, the
## Vampire). Each hero says only their own lines; the six clues say what
## the doc says; Pendleworth's memory is a response at the windows' stage;
## the slip line at Window 1 shows only while the slip has room; nobody sets
## anything (the rule 2 search test covers rewards).

const FILE: String = PendingDeceased.DIALOGUE
const QUEST: StringName = PendingDeceased.QUEST
const HEROES: Array[String] = ["brute", "gunslinger", "vampire"]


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
## 3 done).
func _data(stage: int) -> SaveData:
	var data := SaveData.new()
	if stage >= 0:
		data.quests[QUEST] = {"stage": stage, "done": stage >= PendingDeceased.STAGE_COUNT}
	return data


func _ctx(hero: String, data: SaveData) -> DialogueContext:
	var ctx := DialogueContext.make(hero, data)
	ctx.quest_handler = func(_id: StringName) -> void: pass
	return ctx


static func _by(lines: Array[String], speaker: String) -> Array:
	return lines.filter(func(l: String) -> bool: return l.begins_with(speaker + ":"))


static func _has(lines: Array[String], part: String) -> bool:
	return lines.any(func(l: String) -> bool: return l.contains(part))


func _check_reactions(title: String, stage: int) -> Dictionary:
	var out: Dictionary = {}
	for hero: String in HEROES:
		var lines: Array[String] = await _run(_ctx(hero, _data(stage)), title)
		assert_int(_by(lines, hero.capitalize()).size()) \
			.override_failure_message("%s %d %s: %s" % [title, stage, hero, lines]).is_equal(1)
		for other: String in HEROES:
			if other != hero:
				assert_array(_by(lines, other.capitalize())).is_empty()
		out[hero] = lines
	return out


# --- Pendleworth ---

func test_pendleworth_has_been_next_for_forty_years_and_hands_over_ticket_9812() -> void:
	var by_hero: Dictionary = await _check_reactions("pendleworth", -1)
	var lines: Array[String] = by_hero["brute"]
	assert_bool(_has(lines, "I'm next. I've been next for forty years.")).is_true()
	assert_bool(_has(lines, "#9,812")).is_true()
	assert_bool(_has(lines, "Stamp Card")).is_true()
	assert_bool(_has(by_hero["brute"], "Can I punch the windows?")).is_true()
	assert_bool(_has(by_hero["gunslinger"], "Citadel's working as intended.")).is_true()
	assert_bool(_has(by_hero["vampire"], "Even death bows to paperwork here.")).is_true()
	assert_bool(lines.any(func(l: String) -> bool: return l.begins_with(">"))).is_false()


func test_at_the_windows_he_remembers_final_processing_when_asked() -> void:
	var memory: Array[String] = await _run(_ctx("brute", _data(1)), "pendleworth", 0)
	assert_str(memory[0]).is_equal("Pendleworth: Any luck?")
	assert_bool(_has(memory, "Final Processing requires Medical Confirmation and proof of payment.")).is_true()
	assert_bool(_has(memory, "I used to say that a lot.")).is_true()
	var window: Array[String] = await _run(_ctx("brute", _data(1)), "pendleworth", 1)
	assert_bool(_has(window, "Nobody, as long as I can remember.")).is_true()
	var wait: Array[String] = await _run(_ctx("brute", _data(1)), "pendleworth", 2)
	assert_str(wait[-1]).is_equal("Pendleworth: Take your time. I have.")
	# Not the reveal yet.
	for lines: Array[String] in [memory, window, wait]:
		assert_bool(_has(lines, "It was me.")).is_false()


func test_after_a_rejection_he_stays_cheerful() -> void:
	var data: SaveData = _data(1)
	var fresh: Array[String] = await _run(_ctx("vampire", data), "pendleworth")
	assert_bool(_has(fresh, "Happened to me eleven thousand times.")).is_false()
	data.set_counter(PendingDeceased.TICKET, 9813)
	var after: Array[String] = await _run(_ctx("vampire", data), "pendleworth")
	assert_str(after[0]).is_equal("Pendleworth: Rejected? Happens to everyone. Happened to me eleven thousand times.")


func test_at_window_one_it_was_him_all_along() -> void:
	var by_hero: Dictionary = await _check_reactions("pendleworth", 2)
	for hero: String in HEROES:
		var lines: Array[String] = by_hero[hero]
		assert_bool(_has(lines, "E. PENDLEWORTH, Final Processing")).is_true()
		assert_bool(_has(lines, "It was me. I was Final Processing.")).is_true()
		assert_bool(_has(lines, "Nobody's been processed in forty years.")).is_true()
		assert_bool(_has(lines, "Permanent.")).is_true()
		# A fresh slip has room: he stamps it.
		assert_bool(_has(lines, "stamps it FINAL PROCESSING")).is_true()


func test_the_slip_line_shows_only_while_the_slip_has_room_and_he_has_not_stamped() -> void:
	var full: SaveData = _data(2)
	full.stamps.append_array([&"debug_1", &"debug_2", &"debug_3"] as Array[StringName])
	assert_bool(_has(await _run(_ctx("brute", full), "pendleworth"), "stamps it FINAL PROCESSING")).is_false()
	var quartus: SaveData = _data(2)
	quartus.stamps.append(&"notary_bureau_terrace")
	assert_bool(_has(await _run(_ctx("brute", quartus), "pendleworth"), "stamps it FINAL PROCESSING")).is_false()
	var one: SaveData = _data(2)
	one.stamps.append(&"collateral")
	assert_bool(_has(await _run(_ctx("brute", one), "pendleworth"), "stamps it FINAL PROCESSING")).is_true()


func test_after_the_quest_only_his_ticket_stub_is_left() -> void:
	for hero: String in HEROES:
		var lines: Array[String] = await _run(_ctx(hero, _data(3)), "pendleworth")
		assert_array(lines).is_equal(["Pendleworth: *The bench is empty. On it lies a ticket stub: number 1.*"])


func test_his_after_boss_line_comes_first_only_before_the_quest_starts() -> void:
	var before: SaveData = _data(-1)
	before.set_flag(QuestGate.BOSS_FLAG, true)
	var lines: Array[String] = await _run(_ctx("brute", before), "pendleworth")
	assert_str(lines[0]).starts_with("Pendleworth: The Collector's beaten")
	assert_str(lines[1]).starts_with("Pendleworth: Oh! Hello.")
	var started: SaveData = _data(1)
	started.set_flag(QuestGate.BOSS_FLAG, true)
	assert_bool(_has(await _run(_ctx("brute", started), "pendleworth"), "Collector's beaten")).is_false()


# --- the clues ---

func test_the_clues_say_what_the_doc_says() -> void:
	var want: Dictionary = {
		"hall_poster": "Poster: EXISTENCE COMES FIRST. Citadel Motto, Est. Forever.",
		"hall_leaflet": "Leaflet: Residents must first prove they exist. Non-existent residents will be fined.",
		"hall_plaque": "Plaque: All staff must exist. This includes management.",
		"hall_note": "Note: All fees are billed to your registered address. No address, no bill. No bill, no payment. No payment, no exceptions.",
	}
	for title: String in want:
		for stage: int in [-1, 1, 3]:
			var lines: Array[String] = await _run(_ctx("gunslinger", _data(stage)), title)
			assert_array(lines).is_equal([want[title]])


func test_mrs_higgle_knows_what_the_doctor_needs() -> void:
	for stage: int in [-1, 1, 2]:
		var lines: Array[String] = await _run(_ctx("brute", _data(stage)), "higgle")
		assert_bool(_has(lines, "Two hundred and twelve")).is_true()
		assert_bool(_has(lines, "where you live *and* where you work")).is_true()
		assert_array(_by(lines, "Mrs. Higgle")).has_size(lines.size())
	var done: Array[String] = await _run(_ctx("brute", _data(3)), "higgle")
	assert_bool(_has(done, "PROCESSED")).is_true()


func test_the_file_sets_nothing() -> void:
	var text: String = FileAccess.get_file_as_string(FILE)
	for word: String in ["do ", "set ", "choose(", "advance_quest"]:
		for line: String in text.split("\n"):
			if line.strip_edges().begins_with("#"):
				continue
			assert_bool(line.strip_edges().begins_with(word) or line.contains("[" + word)) \
				.override_failure_message(line).is_false()
