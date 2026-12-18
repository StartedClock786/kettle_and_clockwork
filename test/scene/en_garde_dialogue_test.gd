extends GdUnitTestSuite
## Slice 4 chunk 13 (plan section 4.8 quest 8; Side Quests doc, Side Quest
## 7): *En Garde, En Gaol*'s dialogue, run headless through DialogueContext
## for every branch and every hero in the game (the Brute, the Gunslinger,
## the Vampire). Florian's "not now" before the Duelist; the offer with the
## script's opening, the heroes' own reactions and the Herald's rule; the
## bouts' tips; the pardon with the ending of each route; the Herald's calls
## per bout; the after-boss line first only before the quest; each hero says
## only their own lines; the file sets nothing.

const FILE: String = EnGarde.DIALOGUE
const QUEST: StringName = EnGarde.QUEST
const HEROES: Array[String] = ["brute", "gunslinger", "vampire"]
## The script's stage 1 reactions (Side Quests doc).
const REACTIONS: Dictionary = {
	"brute": "Brute: Arena. Crowd. Hitting. Finally a quest I understand.",
	"gunslinger": "Gunslinger: They charge admission to watch an old man fight with a ladle. New low, even for them.",
	"vampire": "Vampire: Florian Pointe. He once told me my fencing stance was \"operatic.\" I have not forgiven him.",
}
const OPENING: String = "Florian: You there! With the weapons! Do you have a moment? I am being executed slowly and in very poor taste."
const NOT_NOW: String = "Florian: Come back with someone who knows a proper stance."
## Each route's ending (the script's).
const ENDINGS: Dictionary = {
	&"fight": "asks for lessons.* No.",
	&"crowd": "He catches one in his teeth.",
	&"duel": "Your teacher's posture was terrible. Yours is not.",
}


func _run(ctx: DialogueContext, title: String) -> Array[String]:
	var res: DialogueResource = load(FILE) as DialogueResource
	var out: Array[String] = []
	var line: DialogueLine = await DialogueBox.manager().get_next_dialogue_line(res, title, [ctx])
	while line != null and out.size() < 200:
		out.append("%s: %s" % [line.character, line.text])
		var next: String = line.next_id
		if not line.responses.is_empty():
			next = (line.responses[0] as DialogueResponse).next_id
		line = await DialogueBox.manager().get_next_dialogue_line(res, next, [ctx])
	return out


## A save with the quest at stage index [param stage] (-1 not started, 3
## done), [param bouts] bouts won and [param route] taken.
func _data(stage: int, bouts: int = 0, route: StringName = &"") -> SaveData:
	var data := SaveData.new()
	if stage >= 0:
		data.quests[QUEST] = {"stage": stage, "done": stage >= EnGarde.STAGE_COUNT}
	data.set_counter(EnGarde.BOUTS, bouts)
	if route != &"":
		data.set_flag(EnGarde.route_flag(route), true)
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


func test_before_the_duelist_florian_sends_everyone_away() -> void:
	for hero: String in HEROES:
		var lines: Array[String] = await _run(_ctx(hero, _data(-1)), "florian_waiting")
		assert_bool(lines.has(NOT_NOW)).override_failure_message(str(lines)).is_true()
		assert_str(lines[-1]).is_equal(NOT_NOW)
		assert_bool(_has(lines, "soup ladle")).is_true()
		assert_int(_by(lines, hero.capitalize()).size()).is_equal(1)
		_only(lines, hero)


func test_the_offer_has_the_scripts_opening_each_heroes_reaction_and_the_rule() -> void:
	for hero: String in HEROES:
		var lines: Array[String] = await _run(_ctx(hero, _data(-1)), "florian")
		assert_bool(lines.has(OPENING)).override_failure_message(str(lines)).is_true()
		assert_bool(lines.has(REACTIONS[hero])).override_failure_message(str(lines)).is_true()
		assert_int(_by(lines, hero.capitalize()).size()).is_equal(1)
		_only(lines, hero)
		assert_bool(_has(lines, "licensed training implement")).is_true()
		var herald: Array = _by(lines, "Herald")
		assert_int(herald.size()).is_equal(2)
		assert_bool(_has(lines, "bought out by challengers who fight in his place")).is_true()
		assert_bool(_has(lines, "Tell the Herald")).is_true()


