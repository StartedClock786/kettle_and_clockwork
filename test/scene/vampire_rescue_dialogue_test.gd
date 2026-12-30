extends GdUnitTestSuite
## Slice 3 chunk 18 (Vampire Rescue Quest doc section 4): the rescue's
## dialogue, run headless through DialogueContext for every branch. Only the
## Brute and the Gunslinger have party reactions (nobody else can be in the
## party before she is), each says only their own line, and the file pays
## nothing (the rule 2 search test covers it); the quay scene sets
## vampire_quay_seen.

const FILE: String = "res://dialogue/vampire_rescue.dialogue"
const QUEST: StringName = &"quest_vampire_rescue"
const STARTERS: Array[String] = ["brute", "gunslinger"]


## Every line of [param title] for [param ctx], as "Speaker: text".
func _run(ctx: DialogueContext, title: String) -> Array[String]:
	var res: DialogueResource = load(FILE) as DialogueResource
	var out: Array[String] = []
	var line: DialogueLine = await DialogueBox.manager().get_next_dialogue_line(res, title, [ctx])
	while line != null:
		out.append("%s: %s" % [line.character, line.text])
		line = await DialogueBox.manager().get_next_dialogue_line(res, line.next_id, [ctx])
	return out


## A save with the quest at stage index [param stage] (-1 not started, 9 done).
func _data(stage: int) -> SaveData:
	var data := SaveData.new()
	if stage >= 0:
		data.quests[QUEST] = {"stage": stage, "done": stage >= 9}
	return data


func _ctx(hero: String, data: SaveData, flags: Array[String] = []) -> DialogueContext:
	var ctx := DialogueContext.make(hero, data)
	ctx.party = [hero, "brute" if hero != "brute" else "gunslinger"]
	ctx.quest_handler = func(_id: StringName) -> void: pass
	for f: String in flags:
		data.set_flag(StringName(f), true)
	return ctx


static func _by(lines: Array[String], speaker: String) -> Array:
	return lines.filter(func(l: String) -> bool: return l.begins_with(speaker + ":"))


## Each starter answers in [param title] at [param stage]; the other never
## does. Returns the lines per hero.
func _check_reactions(title: String, stage: int, min_own: int = 1) -> Dictionary:
	var out: Dictionary = {}
	for hero: String in STARTERS:
		var lines: Array[String] = await _run(_ctx(hero, _data(stage)), title)
		var own: Array = _by(lines, hero.capitalize())
		assert_int(own.size()).override_failure_message("%s %d %s: %s" % [title, stage, hero, lines]) \
			.is_greater_equal(min_own)
		for other: String in STARTERS:
			if other != hero:
				assert_array(_by(lines, other.capitalize())).is_empty()
		out[hero] = lines
	return out


func test_the_voice_asks_for_his_tailor_and_points_to_the_mill() -> void:
	var lines: Dictionary = await _check_reactions("falls", 0)
	for hero: String in STARTERS:
		var l: Array[String] = lines[hero]
		assert_str(l[0]).is_equal("Voice: You there! Yes, you. Has my tailor sent you?")
		assert_bool(l.any(func(s: String) -> bool: return s.contains("Running water"))).is_true()
		assert_bool(l.any(func(s: String) -> bool: return s.contains("mill upstream"))).is_true()
		assert_bool(l.any(func(s: String) -> bool: return s.contains("dreadful cough"))).is_true()
	# Only the Gunslinger asks which Tax Lord and spots the wheel.
	assert_bool((lines["gunslinger"] as Array).any(func(s: String) -> bool:
		return s.contains("The Tax Lord. The only one."))).is_true()
	assert_bool((lines["brute"] as Array).any(func(s: String) -> bool:
		return s.contains("The only one"))).is_false()


func test_before_the_quest_starts_the_falls_say_the_first_conversation() -> void:
	var lines: Array[String] = await _run(_ctx("brute", _data(-1)), "falls")
	assert_str(lines[0]).contains("Has my tailor sent you?")


func test_telling_him_it_has_been_two_hundred_years() -> void:
	var lines: Dictionary = await _check_reactions("falls", 3, 3)
	for hero: String in STARTERS:
		var l: Array[String] = lines[hero]
		assert_str(l[0]).is_equal("Voice: Ah, you're back. Is the coat ready?")
		assert_bool(l.has("Voice: ...Three.")).is_true()
		assert_str(l[-1]).is_equal(hero.capitalize() + ": Taxes.")


