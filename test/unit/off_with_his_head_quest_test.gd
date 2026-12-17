extends GdUnitTestSuite
## Slice 4 chunk 8 (plan section 4.8 quest 3, section 2 "Stamp quests" and
## "Choices"): *Off With His Head (Allegedly)* from the real catalog, run
## through QuestRules. Dimble's first talk starts it; the three props
## complete stage 1 in any order; the show's actions work only while stage
## 2 runs, are saved as the counter show_actions, and a catch sets it back
## to 0; the fourth action stamps the slip once (only while it has room;
## never when Gilt stamped: his alias) and takes the props; Dimble's talk
## after it pays 1 Core, whichever cause is chosen; the quest survives a
## save at every stage.

const O := QuestStageDef.Objective
const R := ClipboardWatch.Result
const QUEST: StringName = OffWithHisHead.QUEST
const DT: float = 1.0 / 60.0

var _data: SaveData
var _rules: QuestRules
var _paid: Array = []
var _stamped: Array[StringName] = []


func before_test() -> void:
	_data = SaveData.new()
	_rules = _make(_data)


func _make(data: SaveData) -> QuestRules:
	var catalog: QuestCatalog = load("res://src/data/quest_catalog.tres") as QuestCatalog
	var rules := QuestRules.new(data, catalog.quests)
	_paid = []
	_stamped = []
	rules.paid.connect(func(c: int, s: int) -> void: _paid.append([c, s]))
	rules.stamped.connect(func(id: StringName, _n: int) -> void: _stamped.append(id))
	return rules


func _stage() -> int:
	return _rules.state.stage(QUEST)


func _start() -> void:
	assert_int(_rules.notify(O.TALK, OffWithHisHead.DIMBLE)).is_equal(1)
	assert_int(_stage()).is_equal(OffWithHisHead.PROPS_STAGE)


func _collect(item: StringName) -> void:
	if not _data.key_items.has(item):
		_data.key_items.append(item)
	_rules.notify(O.COLLECT, item)


func _props() -> void:
	for item: StringName in OffWithHisHead.PROPS:
		_collect(item)
	assert_int(_stage()).is_equal(OffWithHisHead.SHOW_STAGE)


## The four actions while she looks down (a fresh watch looks down for 3 s).
func _show() -> void:
	var w: ClipboardWatch = OffWithHisHead.watch(_data)
	for action: StringName in ClipboardWatch.ACTIONS:
		assert_int(OffWithHisHead.act(_rules, w, action)).is_equal(R.DONE)


func test_the_catalog_has_the_quest_as_the_plan_lists_it() -> void:
	var catalog: QuestCatalog = load("res://src/data/quest_catalog.tres") as QuestCatalog
	var d: QuestDef = catalog.quest(QUEST)
	assert_object(d).is_not_null()
	assert_str(d.display_name).is_equal("Off With His Head (Allegedly)")
	assert_array(Array(d.validate(SaveData.HERO_IDS))).is_empty()
	assert_object(d.start_conditions).is_null()
	assert_int(d.stages.size()).is_equal(OffWithHisHead.STAGE_COUNT)
	assert_int(d.stages[0].objective).is_equal(O.TALK)
	assert_str(String(d.stages[0].target_id)).is_equal("dimble")
	assert_int(d.stages[1].objective).is_equal(O.HAVE_ALL)
	assert_array(Array(d.stages[1].target_items)) \
		.contains_exactly_in_any_order([&"cabbage", &"raspberry_jam", &"trapdoor_key"])
	assert_int(d.stages[2].objective).is_equal(O.COUNT)
	assert_str(String(d.stages[2].target_id)).is_equal("show_actions")
	assert_int(d.stages[2].target_count).is_equal(4)
	assert_int(d.stages[3].objective).is_equal(O.TALK)
	assert_str(String(d.stages[3].target_id)).is_equal("dimble")
	for i: int in d.stages.size():
		var s: QuestStageDef = d.stages[i]
		assert_int(s.reward_cores).is_equal(1 if i == OffWithHisHead.CERTIFICATE_STAGE else 0)
		assert_str(String(s.reward_stamp)).is_equal("off_with_his_head" if i == OffWithHisHead.SHOW_STAGE else "")
		assert_int(s.reward_shards).is_equal(0)
		assert_array(Array(s.give_items)).is_empty()
		assert_str(s.short_text).is_not_empty()
	assert_array(Array(d.stages[2].take_items)) \
		.contains_exactly_in_any_order([&"cabbage", &"raspberry_jam", &"trapdoor_key"])
	assert_str(String(OffWithHisHead.STAMP)).is_equal(String(StampBook.OFF_WITH_HIS_HEAD))
	assert_str(String(StampBook.canonical(&"notary_gilded_heights"))).is_equal("off_with_his_head")


