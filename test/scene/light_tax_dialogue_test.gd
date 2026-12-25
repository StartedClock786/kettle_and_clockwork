extends GdUnitTestSuite
## Slice 4 chunk 12 (plan section 4.8 quest 7; Side Quests doc, the
## Gunsmith's master quest): *Light Tax*'s dialogue, run headless through
## DialogueContext for every branch and every hero in the game (the Brute,
## the Gunslinger, the Vampire). Gus's offer with the script's lines and
## each hero's own reaction; the shelf line; Old Hettie's flint by night
## during the pieces stage, and her lines before and after; the Chandler's
## and the Customs Clerk's handover titles; the bench at each stage (no
## Gunslinger: "Bring the lad with my pistol."); the notice's two choices,
## one flag each; the file pays nothing.

const FILE: String = LightTax.DIALOGUE
const QUEST: StringName = LightTax.QUEST
const HEROES: Array[String] = ["brute", "gunslinger", "vampire"]
## The script's stage 1 reactions (Side Quests doc).
const REACTIONS: Dictionary = {
	"brute": "Brute: Light the dark street? Good. Kids trip in the dark.",
	"gunslinger": "Gunslinger: You made my first pistol, Gus. You make this, I'll carry it.",
	"vampire": "Vampire: A round made of daylight. How thoughtful. I'll be standing behind you.",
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


## A save with the quest at stage index [param stage] (-1 not started, 5
## done).
func _data(stage: int) -> SaveData:
	var data := SaveData.new()
	if stage >= 0:
		data.quests[QUEST] = {"stage": stage, "done": stage >= LightTax.STAGE_COUNT}
	if stage > LightTax.LAMPS_STAGE:
		data.set_flag(LightTax.ROW_LIT, true)
	return data


func _ctx(hero: String, data: SaveData, party: Array[String] = []) -> DialogueContext:
	var ctx := DialogueContext.make(hero, data)
	if not party.is_empty():
		ctx.party = party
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


func test_gus_offers_the_quest_and_each_hero_answers() -> void:
	for hero: String in HEROES:
		var lines: Array[String] = await _run(_ctx(hero, _data(-1)), "gus")
		assert_bool(lines.has(
			"Gus: Four upgrades. You've bought everything I make. ...So I'll make something new.")) \
			.override_failure_message(str(lines)).is_true()
		assert_bool(_has(lines, "\"Unlicensed illumination.\"")).is_true()
		assert_bool(lines.has(REACTIONS[hero])).override_failure_message(str(lines)).is_true()
		assert_int(_by(lines, hero.capitalize()).size()).is_equal(1)
		_only(lines, hero)
		assert_bool(_has(lines, "Old Hettie")).is_true()
		assert_bool(_has(lines, "Wick & Wax")).is_true()


func test_gus_points_at_the_shelf_once_the_row_is_lit() -> void:
	var lines: Array[String] = await _run(_ctx("brute", _data(LightTax.SHELF_STAGE)), "gus")
	assert_bool(lines.has(
		"Gus: Prototypes were the easy part. The real thing's on the shelf. Same price as always: Cores.")) \
		.override_failure_message(str(lines)).is_true()
	assert_bool(_has(lines, "Four upgrades")).is_false()


func test_gus_names_the_stall_level_the_flare_round_needs_until_he_has_it() -> void:
	for level: int in [1, 2, 3]:
		var data: SaveData = _data(LightTax.SHELF_STAGE)
		data.set_stall_level(&"gunsmith", level)
		var lines: Array[String] = await _run(_ctx("brute", data), "gus")
		assert_bool(_has(lines, "stall level three")).override_failure_message(str(level)) \
			.is_equal(level < 3)


func test_old_hettie_gives_her_flint_in_the_pieces_stage() -> void:
	for hero: String in HEROES:
		var lines: Array[String] = await _run(_ctx(hero, _data(LightTax.PIECES_STAGE)), "hettie")
		assert_bool(lines.has("Old Hettie: Phosphor from the river reeds, and patience. The rest is in the formula. And this.")) \
			.override_failure_message(str(lines)).is_true()
		assert_bool(_has(lines, "presses a worn flint into your hand")).is_true()
		assert_int(_by(lines, hero.capitalize()).size()).is_equal(1)
		_only(lines, hero)
	var held: SaveData = _data(LightTax.PIECES_STAGE)
	held.key_items.append(LightTax.FLINT)
	var after: Array[String] = await _run(_ctx("brute", held), "hettie")
	assert_bool(_has(after, "worn flint")).is_false()
	assert_bool(_has(after, "Gus is waiting on his bench")).is_true()


func test_old_hettie_before_and_after() -> void:
	var before: Array[String] = await _run(_ctx("vampire", _data(-1)), "hettie")
	assert_bool(_has(before, "Lamps cost money now")).is_true()
	assert_bool(_has(before, "flint")).is_false()
	var lit: Array[String] = await _run(_ctx("vampire", _data(LightTax.SHELF_STAGE)), "hettie")
	assert_bool(_has(lit, "She has been crying, quietly")).is_true()
	var done: Array[String] = await _run(_ctx("vampire", _data(LightTax.STAGE_COUNT)), "hettie")
	assert_bool(_has(done, "Forty years I lit these")).is_true()
	var data: SaveData = _data(-1)
	data.set_flag(&"boss_tax_collector_defeated", true)
	var after_boss: Array[String] = await _run(_ctx("brute", data), "hettie")
	assert_str(after_boss[0]).contains("The Collector's gone")


func test_the_chandler_sells_the_casings_and_taxes_the_receipt() -> void:
	for hero: String in HEROES:
		var lines: Array[String] = await _run(_ctx(hero, _data(LightTax.PIECES_STAGE)), "chandler_light_tax")
		assert_bool(_has(lines, "slides a paper twist of casings")).override_failure_message(str(lines)).is_true()
		assert_bool(_has(lines, "receipt tax")).is_true()
		assert_int(_by(lines, hero.capitalize()).size()).is_equal(1)
		_only(lines, hero)


func test_the_clerk_releases_the_formula_for_form_9() -> void:
	for hero: String in HEROES:
		var lines: Array[String] = await _run(_ctx(hero, _data(LightTax.PIECES_STAGE)), "clerk_light_tax")
		assert_bool(_has(lines, "HAZARDOUS OPTIMISM")).override_failure_message(str(lines)).is_true()
		assert_bool(_has(lines, "signature on Form 9")).is_true()
		assert_int(_by(lines, hero.capitalize()).size()).is_equal(1)
		_only(lines, hero)


func test_the_bench_at_each_stage() -> void:
	var pieces: Array[String] = await _run(_ctx("brute", _data(LightTax.PIECES_STAGE)), "bench")
	assert_bool(_has(pieces, "Bring 'em here")).is_true()
	var without: Array[String] = await _run(
		_ctx("brute", _data(LightTax.BENCH_STAGE), ["brute", "vampire"]), "bench")
	assert_bool(without.has("Gus: Got the pieces, good. But it's his round. Bring the lad with my pistol.")) \
		.override_failure_message(str(without)).is_true()
	assert_bool(_has(without, "PROTOTYPE")).is_false()
	for hero: String in HEROES:
		var party: Array[String] = [hero]
		if hero != "gunslinger":
			party.append("gunslinger")
		var with: Array[String] = await _run(_ctx(hero, _data(LightTax.BENCH_STAGE), party), "bench")
		assert_bool(_has(with, "a crate stencilled PROTOTYPE")).override_failure_message(str(with)).is_true()
		assert_bool(_has(with, "Baker's Row lights up in orange")).is_true()
		assert_bool(_has(with, "lad with my pistol")).is_false()
	var lamps: Array[String] = await _run(_ctx("gunslinger", _data(LightTax.LAMPS_STAGE)), "bench")
	assert_bool(_has(lamps, "stay lit once every Warden on the street is down")).is_true()


func test_the_notice_offers_settle_or_burn_one_flag_each() -> void:
	for pick: int in [0, 1]:
		for hero: String in HEROES:
			var data: SaveData = _data(LightTax.SHELF_STAGE)
			var lines: Array[String] = await _run(_ctx(hero, data), "notice", pick)
			assert_bool(_has(lines, "LIGHT TAX UNPAID")).is_true()
			assert_str(String(LightTax.choice(data))).is_equal(String(LightTax.OPTIONS[pick]))
			assert_bool(data.flag(QuestRules.choice_flag(QUEST, LightTax.OPTIONS[1 - pick]))).is_false()
			if pick == 0:
				assert_bool(lines.has("Old Hettie: Three coppers. Worth every one.")) \
					.override_failure_message(str(lines)).is_true()
				assert_array(_by(lines, hero.capitalize())).is_empty()
			else:
				assert_bool(_has(lines, "burns, edges first")).is_true()
				assert_int(_by(lines, hero.capitalize()).size()).is_equal(1)
				_only(lines, hero)
			# Nothing else changed in the save.
			assert_int(data.wallet.cores).is_equal(0)
			assert_array(data.key_items).is_empty()
	var paid: SaveData = _data(LightTax.SHELF_STAGE)
	paid.set_flag(QuestRules.choice_flag(QUEST, LightTax.PAY), true)
	var again: Array[String] = await _run(_ctx("brute", paid), "notice")
	assert_bool(_has(again, "stamped PAID")).is_true()
	assert_bool(_has(again, "Settle it")).is_false()
