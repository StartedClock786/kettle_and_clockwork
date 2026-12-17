extends GdUnitTestSuite
## Slice 4 chunk 10 (plan section 4.8 quest 5; Side Quests doc, Side Quest
## 4): *Death and Taxes*' dialogue, run headless through DialogueContext for
## every branch and every hero in the game (the Brute, the Gunslinger, the
## Vampire). The script's opening and the heroes' own reactions; each hero
## says only their own lines; the yard's and the vault's tips; the return
## (the scythe, the backlog, the look a beat too long) with its two choices
## setting one choice flag each; the after-quest lines per choice; the
## after-boss line first only before the quest; the file pays nothing.

const FILE: String = DeathAndTaxes.DIALOGUE
const QUEST: StringName = DeathAndTaxes.QUEST
const HEROES: Array[String] = ["brute", "gunslinger", "vampire"]
## The script's stage 1 reactions (Side Quests doc).
const REACTIONS: Dictionary = {
	"brute": "Brute: Sad skeleton. Want me to punch the tax?",
	"gunslinger": "Gunslinger: Even Death gets audited. Somehow that's comforting.",
	"vampire": "Vampire: We've met. 1612. You were very understanding.",
}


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


## A save with the quest at stage index [param stage] (-1 not started, 4
## done).
func _data(stage: int) -> SaveData:
	var data := SaveData.new()
	if stage >= 0:
		data.quests[QUEST] = {"stage": stage, "done": stage >= DeathAndTaxes.STAGE_COUNT}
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


func test_laid_off_the_reaper_tells_his_story_and_each_hero_answers() -> void:
	for hero: String in HEROES:
		var lines: Array[String] = await _run(_ctx(hero, _data(-1)), "reaper")
		assert_bool(lines.has(
			"Reaper: Nine hundred years. Not one sick day. And they replaced me with a toaster that reads tickets.")) \
			.override_failure_message(str(lines)).is_true()
		assert_bool(lines.has(REACTIONS[hero])).override_failure_message(str(lines)).is_true()
		assert_int(_by(lines, hero.capitalize()).size()).is_equal(1)
		_only(lines, hero)
		assert_bool(_has(lines, "Impound Vault")).is_true()
		assert_bool(_has(lines, "coffin carts")).is_true()


func test_the_yard_stage_gives_its_tip_and_each_hero_answers() -> void:
	for hero: String in HEROES:
		var lines: Array[String] = await _run(_ctx(hero, _data(DeathAndTaxes.PENDING_STAGE)), "reaper")
		assert_bool(_has(lines, "Ow. Ow. I'm pending.")).is_true()
		assert_bool(_has(lines, "Into a cart, or over the ledge")).is_true()
		assert_int(_by(lines, hero.capitalize()).size()).is_equal(1)
		_only(lines, hero)


func test_the_vault_stage_explains_the_tag() -> void:
	var lines: Array[String] = await _run(_ctx("vampire", _data(DeathAndTaxes.AME1_STAGE)), "reaper")
	assert_bool(_has(lines, "stamps DUE")).is_true()
	assert_bool(_has(lines, "re-file")).is_true()
	assert_bool(_has(lines, "own guards")).is_true()
	assert_bool(_has(lines, "paperwork")).is_true()
	for h: String in HEROES:
		assert_array(_by(lines, h.capitalize())).is_empty()


func test_the_return_swings_the_scythe_and_offers_scrap_or_intern() -> void:
	for pick: int in [0, 1]:
		for hero: String in HEROES:
			var data: SaveData = _data(DeathAndTaxes.RETURN_STAGE)
			var lines: Array[String] = await _run(_ctx(hero, data), "reaper", pick)
			assert_bool(_has(lines, "he swings it, once")).is_true()
			assert_bool(_has(lines, "drifts quietly up into the sky")).is_true()
			assert_bool(_has(lines, "a beat too long")).is_true()
			assert_int(_by(lines, hero.capitalize()).size()).is_equal(1)
			_only(lines, hero)
			assert_bool(lines.has("> Scrap it" if pick == 0 else "> Take it on as an intern")) \
				.override_failure_message(str(lines)).is_true()
			assert_str(String(DeathAndTaxes.choice(data))).is_equal(String(DeathAndTaxes.OPTIONS[pick]))
			assert_bool(data.flag(QuestRules.choice_flag(QUEST, DeathAndTaxes.OPTIONS[1 - pick]))).is_false()
			assert_str(lines[-1]).contains("presses something into your hand")
			# Nothing else changed in the save.
			assert_int(data.wallet.cores).is_equal(0)
			assert_array(data.key_items).is_empty()
			assert_array(data.stamps).is_empty()


func test_after_the_quest_he_speaks_of_the_choice() -> void:
	var scrapped: SaveData = _data(DeathAndTaxes.STAGE_COUNT)
	scrapped.set_flag(QuestRules.choice_flag(QUEST, DeathAndTaxes.SCRAP), true)
	var lines: Array[String] = await _run(_ctx("brute", scrapped), "reaper")
	assert_bool(_has(lines, "Back on my rounds")).is_true()
	assert_bool(_has(lines, "intern")).is_false()
	var interned: SaveData = _data(DeathAndTaxes.STAGE_COUNT)
	interned.set_flag(QuestRules.choice_flag(QUEST, DeathAndTaxes.INTERN), true)
	lines = await _run(_ctx("brute", interned), "reaper")
	assert_bool(_has(lines, "The intern's carrying my box")).is_true()
	assert_str(lines[-1]).contains("a beat too long")


func test_his_after_boss_line_comes_first_only_before_his_quest() -> void:
	var before: SaveData = _data(-1)
	before.set_flag(QuestGate.BOSS_FLAG, true)
	var lines: Array[String] = await _run(_ctx("brute", before), "reaper")
	assert_str(lines[0]).contains("The Collector's gone")
	var during: SaveData = _data(DeathAndTaxes.PENDING_STAGE)
	during.set_flag(QuestGate.BOSS_FLAG, true)
	lines = await _run(_ctx("brute", during), "reaper")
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
		assert_str(l).starts_with("do choose(\"quest_death_and_taxes\"")