func test_the_notary_quests_are_gone_from_the_catalog() -> void:
	var catalog: QuestCatalog = load("res://src/data/quest_catalog.tres") as QuestCatalog
	for id: StringName in [&"quest_notary_bakers_row", &"quest_notary_bureau_terrace",
			&"quest_notary_gilded_heights"]:
		assert_object(catalog.quest(id)).override_failure_message(String(id)).is_null()
	for n: StringName in [&"notary_bakers_row", &"notary_bureau_terrace", &"notary_gilded_heights"]:
		assert_int(_rules.notify(O.TALK, n)).is_equal(0)
	assert_array(_data.stamps).is_empty()
	# Exactly three quests stamp (plan section 2).
	var stampers: Array[StringName] = []
	for d: QuestDef in catalog.quests:
		for s: QuestStageDef in d.stages:
			if s.reward_stamp != &"":
				stampers.append(d.quest_id)
	assert_array(stampers).contains_exactly_in_any_order(
		[&"quest_collateral", &"quest_pending_deceased", &"quest_off_with_his_head"])


func test_dimbles_first_talk_starts_it() -> void:
	assert_int(_stage()).is_equal(-1)
	_start()
	assert_array(_paid).is_empty()
	assert_array(_data.stamps).is_empty()
	assert_bool(OffWithHisHead.props_wanted(_data)).is_true()
	assert_array(Array(_rules.errand_lines())).contains(
		["Off With His Head (Allegedly): " + _rules.def(QUEST).stages[1].short_text])


func test_the_props_in_every_order_complete_the_stage_on_the_last_only() -> void:
	var orders: Array = [
		[OffWithHisHead.CABBAGE, OffWithHisHead.JAM, OffWithHisHead.KEY],
		[OffWithHisHead.CABBAGE, OffWithHisHead.KEY, OffWithHisHead.JAM],
		[OffWithHisHead.JAM, OffWithHisHead.CABBAGE, OffWithHisHead.KEY],
		[OffWithHisHead.JAM, OffWithHisHead.KEY, OffWithHisHead.CABBAGE],
		[OffWithHisHead.KEY, OffWithHisHead.CABBAGE, OffWithHisHead.JAM],
		[OffWithHisHead.KEY, OffWithHisHead.JAM, OffWithHisHead.CABBAGE],
	]
	for order: Array in orders:
		_data = SaveData.new()
		_rules = _make(_data)
		_start()
		for i: int in 3:
			_collect(order[i])
			var want: int = OffWithHisHead.SHOW_STAGE if i == 2 else OffWithHisHead.PROPS_STAGE
			assert_int(_stage()).override_failure_message("%s at %d" % [str(order), i]).is_equal(want)
		assert_bool(OffWithHisHead.show_runs(_data)).is_true()


func test_props_held_before_the_talk_complete_the_stage_at_once() -> void:
	for item: StringName in OffWithHisHead.PROPS:
		_data.key_items.append(item)
	_rules.notify(O.TALK, OffWithHisHead.DIMBLE)
	assert_int(_stage()).is_equal(OffWithHisHead.SHOW_STAGE)


func test_the_show_works_only_while_stage_2_runs() -> void:
	var w: ClipboardWatch = OffWithHisHead.watch(_data)
	assert_int(OffWithHisHead.act(_rules, w, ClipboardWatch.TRAPDOOR)).is_equal(R.UNKNOWN)
	_start()
	assert_int(OffWithHisHead.act(_rules, w, ClipboardWatch.TRAPDOOR)).is_equal(R.UNKNOWN)
	assert_dict(_data.counters).is_empty()
	_props()
	assert_int(OffWithHisHead.act(_rules, w, ClipboardWatch.TRAPDOOR)).is_equal(R.DONE)
	assert_int(_data.counter(OffWithHisHead.SHOW_ACTIONS)).is_equal(1)
	assert_int(OffWithHisHead.act(null, w, ClipboardWatch.FENNICK)).is_equal(R.UNKNOWN)
	assert_int(OffWithHisHead.act(_rules, null, ClipboardWatch.FENNICK)).is_equal(R.UNKNOWN)


