extends GdUnitTestSuite
## Slice 4 chunk 16 (plan section 4.8 quest 12, section 4.12, chunk 16
## tests): *Over Quota* from the real catalog, run through QuestRules.
## Every poop is counted; the first marks its region; Horace waits at the
## next rest in that region only (also for a migrated Slice 3 save), once,
## and until the quest is done; the invoice's number is the count; a
## candidate is freed and auditions only during the auditions stage, once
## each, in any order; the third audition completes the stage; the return
## pays 1 Core whatever the sign; the quest survives a save at every stage.

const O := QuestStageDef.Objective
const QUEST: StringName = OverQuota.QUEST
const STAGES: Array = [
	[O.TALK, &"horace", "A furious pig in a flat cap is waiting by the Campfire with an invoice."],
	[O.COUNT, &"auditions", "Find Horace an assistant in the Citadel: Woolsworth the Sheep (the Wharf's west warehouses), a Clockwork Mule (Garrison Steps' west yard) and the Croquet Club's mole (Gilded Heights' lawn)."],
	[O.TALK, &"horace", "Every candidate failed. Break it to Horace by his Campfire."],
]

var _data: SaveData
var _rules: QuestRules
var _paid: Array = []


func before_test() -> void:
	_data = SaveData.new()
	_rules = _make(_data)


func _make(data: SaveData) -> QuestRules:
	var catalog: QuestCatalog = load("res://src/data/quest_catalog.tres") as QuestCatalog
	var rules := QuestRules.new(data, catalog.quests)
	_paid = []
	rules.paid.connect(func(c: int, s: int) -> void: _paid.append([c, s]))
	return rules


func _stage() -> int:
	return _rules.state.stage(QUEST)


func _start() -> void:
	_rules.notify(O.TALK, OverQuota.HORACE)
	assert_int(_stage()).is_equal(OverQuota.AUDITIONS_STAGE)


func _audition_all(order: Array = [0, 1, 2]) -> void:
	for k: int in order:
		assert_bool(OverQuota.release(_rules, k)).is_true()
		assert_bool(OverQuota.audition(_rules, k)).is_true()


func test_the_catalog_has_the_quest_as_the_plan_lists_it() -> void:
	var d: QuestDef = _rules.def(QUEST)
	assert_object(d).is_not_null()
	assert_str(d.display_name).is_equal("Over Quota")
	assert_int(d.stages.size()).is_equal(STAGES.size())
	assert_int(OverQuota.STAGE_COUNT).is_equal(STAGES.size())
	for i: int in STAGES.size():
		var s: QuestStageDef = d.stages[i]
		assert_int(s.objective).is_equal(STAGES[i][0])
		assert_str(String(s.target_id)).is_equal(String(STAGES[i][1]))
		assert_str(s.short_text).is_equal(STAGES[i][2])
		assert_int(s.reward_shards).is_equal(0)
		assert_array(s.give_items).is_empty()
		assert_array(s.take_items).is_empty()
		assert_int(s.reward_cores).is_equal(1 if i == OverQuota.RETURN_STAGE else 0)
	assert_int(d.stages[OverQuota.AUDITIONS_STAGE].target_count).is_equal(3)
	assert_object(d.start_conditions).is_null()
	assert_array(d.validate()).is_empty()
	# Chunk 0's camp resident waits for this quest id.
	assert_str(String(QUEST)).is_equal(String(SaveMigration.OVER_QUOTA_QUEST))


# --- the poop count and the arrival ---

func test_every_poop_counts_and_only_the_first_marks_its_region() -> void:
	assert_int(OverQuota.record_poop(_data, &"citadel", true)).is_equal(1)
	assert_bool(_data.flag(OverQuota.due_flag(&"citadel"))).is_true()
	assert_int(OverQuota.record_poop(_data, &"test_field", false)).is_equal(2)
	assert_bool(_data.flag(OverQuota.due_flag(&"test_field"))).is_false()
	assert_int(_data.poops_dropped).is_equal(2)


