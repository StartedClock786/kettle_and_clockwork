extends GdUnitTestSuite
## Slice 4.5 chunk 6: *Structurally Unsound*'s dialogue for every stage and
## every hero in the game: the script's lines, both forms, and the knock at
## Agnes's door at camp.

const FILE: String = StructurallyUnsound.DIALOGUE
const Q: StringName = StructurallyUnsound.QUEST
const HEROES: Array[String] = ["brute", "gunslinger", "vampire"]
const OFFERS: Dictionary = {
	"brute": "Brute: ...House has a stamp.",
	"gunslinger": "Gunslinger: So we don't lay a finger on it. We just stand in front of it and be ourselves.",
	"vampire": "Vampire: Fourteen doors, and nobody has ever invited me in.",
}
const ENDINGS: Dictionary = {
	"brute": "Brute: I didn't touch it. *He is very proud of this.*",
	"gunslinger": "Gunslinger: Nine years up. Ninety seconds down. Nice door, though.",
	"vampire": "Vampire: Two centuries behind bars, and I never thought to have the guards do the demolition.",
}
const KNOCKS: Dictionary = {
	"brute": "Agnes: It's open, love. It's *very* open.",
	"gunslinger": "Agnes: There's no home. There's a door.",
	"vampire": "Agnes: Every time, love.",
}


func _run(hero: String, data: SaveData, title: String = "agnes", pick: int = 0) -> Array[String]:
	var ctx := DialogueContext.make(hero, data)
	ctx.quest_handler = func(_id: StringName) -> void: pass
	var res: DialogueResource = load(FILE) as DialogueResource
	var out: Array[String] = []
	var line: DialogueLine = await DialogueBox.manager().get_next_dialogue_line(res, title, [ctx])
	while line != null and out.size() < 100:
		out.append("%s: %s" % [line.character, line.text])
		var next: String = line.next_id
		if not line.responses.is_empty():
			next = (line.responses[pick] as DialogueResponse).next_id
		line = await DialogueBox.manager().get_next_dialogue_line(res, next, [ctx])
	assert_int(out.size()).is_between(1, 99)
	for l: String in out:
		for h: String in HEROES:
			assert_bool(l.begins_with(h.capitalize() + ":") and h != hero) \
				.override_failure_message("%s says %s" % [hero, l]).is_false()
	return out


func _data(stage: int) -> SaveData:
	var data := SaveData.new()
	if stage >= 0:
		data.quests[Q] = {"stage": stage, "done": false}
	return data


func test_the_offer() -> void:
	for hero: String in HEROES:
		var lines: Array[String] = await _run(hero, _data(-1))
		assert_array(lines).contains([OFFERS[hero],
			"Agnes: Now. I couldn't possibly ask you to bring the Crown round."])


func test_the_hints_while_the_soldiers_and_the_posts_are_due() -> void:
	for hero: String in HEROES:
		var data: SaveData = _data(StructurallyUnsound.FETCH_STAGE)
		assert_str((await _run(hero, data))[0]).contains("Three of them")
		data.set_counter(StructurallyUnsound.DELIVERED, 2)
		assert_str((await _run(hero, data))[0]).contains("I've 2 in the hall")
		assert_str((await _run(hero, _data(StructurallyUnsound.POSTS_STAGE)))[0]).contains("Four posts")


func test_both_forms_end_the_quest_the_same_way() -> void:
	for hero: String in HEROES:
		for pick: int in 2:
			var data: SaveData = _data(StructurallyUnsound.RETURN_STAGE)
			var lines: Array[String] = await _run(hero, data, "agnes", pick)
			assert_array(lines).contains(["Agnes: Finished.", ENDINGS[hero],
				"Bridge-Keeper: Nine years I've stood outside that house. Now there's no inside to not be in."])
			assert_bool("\n".join(lines).contains("writing the Crown a fine")).is_equal(pick == 0)
			assert_bool("\n".join(lines).contains("There *was* a draught")).is_equal(pick == 1)
			for i: int in 2:
				assert_bool(data.flag(QuestRules.choice_flag(Q, StructurallyUnsound.CHOICES[i]))) \
					.is_equal(i == pick)


func test_every_hero_knocks_and_she_says_what_the_fire_needs() -> void:
	for hero: String in HEROES:
		for level: int in [1, 2, 3]:
			var data := SaveData.new()
			data.campfire_level = level
			var lines: Array[String] = await _run(hero, data, "agnes_door")
			assert_array(lines).contains([KNOCKS[hero]])
			assert_bool(lines[-1].contains("for brass")).is_equal(level < 3)
