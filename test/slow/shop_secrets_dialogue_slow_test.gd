extends GdUnitTestSuite
## Slice 4 chunk 18 (plan section 4.10), the slow half of
## test/scene/shop_secrets_dialogue_test.gd: nine keepers add exactly one
## line at night, after their after-boss line and the same whoever is
## active; the other fifteen say the same by day and by night (every keeper
## run for every hero, by day and by night, before and after the boss).

const ROOMS: GDScript = preload("res://test/scene/citadel_interiors_test.gd")
const HEROES: Array[String] = ["brute", "gunslinger", "vampire"]
const KEEPERS: String = "res://dialogue/citadel_interiors.dialogue"


func _run(res: DialogueResource, title: String, ctx: DialogueContext) -> Array[String]:
	var out: Array[String] = []
	var line: DialogueLine = await DialogueBox.manager().get_next_dialogue_line(res, title, [ctx])
	while line != null and out.size() < 200:
		out.append("%s: %s" % [line.character, line.text])
		line = await DialogueBox.manager().get_next_dialogue_line(res, line.next_id, [ctx])
	assert_int(out.size()).override_failure_message("%s never ends" % title).is_less(200)
	return out


func _ctx(hero: String, data: SaveData) -> DialogueContext:
	var ctx := DialogueContext.make(hero, data)
	ctx.quest_handler = func(_id: StringName) -> void: pass
	return ctx


func _keeper_lines(title: String, hero: String, night: bool, boss: bool) -> Array[String]:
	var data := SaveData.new()
	data.time_phase = DayPhase.NIGHT if night else DayPhase.DAY
	if boss:
		data.set_flag(QuestGate.BOSS_FLAG, true)
	return await _run(load(KEEPERS) as DialogueResource, title, _ctx(hero, data))


func test_nine_keepers_add_one_line_at_night_and_the_rest_none() -> void:
	for shop: StringName in ROOMS.SHELLS:
		if shop == &"customs_house":
			continue
		var title: String = ROOMS.title_of(shop)
		var keeper: String = ROOMS.SHELLS[shop] as String
		var nights: Dictionary = {}
		for hero: String in HEROES:
			for boss: bool in [false, true]:
				var day: Array[String] = await _keeper_lines(title, hero, false, boss)
				var night: Array[String] = await _keeper_lines(title, hero, true, boss)
				var extra: Array[String] = []
				for l: String in night:
					if not day.has(l):
						extra.append(l)
				if shop in ShopSecrets.NIGHT_SHOPS:
					assert_array(extra).override_failure_message("%s %s" % [shop, hero]).has_size(1)
					assert_str(extra[0]).starts_with(keeper + ": ")
					assert_int(night.size()).is_equal(day.size() + 1)
					# After the after-boss line, before the shop's own lines.
					assert_str(night[1 if boss else 0]).is_equal(extra[0])
					nights[extra[0]] = true
				else:
					assert_array(night).override_failure_message("%s %s" % [shop, hero]).is_equal(day)
		if shop in ShopSecrets.NIGHT_SHOPS:
			# The same line whoever is active, before and after the boss.
			assert_int(nights.size()).override_failure_message(String(shop)).is_equal(1)