func test_each_bout_gets_its_tip_from_florian_and_its_call_from_the_herald() -> void:
	var tips: Array[String] = ["The crowd wants style", "the garlic since Tuesday", "the blade sticks in the sand"]
	var calls: Array[String] = ["the Tithe Twins!", "Brother Pungent and his acolytes!", "Sir Brassbottom!"]
	for b: int in EnGarde.BOUT_COUNT:
		for hero: String in HEROES:
			var tip: Array[String] = await _run(_ctx(hero, _data(EnGarde.BOUTS_STAGE, b)), "florian")
			assert_bool(_has(tip, tips[b])).override_failure_message(str(tip)).is_true()
			assert_int(_by(tip, hero.capitalize()).size()).is_equal(1)
			_only(tip, hero)
			var call: Array[String] = await _run(_ctx(hero, _data(EnGarde.BOUTS_STAGE, b)), "herald")
			assert_int(call.size()).is_equal(1)
			assert_str(call[0]).starts_with("Herald: Bout ")
			assert_str(call[0]).contains(calls[b])


func test_the_pardon_ends_by_its_route_for_every_hero() -> void:
	for route: StringName in EnGarde.ROUTES:
		for hero: String in HEROES:
			var lines: Array[String] = await _run(
				_ctx(hero, _data(EnGarde.PARDON_STAGE, 3 if route == EnGarde.FIGHT else 0, route)), "florian")
			assert_bool(_has(lines, "pardoned. Of the flourish.")).override_failure_message(str(lines)).is_true()
			assert_bool(_has(lines, "receipt for the ladle")).is_true()
			assert_bool(_has(lines, "pins it to the wall")).is_true()
			assert_bool(_has(lines, ENDINGS[route])).override_failure_message("%s %s" % [route, lines]).is_true()
			for other: StringName in EnGarde.ROUTES:
				if other != route:
					assert_bool(_has(lines, ENDINGS[other])).is_false()
			assert_int(_by(lines, hero.capitalize()).size()).is_equal(1)
			_only(lines, hero)
			assert_bool(_has(lines, "gate money")).is_true()


func test_after_the_quest_florian_and_the_herald_have_their_lines() -> void:
	for hero: String in HEROES:
		var f: Array[String] = await _run(_ctx(hero, _data(EnGarde.STAGE_COUNT, 3, EnGarde.FIGHT)), "florian")
		assert_int(f.size()).is_equal(1)
		assert_bool(_has(f, "I shall need a piste")).is_true()
		var h: Array[String] = await _run(_ctx(hero, _data(EnGarde.STAGE_COUNT)), "herald")
		assert_int(h.size()).is_equal(1)
		assert_bool(_has(h, "statute against flourishes")).is_true()
		var drafting: Array[String] = await _run(_ctx(hero, _data(EnGarde.PARDON_STAGE)), "herald")
		assert_bool(_has(drafting, "being drafted")).is_true()


func test_before_the_quest_the_herald_sells_tickets() -> void:
	var lines: Array[String] = await _run(_ctx("brute", _data(-1)), "herald")
	assert_bool(_has(lines, "Admission two coppers")).is_true()
	assert_array(_by(lines, "Brute")).is_empty()


func test_florians_after_boss_line_comes_first_only_before_his_quest() -> void:
	var boss: SaveData = _data(-1)
	boss.set_flag(&"boss_tax_collector_defeated", true)
	for title: String in ["florian", "florian_waiting"]:
		var lines: Array[String] = await _run(_ctx("brute", boss), title)
		assert_str(lines[0]).override_failure_message(title).contains("Collector")
	var started: SaveData = _data(EnGarde.BOUTS_STAGE)
	started.set_flag(&"boss_tax_collector_defeated", true)
	var tip: Array[String] = await _run(_ctx("brute", started), "florian")
	assert_bool(_has(tip, "Collector")).is_false()


func test_the_herald_always_has_an_after_boss_line_first() -> void:
	for stage: int in [-1, EnGarde.BOUTS_STAGE, EnGarde.PARDON_STAGE, EnGarde.STAGE_COUNT]:
		var data: SaveData = _data(stage)
		data.set_flag(&"boss_tax_collector_defeated", true)
		var lines: Array[String] = await _run(_ctx("gunslinger", data), "herald")
		assert_str(lines[0]).override_failure_message(str(stage)).contains("Collector")


func test_the_file_sets_nothing() -> void:
	var text: String = FileAccess.get_file_as_string(FILE)
	for code: String in ["do ", "set ", "choose(", "advance_quest"]:
		for line: String in text.split("\n"):
			if line.strip_edges().begins_with("#"):
				continue
			assert_bool(line.strip_edges().begins_with(code)).override_failure_message(line).is_false()
