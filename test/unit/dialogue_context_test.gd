extends GdUnitTestSuite
## Slice 3 chunk 7: DialogueContext, the only object dialogue sees (plan
## section 3, rules 2 and 3). It reads anything, sets flags and advances
## quest stages, and pays nothing.


func test_flags_read_and_write_the_save() -> void:
	var data := SaveData.new()
	var ctx := DialogueContext.make("brute", data)
	assert_bool(ctx.flag("lab_npc_met")).is_false()
	ctx.set_flag("lab_npc_met")
	assert_bool(ctx.flag("lab_npc_met")).is_true()
	assert_bool(data.flag(&"lab_npc_met")).is_true()


func test_set_flag_emits() -> void:
	var ctx := DialogueContext.make("brute")
	var seen: Array[StringName] = []
	ctx.flag_set.connect(func(id: StringName) -> void: seen.append(id))
	ctx.set_flag("a")
	assert_array(seen).contains_exactly([&"a"])


func test_a_quest_that_has_not_started_is_stage_minus_one() -> void:
	var ctx := DialogueContext.make("brute")
	assert_int(ctx.quest_stage("quest_x")).is_equal(-1)
	assert_bool(ctx.quest_done("quest_x")).is_false()


func test_advance_quest_starts_then_moves_one_stage() -> void:
	var data := SaveData.new()
	var ctx := DialogueContext.make("brute", data)
	ctx.advance_quest("quest_x")
	assert_int(ctx.quest_stage("quest_x")).is_equal(0)
	ctx.advance_quest("quest_x")
	assert_int(ctx.quest_stage("quest_x")).is_equal(1)
	assert_dict(data.quests[&"quest_x"] as Dictionary).is_equal({"stage": 1, "done": false})


func test_advance_quest_goes_through_the_handler_when_set() -> void:
	var data := SaveData.new()
	var ctx := DialogueContext.make("brute", data)
	var calls: Array[StringName] = []
	ctx.quest_handler = func(id: StringName) -> void: calls.append(id)
	ctx.advance_quest("quest_x")
	assert_array(calls).contains_exactly([&"quest_x"])
	assert_bool(data.quests.has(&"quest_x")).is_false()


func test_advance_quest_pays_nothing() -> void:
	var data := SaveData.new()
	var ctx := DialogueContext.make("brute", data)
	ctx.advance_quest("quest_x")
	assert_int(data.wallet.cores).is_equal(0)
	assert_int(data.wallet.shards).is_equal(0)
	assert_array(data.key_items).is_empty()
	assert_array(data.stamps).is_empty()
	assert_array(data.roster).contains_exactly([&"brute", &"gunslinger"])


func test_items_and_stamps_are_read_only_views_of_the_save() -> void:
	var data := SaveData.new()
	data.key_items.append(&"appointment_slip")
	data.stamps.append(&"notary_a")
	data.stamps.append(&"notary_b")
	var ctx := DialogueContext.make("vampire", data)
	assert_bool(ctx.has_item("appointment_slip")).is_true()
	assert_bool(ctx.has_item("foreclosure_seal")).is_false()
	assert_int(ctx.stamps()).is_equal(2)


func test_roster_comes_from_the_save() -> void:
	var data := SaveData.new()
	data.roster.append(&"vampire")
	var ctx := DialogueContext.make("vampire", data)
	assert_array(ctx.roster).contains_exactly(["brute", "gunslinger", "vampire"])
	assert_bool(ctx.recruited("vampire")).is_true()


func test_the_context_offers_no_reward_functions() -> void:
	var ctx := DialogueContext.make("brute")
	for banned: String in ["add_cores", "add_shards", "add_material", "spend", "buy",
			"give_item", "take_item", "add_key_item", "remove_key_item", "give_stamp",
			"recruit", "recruit_hero", "pay", "reward", "wallet", "upgrades"]:
		assert_bool(ctx.has_method(banned)).override_failure_message(banned).is_false()
		assert_bool(banned in ctx).override_failure_message(banned).is_false()


func test_stamped_tells_whether_a_source_has_stamped() -> void:
	# Chunk 12: a notary asks this about himself. Read only.
	var data := SaveData.new()
	data.stamps.append(&"notary_bakers_row")
	var ctx := DialogueContext.make("brute", data)
	assert_bool(ctx.stamped("notary_bakers_row")).is_true()
	assert_bool(ctx.stamped("notary_gilded_heights")).is_false()
	assert_array(data.stamps).is_equal([&"notary_bakers_row"])
