extends GdUnitTestSuite
## Slice 4 chunk 14 (plan section 4.8 quest 9; Side Quests doc, Side Quest
## 8): *The Skeleton in the Closet*'s dialogue, run headless through
## DialogueContext for every branch and every hero in the game (the Brute,
## the Gunslinger, the Vampire). Mortimer's "not now" before the
## Necromancer; the offer with the script's opening and the heroes' own
## reactions; the Gala stage's hints for each missing piece, and the
## dressing line with all three; the empty wardrobe once he is in; the
## reunion with the script's beats, the ending of each route and the bell;
## Lord Pompington and the Duchess; the after-boss line first only before
## the quest; each hero says only their own lines; the file sets nothing.

const FILE: String = SkeletonCloset.DIALOGUE
const QUEST: StringName = SkeletonCloset.QUEST
const HEROES: Array[String] = ["brute", "gunslinger", "vampire"]
## The script's stage 1 reactions (Side Quests doc).
const REACTIONS: Dictionary = {
	"brute": "Brute: Old man is a skeleton. Still old man. Still family.",
	"gunslinger": "Gunslinger: They put grandpa out with the rubbish. Citadel family values.",
	"vampire": "Vampire: I have attended four hundred galas. They are all dreadful. You will love it.",
}
const OPENING: String = "Mortimer: *He opens the door.* Oh! Hello! Is it the Gala yet? I can hear the violins."
const NOT_NOW: String = "Mortimer: Not yet, dear. I'm waiting for someone who understands bones."
const BELL: String = "Mortimer: My dinner bell. I rang it in that wardrobe every evening for two hundred years. Nobody ever came. You did."
## Each route's ending (the script's).
const ENDINGS: Dictionary = {
	&"makeover": "His wig falls off mid-story. Nobody cares.",
	&"delivery": "Brute: ...Okay.",
	&"dance": "He bows so low his spine clicks.",
}
## The hint for each missing piece.
const HINTS: Dictionary = {
	&"powdered_wig": "Knock it off him.",
	&"velvet_mask": "cloakroom window",
	&"lace_cravat": "asleep since the soup",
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
## done), [param items] held and [param route] taken.
func _data(stage: int, items: Array[StringName] = [], route: StringName = &"") -> SaveData:
	var data := SaveData.new()
	data.time_phase = DayPhase.NIGHT
	if stage >= 0:
		data.quests[QUEST] = {"stage": stage, "done": stage >= SkeletonCloset.STAGE_COUNT}
	for item: StringName in items:
		data.key_items.append(item)
	if route != &"":
		data.set_flag(SkeletonCloset.route_flag(route), true)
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


func test_before_the_necromancer_the_wardrobe_knocks_and_says_not_yet() -> void:
	for hero: String in HEROES:
		var lines: Array[String] = await _run(_ctx(hero, _data(-1)), "mortimer_waiting")
		assert_str(lines[0]).contains("shave-and-a-haircut")
		assert_str(lines[-1]).is_equal(NOT_NOW)
		assert_int(_by(lines, hero.capitalize()).size()).is_equal(1)
		_only(lines, hero)


func test_the_offer_has_the_scripts_opening_and_each_heros_reaction() -> void:
	for hero: String in HEROES:
		var lines: Array[String] = await _run(_ctx(hero, _data(-1)), "mortimer")
		assert_array(lines).contains([OPENING, REACTIONS[hero]])
		assert_bool(_has(lines, "I bought the *punch bowl*!")).is_true()
		assert_bool(_has(lines, "carry me in, wardrobe and all")).is_true()
		_only(lines, hero)


func test_the_gala_stage_hints_only_at_the_missing_pieces() -> void:
	for held: Array[StringName] in [[] as Array[StringName], [&"powdered_wig"] as Array[StringName],
			[&"velvet_mask", &"lace_cravat"] as Array[StringName]]:
		var lines: Array[String] = await _run(_ctx("gunslinger", _data(1, held)), "mortimer")
		for item: StringName in HINTS:
			assert_bool(_has(lines, HINTS[item])).override_failure_message("%s %s" % [held, item]) \
				.is_equal(not held.has(item))
		assert_bool(_has(lines, "puts on the powdered wig")).is_false()


func test_with_all_three_he_puts_them_on() -> void:
	for hero: String in HEROES:
		var lines: Array[String] = await _run(_ctx(hero, _data(1, SkeletonCloset.OUTFIT)), "mortimer")
		assert_str(lines[0]).contains("He puts on the powdered wig, the velvet mask and the lace cravat")
		assert_str(lines[-1]).is_equal("Mortimer: Lead on, dear. Front door. Walk slowly, my knees are original.")
		assert_int(_by(lines, hero.capitalize()).size()).is_equal(1)
		_only(lines, hero)


func test_once_he_is_in_the_wardrobe_stands_empty() -> void:
	for stage: int in [SkeletonCloset.REUNION_STAGE, SkeletonCloset.STAGE_COUNT]:
		var lines: Array[String] = await _run(_ctx("brute", _data(stage)), "mortimer")
		assert_int(lines.size()).is_equal(1)
		assert_str(lines[0]).contains("The wardrobe stands empty")


func test_the_reunion_plays_the_scripts_beats_each_ending_and_the_bell() -> void:
	for route: StringName in SkeletonCloset.ROUTES:
		for hero: String in HEROES:
			var lines: Array[String] = await _run(_ctx(hero, _data(2, [], route)), "mortimer_gala")
			assert_str(lines[0]).is_equal("Lord Pompington: *The music stops. Lord Pompington the Fourth goes white and whisper-shouts:* Great-Grandfather! Back in the closet!")
			assert_bool(_has(lines, "you bet the family estate on a turnip race?")).is_true()
			assert_array(lines).contains(["Mortimer: And WON."])
			assert_bool(_has(lines, "A rib falls off.")).is_true()
			for other: StringName in ENDINGS:
				assert_bool(_has(lines, ENDINGS[other])) \
					.override_failure_message("%s %s %s" % [route, hero, other]).is_equal(other == route)
			assert_str(lines[-1]).is_equal(BELL)


func test_the_ballroom_mortimer_before_and_after() -> void:
	for stage: int in [-1, SkeletonCloset.OFFER_STAGE, SkeletonCloset.GALA_STAGE]:
		var lines: Array[String] = await _run(_ctx("brute", _data(stage)), "mortimer_gala")
		assert_int(lines.size()).is_equal(1)
		assert_str(lines[0]).contains("somebody who isn't here yet")
	var after: Array[String] = await _run(_ctx("brute", _data(3)), "mortimer_gala")
	assert_array(after).is_equal(["Mortimer: Off you go, dears. I've two hundred years of gossip to catch up on."])


func test_lord_pompington_and_the_duchess_follow_the_quest() -> void:
	var lord: Array[String] = await _run(_ctx("brute", _data(-1)), "lord_pompington")
	assert_str(lord[0]).contains("Welcome to the Gala")
	var lord_v: Array[String] = await _run(_ctx("vampire", _data(-1)), "lord_pompington")
	assert_bool(_has(lord_v, "With a sense of rhythm.")).is_true()
	var lord_mid: Array[String] = await _run(_ctx("brute", _data(2)), "lord_pompington")
	assert_str(lord_mid[0]).contains("says nothing, very loudly")
	var lord_done: Array[String] = await _run(_ctx("brute", _data(3)), "lord_pompington")
	assert_str(lord_done[0]).contains("I was a *robust* baby.")
	var duchess: Array[String] = await _run(_ctx("brute", _data(-1)), "duchess")
	assert_str(duchess[0]).contains("pretending to be alive")
	var duchess_done: Array[String] = await _run(_ctx("brute", _data(3)), "duchess")
	assert_str(duchess_done[0]).contains("A turnip race!")


func test_the_after_boss_line_comes_first_only_before_the_quest() -> void:
	for hero: String in HEROES:
		var before: SaveData = _data(-1)
		before.set_flag(&"boss_tax_collector_defeated", true)
		for title: String in ["mortimer_waiting", "mortimer"]:
			var lines: Array[String] = await _run(_ctx(hero, before), title)
			assert_str(lines[0]).override_failure_message(title).contains("Two hundred years in a cupboard and I outlived him too.")
		var later: SaveData = _data(1)
		later.set_flag(&"boss_tax_collector_defeated", true)
		var mid: Array[String] = await _run(_ctx(hero, later), "mortimer")
		assert_bool(_has(mid, "outlived him too")).is_false()


func test_the_file_sets_nothing() -> void:
	var text: String = FileAccess.get_file_as_string(FILE)
	for banned: String in ["set_flag", "advance_quest", "choose(", "[do", "[set"]:
		assert_bool(text.contains(banned)).override_failure_message(banned).is_false()
