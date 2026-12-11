extends GdUnitTestSuite
## Slice 3 chunk 12 (plan section 4.10): the Tax Office clerk's and the
## stand-in notaries' dialogue, run headless through DialogueContext. The
## clerk says "Appointment only." and a different line for every stamp
## count, and his own line once the appointment is kept; he issues the slip
## only by setting its flag (the quest gives it). Each notary stamps,
## refuses a second stamp, and refuses a full slip. Neither pays anything
## (section 3 rule 2; the search test covers the files).

const CLERK: String = "res://dialogue/tax_clerk.dialogue"
const NOTARIES: String = "res://dialogue/stand_in_notaries.dialogue"
const HEROES: Array[String] = ["brute", "gunslinger", "vampire"]


## Every line of [param title] for [param ctx], as "Speaker: text".
func _run(path: String, title: String, ctx: DialogueContext) -> Array[String]:
	var res: DialogueResource = load(path) as DialogueResource
	var out: Array[String] = []
	var line: DialogueLine = await DialogueBox.manager().get_next_dialogue_line(res, title, [ctx])
	while line != null:
		out.append("%s: %s" % [line.character, line.text])
		line = await DialogueBox.manager().get_next_dialogue_line(res, line.next_id, [ctx])
	return out


func _data(stamps: int, slip: bool = true, kept: bool = false) -> SaveData:
	var data := SaveData.new()
	for i: int in stamps:
		data.stamps.append(StringName("s%d" % i))
	if slip:
		data.key_items.append(StampBook.SLIP)
	if kept:
		data.set_flag(StampBook.KEPT_FLAG, true)
	return data


# --- the clerk ---

func test_the_clerk_says_appointment_only_without_three_stamps() -> void:
	for n: int in 3:
		var lines: Array[String] = await _run(CLERK, "start", DialogueContext.make("brute", _data(n)))
		assert_str(lines[0]).override_failure_message(str(lines)).starts_with("Gate Clerk: Appointment only.")
	var fresh: Array[String] = await _run(CLERK, "start", DialogueContext.make("brute", _data(0, false)))
	assert_str(fresh[0]).is_equal("Gate Clerk: Appointment only.")


func test_the_clerk_has_a_different_line_for_every_stamp_count() -> void:
	var firsts: Array[String] = []
	firsts.append((await _run(CLERK, "start", DialogueContext.make("brute", _data(0, false))))[0])
	for n: int in 4:
		firsts.append((await _run(CLERK, "start", DialogueContext.make("brute", _data(n))))[0])
	firsts.append((await _run(CLERK, "start", DialogueContext.make("brute", _data(3, false, true))))[0])
	var unique: Dictionary = {}
	for f: String in firsts:
		unique[f] = true
	assert_int(unique.size()).override_failure_message(str(firsts)).is_equal(firsts.size())
	assert_str(firsts[3]).contains("Two stamps")
	assert_str(firsts[2]).contains("One stamp")
	assert_str(firsts[4]).contains("Three stamps")


func test_the_clerk_issues_a_slip_only_by_its_flag_and_only_without_one() -> void:
	var no_slip := DialogueContext.make("brute", _data(0, false))
	var raised: Array[StringName] = []
	no_slip.flag_set.connect(func(id: StringName) -> void: raised.append(id))
	await _run(CLERK, "start", no_slip)
	assert_array(raised).is_equal([StampBook.ISSUED_FLAG])
	assert_array(no_slip.data.key_items).is_empty()  # the quest gives it, not him
	for n: int in 4:
		var ctx := DialogueContext.make("brute", _data(n))
		var again: Array[StringName] = []
		ctx.flag_set.connect(func(id: StringName) -> void: again.append(id))
		await _run(CLERK, "start", ctx)
		assert_array(again).is_empty()


func test_with_three_stamps_every_hero_answers_the_clerk() -> void:
	for hero: String in HEROES:
		var lines: Array[String] = await _run(CLERK, "start", DialogueContext.make(hero, _data(3)))
		assert_bool(lines.any(func(l: String) -> bool: return l.begins_with(hero.capitalize() + ":"))) \
			.override_failure_message(hero).is_true()


func test_every_hero_runs_every_clerk_branch_to_the_end() -> void:
	for hero: String in HEROES:
		for data: SaveData in [_data(0, false), _data(0), _data(1), _data(2), _data(3),
				_data(3, false, true)]:
			var lines: Array[String] = await _run(CLERK, "start", DialogueContext.make(hero, data))
			assert_array(lines).is_not_empty()


func test_once_kept_the_clerk_waves_you_through() -> void:
	var lines: Array[String] = await _run(CLERK, "start", DialogueContext.make("vampire", _data(3, false, true)))
	assert_array(lines).has_size(1)
	assert_str(lines[0]).contains("Your appointment is kept")


# --- the notaries ---

func test_each_notary_stamps_a_fresh_slip() -> void:
	for spot: String in ["bakers_row", "bureau_terrace", "gilded_heights"]:
		var lines: Array[String] = await _run(NOTARIES, spot, DialogueContext.make("brute", _data(0)))
		assert_str(lines[lines.size() - 1]).override_failure_message(spot).contains("KA-CHUNK")


func test_a_notary_without_a_slip_hands_one_over() -> void:
	var lines: Array[String] = await _run(NOTARIES, "bakers_row", DialogueContext.make("brute", _data(0, false)))
	assert_bool(lines.any(func(l: String) -> bool: return l.contains("No slip?"))).is_true()
	var with_slip: Array[String] = await _run(NOTARIES, "bakers_row", DialogueContext.make("brute", _data(1)))
	assert_bool(with_slip.any(func(l: String) -> bool: return l.contains("No slip?"))).is_false()


func test_a_notary_who_stamped_says_so() -> void:
	var data := _data(1)
	data.stamps.append(&"notary_bureau_terrace")
	var lines: Array[String] = await _run(NOTARIES, "bureau_terrace", DialogueContext.make("brute", data))
	assert_array(lines).has_size(1)
	assert_str(lines[0]).contains("Already stamped")


func test_a_notary_refuses_a_full_slip() -> void:
	var lines: Array[String] = await _run(NOTARIES, "gilded_heights", DialogueContext.make("brute", _data(3)))
	assert_array(lines).has_size(1)
	assert_str(lines[0]).contains("Three stamps")
	assert_bool(lines[0].contains("KA-CHUNK")).is_false()


func test_the_notary_lines_set_nothing() -> void:
	for spot: String in ["bakers_row", "bureau_terrace", "gilded_heights"]:
		var ctx := DialogueContext.make("gunslinger", _data(0, false))
		var raised: Array[StringName] = []
		ctx.flag_set.connect(func(id: StringName) -> void: raised.append(id))
		await _run(NOTARIES, spot, ctx)
		assert_array(raised).is_empty()
		assert_array(ctx.data.stamps).is_empty()