func test_the_falls_between_stages_say_one_short_line() -> void:
	for stage: int in [1, 2, 4, 5, 6]:
		var lines: Array[String] = await _run(_ctx("brute", _data(stage)), "falls")
		assert_int(lines.size()).override_failure_message("%d: %s" % [stage, lines]).is_equal(1)
		assert_str(lines[0]).starts_with("Voice:")


func test_the_miller_first_visit_tells_of_the_contract() -> void:
	var lines: Dictionary = await _check_reactions("miller", 1)
	for hero: String in STARTERS:
		var l: Array[String] = lines[hero]
		assert_str(l[0]).is_equal("Miller: Stop the wheel? Can't. Contract says it turns.")
		assert_bool(l.any(func(s: String) -> bool: return s.contains("Until the debt is settled"))).is_true()
		assert_bool(l.any(func(s: String) -> bool: return s.contains("Customs House"))).is_true()
		assert_str(l[-1]).contains("fish with a hat")


func test_the_miller_told_whose_debt_says_show_me() -> void:
	var lines: Dictionary = await _check_reactions("miller", 4)
	for hero: String in STARTERS:
		var l: Array[String] = lines[hero]
		assert_str(l[0]).is_equal("Miller: The Customs House said what?")
		assert_str(l[-1]).is_equal("Miller: Show me.")


func test_the_miller_otherwise_and_after_the_quest() -> void:
	for stage: int in [-1, 0, 2, 3, 5, 6, 7, 8]:
		var lines: Array[String] = await _run(_ctx("gunslinger", _data(stage)), "miller")
		assert_array(_by(lines, "Gunslinger")).override_failure_message("%d" % stage).is_empty()
		assert_str(lines[0]).starts_with("Miller:")
	var after: Array[String] = await _run(_ctx("brute", _data(9)), "miller")
	assert_array(after).is_equal(["Miller: Flour. Just flour. For me. Feels like a holiday."])
	var with_him: Array[String] = await _run(_ctx("vampire", _data(9)), "miller")
	assert_array(with_him).is_equal(["Miller: Flour. Just flour. For me. Feels like a holiday.",
		"Miller: ...Sorry about the two hundred years.",
		"Vampire: Not your doing. Your coffee, however, is."])


func test_the_customs_clerk_reads_the_ledger_at_stage_three() -> void:
	var lines: Dictionary = await _check_reactions("customs_clerk", 2)
	for hero: String in STARTERS:
		var l: Array[String] = lines[hero]
		assert_bool(l.any(func(s: String) -> bool: return s.contains("Creditor: the Countess"))).is_true()
		assert_bool(l.has("Customs Clerk: ...Huh. The Crown owes her the Crown.")).is_true()


func test_the_customs_clerk_before_after_and_on_the_alarm() -> void:
	var before: Array[String] = await _run(_ctx("brute", _data(1)), "customs_clerk")
	assert_str(before[-1]).is_equal("Customs Clerk: Nothing? Then mind the drips.")
	var still: Array[String] = await _run(_ctx("brute", _data(3)), "customs_clerk")
	assert_array(still).is_equal(["Customs Clerk: Still open. Still compounding. I've checked twice."])
	var data: SaveData = _data(6)
	var alarm: Array[String] = await _run(_ctx("brute", data, ["gaol_alarm_raised"]), "customs_clerk")
	assert_str(alarm[0]).contains("Form 9")
	var done: Array[String] = await _run(_ctx("brute", _data(9)), "customs_clerk")
	assert_str(done[0]).contains("I'm writing one")


func test_the_cell() -> void:
	var lines: Dictionary = await _check_reactions("cell", 6)
	for hero: String in STARTERS:
		var l: Array[String] = lines[hero]
		assert_str(l[0]).is_equal("Countess: Two hundred years. And not one of you thought to bring tea.")
		assert_str(l[-1]).contains("more deserving necks")
	assert_bool((lines["brute"] as Array).has("Brute: Lean on me.")).is_true()
	assert_bool((lines["gunslinger"] as Array).has("Gunslinger: You're not biting me.")).is_true()


func test_the_quay_sets_its_flag_with_his_partners_line() -> void:
	for partner: String in STARTERS:
		var data: SaveData = _data(8)
		var ctx := DialogueContext.make("vampire", data)
		ctx.party = ["vampire", partner]
		var lines: Array[String] = await _run(ctx, "quay")
		assert_str(lines[0]).is_equal("Vampire: I lent them enough for a town hall.")
		assert_array(_by(lines, partner.capitalize())).has_size(1)
		assert_str(lines[-1]).contains("owes me rather a lot of money")
		assert_bool(data.flag(&"vampire_quay_seen")).is_true()