func test_the_due_flag_matches_the_migrations() -> void:
	assert_str(String(OverQuota.due_flag(&"citadel"))).is_equal(
		String(SaveMigration.OVER_QUOTA_DUE_CITADEL))


func test_horace_waits_at_the_next_rest_in_that_region_only() -> void:
	OverQuota.record_poop(_data, &"citadel", true)
	assert_bool(OverQuota.arrive(_data, &"test_field", &"field")).is_false()
	assert_str(String(OverQuota.waiting_campfire(_data))).is_empty()
	assert_bool(OverQuota.arrive(_data, &"citadel", &"citadel_garrison")).is_true()
	assert_str(String(OverQuota.waiting_campfire(_data))).is_equal("citadel_garrison")
	assert_bool(OverQuota.horace_at(_data, &"citadel_garrison")).is_true()
	assert_bool(OverQuota.horace_at(_data, &"citadel_wharf")).is_false()
	# He stays: a later rest elsewhere in the region does not move him.
	assert_bool(OverQuota.arrive(_data, &"citadel", &"citadel_wharf")).is_false()
	assert_bool(OverQuota.horace_at(_data, &"citadel_garrison")).is_true()
	assert_bool(_data.flag(OverQuota.due_flag(&"citadel"))).is_false()


func test_no_poop_no_horace() -> void:
	assert_bool(OverQuota.arrive(_data, &"citadel", &"citadel_garrison")).is_false()
	assert_str(String(OverQuota.waiting_campfire(_data))).is_empty()


func test_once_started_he_is_never_due_again() -> void:
	OverQuota.record_poop(_data, &"citadel", true)
	OverQuota.arrive(_data, &"citadel", &"citadel_bureau")
	_start()
	OverQuota.record_poop(_data, &"test_field", true)
	assert_bool(_data.flag(OverQuota.due_flag(&"test_field"))).is_false()
	assert_bool(OverQuota.arrive(_data, &"test_field", &"field")).is_false()


func test_a_migrated_slice3_save_has_him_at_the_next_citadel_rest() -> void:
	var root: Dictionary = SaveCodec.to_dict(SaveData.new())
	root["version"] = 2
	root["flags"]["first_poop_seen"] = true
	var data: SaveData = SaveCodec.from_dict(root)
	SaveMigration.migrate(data, 2)
	assert_int(data.poops_dropped).is_equal(1)
	assert_bool(OverQuota.arrive(data, &"camp", &"camp")).is_false()
	assert_bool(OverQuota.arrive(data, &"citadel", &"citadel_outer_ward")).is_true()
	assert_bool(OverQuota.horace_at(data, &"citadel_outer_ward")).is_true()


func test_he_is_gone_from_his_campfire_once_the_quest_is_done() -> void:
	OverQuota.record_poop(_data, &"citadel", true)
	OverQuota.arrive(_data, &"citadel", &"citadel_gilded")
	_start()
	_audition_all()
	_rules.notify(O.TALK, OverQuota.HORACE)
	assert_bool(OverQuota.is_done(_data)).is_true()
	assert_bool(OverQuota.horace_at(_data, &"citadel_gilded")).is_false()


# --- the auditions ---