func test_a_catch_sets_the_saved_count_back_to_zero() -> void:
	_start()
	_props()
	var w: ClipboardWatch = OffWithHisHead.watch(_data)
	assert_int(OffWithHisHead.act(_rules, w, ClipboardWatch.TRAPDOOR)).is_equal(R.DONE)
	assert_int(OffWithHisHead.act(_rules, w, ClipboardWatch.FENNICK)).is_equal(R.DONE)
	assert_int(_data.counter(OffWithHisHead.SHOW_ACTIONS)).is_equal(2)
	w.tick(3.0)
	assert_bool(w.looking_up()).is_true()
	assert_int(OffWithHisHead.act(_rules, w, ClipboardWatch.CABBAGE)).is_equal(R.CAUGHT)
	assert_int(_data.counter(OffWithHisHead.SHOW_ACTIONS)).is_equal(0)
	assert_int(_stage()).is_equal(OffWithHisHead.SHOW_STAGE)
	# A spot out of order is not saved.
	assert_int(OffWithHisHead.act(_rules, w, ClipboardWatch.JAM)).is_equal(R.NOT_YET)
	assert_int(_data.counter(OffWithHisHead.SHOW_ACTIONS)).is_equal(0)
	assert_int(OffWithHisHead.actions_done(_data)).is_equal(0)


func test_the_fourth_action_stamps_the_slip_once_and_takes_the_props() -> void:
	_start()
	_props()
	_show()
	assert_int(_stage()).is_equal(OffWithHisHead.CERTIFICATE_STAGE)
	assert_bool(OffWithHisHead.show_over(_data)).is_true()
	assert_array(_data.stamps).is_equal([&"off_with_his_head"] as Array[StringName])
	assert_array(_stamped).is_equal([&"off_with_his_head"] as Array[StringName])
	assert_bool(_data.flag(StampBook.ISSUED_FLAG)).is_true()
	for item: StringName in OffWithHisHead.PROPS:
		assert_array(_data.key_items).not_contains([item])
	assert_array(_paid).is_empty()
	assert_int(OffWithHisHead.actions_done(_data)).is_equal(4)
	# Nothing more from the spots.
	var w: ClipboardWatch = OffWithHisHead.watch(_data)
	assert_int(OffWithHisHead.act(_rules, w, ClipboardWatch.JAM)).is_equal(R.UNKNOWN)
	assert_array(_data.stamps).has_size(1)


func test_dimbles_talk_after_the_show_pays_one_core_whichever_cause() -> void:
	for c: StringName in OffWithHisHead.CAUSES:
		_data = SaveData.new()
		_rules = _make(_data)
		_start()
		_props()
		_show()
		var before: int = _data.wallet.cores
		_data.set_flag(QuestRules.choice_flag(QUEST, c), true)
		assert_int(_rules.notify(O.TALK, OffWithHisHead.DIMBLE)).is_equal(1)
		assert_bool(_rules.state.is_done(QUEST)).is_true()
		assert_int(_data.wallet.cores).override_failure_message(String(c)).is_equal(before + 1)
		assert_array(_paid).is_equal([[1, 0]])
		assert_str(String(OffWithHisHead.cause(_data))).is_equal(String(c))
		assert_array(_data.stamps).is_equal([&"off_with_his_head"] as Array[StringName])
		# Nothing more, however often anyone talks.
		assert_int(_rules.notify(O.TALK, OffWithHisHead.DIMBLE)).is_equal(0)
		assert_bool(_rules.advance(QUEST)).is_false()
		assert_int(_data.wallet.cores).is_equal(before + 1)


func test_the_choice_flag_names() -> void:
	assert_str(String(QuestRules.choice_flag(QUEST, OffWithHisHead.NATURAL_CAUSES))) \
		.is_equal("choice_off_with_his_head_natural_causes")
	assert_str(String(OffWithHisHead.cause(_data))).is_equal("")


