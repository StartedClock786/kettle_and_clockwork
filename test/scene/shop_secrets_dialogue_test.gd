extends GdUnitTestSuite
## Slice 4 chunk 18 (plan section 4.10): the gag shops' secrets in dialogue.
## Every gag's title runs to its end for every active hero, fresh and spent,
## with an answer from the active hero only (and the shop's keeper); the
## *Eau de Sans-Ail* line is the Vampire's; the file sets nothing. The Head
## Cook in the Castle Kitchens (the Kitchens' quest set) and her lines. The
## slow half (the keepers' night lines) is
## test/slow/shop_secrets_dialogue_slow_test.gd.

const ROOMS: GDScript = preload("res://test/scene/citadel_interiors_test.gd")
const HEROES: Array[String] = ["brute", "gunslinger", "vampire"]
const HERO_NAMES: Array[String] = ["Brute", "Gunslinger", "Vampire"]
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


func _gags() -> DialogueResource:
	return load(ShopSecrets.DIALOGUE) as DialogueResource


func _spent(shop: StringName) -> SaveData:
	var data := SaveData.new()
	data.set_flag(ShopSecrets.flag(shop), true)
	return data


# --- the gags ---

func test_the_file_has_a_title_for_every_gag_and_no_other() -> void:
	var titles: Array = Array(_gags().get_titles())
	titles.sort()
	var expected: Array = []
	for shop: StringName in ShopSecrets.GAG_SHOPS:
		expected.append(ShopSecrets.title(shop))
	expected.sort()
	assert_array(titles).is_equal(expected)


func test_every_gag_runs_fresh_with_the_active_heros_answer_only() -> void:
	var res: DialogueResource = _gags()
	for shop: StringName in ShopSecrets.GAG_SHOPS:
		var keeper: String = ROOMS.SHELLS[shop] as String
		var prop: String = ShopSecrets.speaker(shop)
		var answers: Dictionary = {}
		for i: int in HEROES.size():
			var lines: Array[String] = await _run(res, ShopSecrets.title(shop),
				_ctx(HEROES[i], SaveData.new()))
			assert_str(lines[0]).override_failure_message(String(shop)).starts_with(prop + ": ")
			var own: Array = lines.filter(func(l: String) -> bool: return l.begins_with(HERO_NAMES[i] + ": "))
			assert_int(own.size()).override_failure_message("%s %s" % [shop, HEROES[i]]).is_greater_equal(1)
			answers[own[0]] = true
			for l: String in lines:
				var s: String = l.get_slice(": ", 0)
				assert_bool(s == prop or s == keeper or s == HERO_NAMES[i]) \
					.override_failure_message("%s, %s: %s speaks" % [shop, HEROES[i], s]).is_true()
		assert_int(answers.size()).override_failure_message(String(shop)).is_equal(3)


func test_a_spent_gag_only_shows_what_it_left() -> void:
	var res: DialogueResource = _gags()
	for shop: StringName in ShopSecrets.GAG_SHOPS:
		for hero: String in HEROES:
			var fresh: Array[String] = await _run(res, ShopSecrets.title(shop), _ctx(hero, SaveData.new()))
			var spent: Array[String] = await _run(res, ShopSecrets.title(shop), _ctx(hero, _spent(shop)))
			assert_int(spent.size()).override_failure_message(String(shop)).is_greater(0)
			assert_int(spent.size()).override_failure_message(String(shop)).is_less(fresh.size())
			assert_str(spent[0]).starts_with(ShopSecrets.speaker(shop) + ": ")
			assert_bool(fresh.has(spent[0])).override_failure_message(String(shop)).is_false()
			# The keeper has nothing more to say about it.
			var keeper: String = ROOMS.SHELLS[shop] as String
			assert_bool(spent.any(func(l: String) -> bool: return l.begins_with(keeper + ": "))).is_false()


func test_another_shops_spent_gag_changes_nothing() -> void:
	var res: DialogueResource = _gags()
	var fresh: Array[String] = await _run(res, ShopSecrets.title(&"office_of_forms"),
		_ctx("brute", SaveData.new()))
	var other: Array[String] = await _run(res, ShopSecrets.title(&"office_of_forms"),
		_ctx("brute", _spent(&"smile_studio")))
	assert_array(other).is_equal(fresh)