func test_candidates_are_freed_and_audition_only_during_their_stage() -> void:
	assert_bool(OverQuota.release(_rules, OverQuota.SHEEP)).is_false()
	assert_bool(OverQuota.guarded(_data, OverQuota.SHEEP)).is_false()
	assert_bool(OverQuota.candidate_shows(_data, OverQuota.SHEEP)).is_false()
	_start()
	assert_bool(OverQuota.guarded(_data, OverQuota.SHEEP)).is_true()
	assert_bool(OverQuota.candidate_shows(_data, OverQuota.SHEEP)).is_true()
	# Not freed yet: no audition.
	assert_bool(OverQuota.audition(_rules, OverQuota.SHEEP)).is_false()
	assert_bool(OverQuota.release(_rules, OverQuota.SHEEP)).is_true()
	assert_bool(OverQuota.release(_rules, OverQuota.SHEEP)).is_false()
	assert_bool(OverQuota.guarded(_data, OverQuota.SHEEP)).is_false()
	assert_bool(OverQuota.audition(_rules, OverQuota.SHEEP)).is_true()
	assert_bool(OverQuota.audition(_rules, OverQuota.SHEEP)).is_false()
	assert_bool(OverQuota.candidate_shows(_data, OverQuota.SHEEP)).is_false()
	assert_int(_data.counter(OverQuota.AUDITIONS)).is_equal(1)
	assert_bool(OverQuota.release(_rules, 3)).is_false()
	assert_bool(OverQuota.audition(_rules, -1)).is_false()


func test_the_three_auditions_in_any_order_complete_the_stage() -> void:
	for order: Array in [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]]:
		before_test()
		_start()
		for i: int in 3:
			assert_int(_stage()).is_equal(OverQuota.AUDITIONS_STAGE)
			assert_bool(OverQuota.release(_rules, order[i])).is_true()
			assert_bool(OverQuota.audition(_rules, order[i])).is_true()
			assert_int(_data.counter(OverQuota.AUDITIONS)).is_equal(i + 1)
		assert_int(_stage()).is_equal(OverQuota.RETURN_STAGE)
		for k: int in 3:
			assert_bool(OverQuota.is_auditioned(_data, k)).is_true()
			assert_bool(OverQuota.candidate_shows(_data, k)).is_false()


func test_talking_to_horace_mid_auditions_changes_nothing() -> void:
	_start()
	_rules.notify(O.TALK, OverQuota.HORACE)
	assert_int(_stage()).is_equal(OverQuota.AUDITIONS_STAGE)


func test_every_sign_pays_the_same_one_core() -> void:
	for choice: StringName in OverQuota.CHOICES:
		before_test()
		_start()
		_audition_all([2, 0, 1])
		_data.set_flag(QuestRules.choice_flag(QUEST, choice), true)
		_rules.notify(O.TALK, OverQuota.HORACE)
		assert_bool(OverQuota.is_done(_data)).is_true()
		assert_int(_data.wallet.cores).is_equal(1)
		assert_array(_paid).is_equal([[1, 0]])
		assert_str(String(OverQuota.sign_choice(_data))).is_equal(String(choice))


func test_the_quest_survives_a_save_at_every_stage() -> void:
	for step: int in 6:
		before_test()
		OverQuota.record_poop(_data, &"citadel", true)
		OverQuota.arrive(_data, &"citadel", &"citadel_wharf")
		if step >= 1:
			_start()
		if step >= 2:
			OverQuota.release(_rules, OverQuota.MULE)
		if step >= 3:
			OverQuota.audition(_rules, OverQuota.MULE)
		if step >= 4:
			_audition_all([0, 2])
		if step >= 5:
			_rules.notify(O.TALK, OverQuota.HORACE)
		var back: SaveData = SaveCodec.decode(SaveCodec.encode(_data)).data
		assert_int(QuestState.new(back.quests).stage(QUEST)).is_equal(_stage())
		assert_bool(QuestState.new(back.quests).is_done(QUEST)).is_equal(OverQuota.is_done(_data))
		assert_int(back.poops_dropped).is_equal(1)
		assert_str(String(OverQuota.waiting_campfire(back))).is_equal("citadel_wharf")
		for k: int in 3:
			assert_bool(OverQuota.is_freed(back, k)).is_equal(OverQuota.is_freed(_data, k))
			assert_bool(OverQuota.is_auditioned(back, k)).is_equal(OverQuota.is_auditioned(_data, k))
		assert_int(back.counter(OverQuota.AUDITIONS)).is_equal(_data.counter(OverQuota.AUDITIONS))