func test_a_full_slip_gets_no_stamp_and_the_quest_still_pays_its_core() -> void:
	for id: StringName in [&"debug_1", &"debug_2", &"debug_3"]:
		_rules.give_stamp(id)
	_stamped.clear()
	_start()
	_props()
	_show()
	_rules.notify(O.TALK, OffWithHisHead.DIMBLE)
	assert_bool(_rules.state.is_done(QUEST)).is_true()
	assert_array(_data.stamps).is_equal([&"debug_1", &"debug_2", &"debug_3"] as Array[StringName])
	assert_array(_stamped).is_empty()
	assert_array(_paid).is_equal([[1, 0]])


func test_gilts_stamp_from_an_old_save_counts_as_this_quests() -> void:
	# A version 3 save made while the notaries stood (chunks 0 to 7) keeps a
	# notary's stamp under his own id.
	_data.stamps.append(&"notary_gilded_heights")
	_start()
	_props()
	_show()
	_rules.notify(O.TALK, OffWithHisHead.DIMBLE)
	assert_bool(_rules.state.is_done(QUEST)).is_true()
	assert_array(_data.stamps).is_equal([&"notary_gilded_heights"] as Array[StringName])
	assert_array(_stamped).is_empty()
	assert_array(_paid).is_equal([[1, 0]])


func test_the_quest_survives_a_save_at_every_stage_and_pays_once() -> void:
	# 0: not started; 1: props, one held; 2: the show, two actions done;
	# 3: Dimble fainted; 4: done.
	for n: int in 5:
		_data = SaveData.new()
		_rules = _make(_data)
		if n >= 1:
			_start()
			_collect(OffWithHisHead.JAM)
		if n >= 2:
			_collect(OffWithHisHead.KEY)
			_collect(OffWithHisHead.CABBAGE)
			var w: ClipboardWatch = OffWithHisHead.watch(_data)
			OffWithHisHead.act(_rules, w, ClipboardWatch.TRAPDOOR)
			OffWithHisHead.act(_rules, w, ClipboardWatch.FENNICK)
		if n >= 3:
			var w3: ClipboardWatch = OffWithHisHead.watch(_data)
			OffWithHisHead.act(_rules, w3, ClipboardWatch.CABBAGE)
			OffWithHisHead.act(_rules, w3, ClipboardWatch.JAM)
		if n >= 4:
			_data.set_flag(QuestRules.choice_flag(QUEST, OffWithHisHead.PAPERWORK), true)
			_rules.notify(O.TALK, OffWithHisHead.DIMBLE)
		var loaded: SaveData = SaveCodec.decode(SaveCodec.encode(_data)).data
		assert_object(SaveCodec.to_dict(loaded)).is_equal(SaveCodec.to_dict(_data))
		_data = loaded
		_rules = _make(loaded)
		var want_stage: Array[int] = [-1, 1, 2, 3, 4]
		assert_int(_stage()).override_failure_message("save %d" % n).is_equal(want_stage[n])
		if n == 1:
			assert_array(loaded.key_items).is_equal([OffWithHisHead.JAM] as Array[StringName])
		if n == 2:
			assert_int(OffWithHisHead.actions_done(loaded)).is_equal(2)
			assert_str(String(OffWithHisHead.watch(loaded).next_action())).is_equal("cabbage")
		# Finish from here.
		if n == 0:
			_start()
		if n <= 1:
			for item: StringName in OffWithHisHead.PROPS:
				_collect(item)
		if n <= 2:
			var w2: ClipboardWatch = OffWithHisHead.watch(_data)
			while not OffWithHisHead.show_over(_data):
				assert_int(OffWithHisHead.act(_rules, w2, w2.next_action())).is_equal(R.DONE)
		if n <= 3:
			_rules.notify(O.TALK, OffWithHisHead.DIMBLE)
		assert_bool(_rules.state.is_done(QUEST)).is_true()
		assert_int(loaded.wallet.cores).override_failure_message("cores %d" % n).is_equal(1)
		assert_array(loaded.stamps).is_equal([&"off_with_his_head"] as Array[StringName])
		# The props are used up; the stamp issued the slip.
		assert_array(loaded.key_items).is_equal([StampBook.SLIP] as Array[StringName])