func test_eau_de_sans_ail_is_the_vampires_line() -> void:
	var res: DialogueResource = _gags()
	var t: String = ShopSecrets.title(&"parfumerie_exquise")
	var vamp: Array[String] = await _run(res, t, _ctx("vampire", SaveData.new()))
	assert_bool(vamp.any(func(l: String) -> bool:
		return l.begins_with("Vampire: ") and l.contains("garlic"))).is_true()
	for hero: String in ["brute", "gunslinger"]:
		var lines: Array[String] = await _run(res, t, _ctx(hero, SaveData.new()))
		assert_bool(lines.any(func(l: String) -> bool: return l.begins_with("Vampire: "))).is_false()


func test_the_gags_set_nothing() -> void:
	var res: DialogueResource = _gags()
	for shop: StringName in ShopSecrets.GAG_SHOPS:
		for hero: String in HEROES:
			for spent: bool in [false, true]:
				var data: SaveData = _spent(shop) if spent else SaveData.new()
				var before: Dictionary = data.flags.duplicate()
				var advanced: Array[StringName] = []
				var ctx := DialogueContext.make(hero, data)
				ctx.quest_handler = func(q: StringName) -> void: advanced.append(q)
				await _run(res, ShopSecrets.title(shop), ctx)
				assert_dict(data.flags).override_failure_message(String(shop)).is_equal(before)
				assert_array(advanced).is_empty()
				assert_dict(data.quests).is_empty()
				assert_array(data.key_items).is_empty()


# --- the Head Cook ---

const COOK_FILE: String = "res://dialogue/citadel/off_with_his_head.dialogue"


func _cook(hero: String, data: SaveData) -> Array[String]:
	return await _run(load(COOK_FILE) as DialogueResource, "kitchen_cook", _ctx(hero, data))


func test_the_head_cook_points_to_the_garden_only_while_the_cabbage_is_wanted() -> void:
	var props := SaveData.new()
	props.quests[OffWithHisHead.QUEST] = {"stage": OffWithHisHead.PROPS_STAGE, "done": false}
	for hero: String in HEROES:
		var fresh: Array[String] = await _cook(hero, SaveData.new())
		var wanted: Array[String] = await _cook(hero, props)
		assert_bool(fresh.any(func(l: String) -> bool: return l.contains("garden's out east"))).is_false()
		assert_bool(wanted.any(func(l: String) -> bool: return l.contains("garden's out east"))).is_true()
	props.key_items.append(OffWithHisHead.CABBAGE)
	var held: Array[String] = await _cook("brute", props)
	assert_bool(held.any(func(l: String) -> bool: return l.contains("garden's out east"))).is_false()


func test_the_head_cook_knows_the_certificate_after_the_quest() -> void:
	for cause: StringName in OffWithHisHead.CAUSES:
		var data := SaveData.new()
		data.quests[OffWithHisHead.QUEST] = {"stage": OffWithHisHead.STAGE_COUNT, "done": true}
		data.set_flag(QuestRules.choice_flag(OffWithHisHead.QUEST, cause), true)
		var lines: Array[String] = await _cook("gunslinger", data)
		assert_int(lines.size()).is_equal(1)
		assert_bool(lines[0].contains("Proudest day")).is_equal(cause == OffWithHisHead.CABBAGE_CAUSE)


func test_the_head_cook_sets_nothing_and_only_she_and_the_hero_speak() -> void:
	var props := SaveData.new()
	props.quests[OffWithHisHead.QUEST] = {"stage": OffWithHisHead.PROPS_STAGE, "done": false}
	for data: SaveData in [SaveData.new(), props]:
		for i: int in HEROES.size():
			var before: Dictionary = data.flags.duplicate()
			var lines: Array[String] = await _cook(HEROES[i], data)
			for l: String in lines:
				var s: String = l.get_slice(": ", 0)
				assert_bool(s == "Head Cook" or s == HERO_NAMES[i]).override_failure_message(l).is_true()
			assert_dict(data.flags).is_equal(before)
