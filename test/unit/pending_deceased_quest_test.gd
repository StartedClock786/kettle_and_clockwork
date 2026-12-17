extends GdUnitTestSuite
## Slice 4 chunk 7 (plan section 4.8 quest 2, section 2 "Stamp quests",
## section 4.12 counters): *Pending Deceased* from the real catalog, run
## through QuestRules. Pendleworth's first talk starts it; the windows work
## only while stage 1 runs; the card, the ticket and the box count are saved
## counters; a rejection blanks the card and bumps the ticket once; the
## sixth box (Window 1) completes the stage; the stamp and the Core come at
## Pendleworth's talk at Window 1, once; the quest survives a save at every
## stage.

const O := QuestStageDef.Objective
const R := StampChain.Result
const QUEST: StringName = &"quest_pending_deceased"
const ORDER: Array[int] = [3, 4, 6, 2, 5, 1]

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
	assert_int(_rules.notify(O.TALK, PendingDeceased.PENDLEWORTH)).is_equal(1)
	assert_int(_stage()).is_equal(PendingDeceased.CHAIN_STAGE)


func _flawless() -> void:
	for w: int in ORDER:
		assert_int(PendingDeceased.hand_in(_rules, w)).is_equal(R.STAMPED)


func test_the_catalog_has_the_quest_as_the_plan_lists_it() -> void:
	var catalog: QuestCatalog = load("res://src/data/quest_catalog.tres") as QuestCatalog
	var d: QuestDef = catalog.quest(QUEST)
	assert_object(d).is_not_null()
	assert_str(d.display_name).is_equal("Pending Deceased")
	assert_array(Array(d.validate(SaveData.HERO_IDS))).is_empty()
	assert_object(d.start_conditions).is_null()
	assert_int(d.stages.size()).is_equal(PendingDeceased.STAGE_COUNT)
	assert_int(d.stages[0].objective).is_equal(O.TALK)
	assert_str(String(d.stages[0].target_id)).is_equal("pendleworth")
	assert_int(d.stages[1].objective).is_equal(O.COUNT)
	assert_str(String(d.stages[1].target_id)).is_equal("windows_stamped")
	assert_int(d.stages[1].target_count).is_equal(6)
	assert_int(d.stages[2].objective).is_equal(O.TALK)
	assert_str(String(d.stages[2].target_id)).is_equal("pendleworth")
	for i: int in d.stages.size():
		var s: QuestStageDef = d.stages[i]
		assert_int(s.reward_cores).is_equal(1 if i == PendingDeceased.FINAL_STAGE else 0)
		assert_str(String(s.reward_stamp)).is_equal("pending_deceased" if i == PendingDeceased.FINAL_STAGE else "")
		assert_int(s.reward_shards).is_equal(0)
		assert_array(Array(s.give_items)).is_empty()
		assert_str(s.short_text).is_not_empty()
	assert_str(String(PendingDeceased.STAMP)).is_equal(String(StampBook.PENDING_DECEASED))
	assert_str(String(StampBook.canonical(&"notary_bureau_terrace"))).is_equal("pending_deceased")


func test_pendleworths_first_talk_starts_it_with_a_blank_card_and_ticket_9812() -> void:
	assert_int(_stage()).is_equal(-1)
	assert_bool(PendingDeceased.card_runs(_data)).is_false()
	_start()
	assert_bool(PendingDeceased.card_runs(_data)).is_true()
	assert_int(PendingDeceased.chain(_data).card).is_equal(0)
	assert_int(PendingDeceased.ticket(_data)).is_equal(9812)
	assert_array(_paid).is_empty()
	assert_array(_data.stamps).is_empty()
	assert_array(Array(_rules.errand_lines())).contains(
		["Pending Deceased: " + _rules.def(QUEST).stages[1].short_text])


func test_the_windows_work_only_while_the_chain_runs() -> void:
	for w: int in StampChain.WINDOWS:
		assert_int(PendingDeceased.hand_in(_rules, w)).is_equal(R.UNKNOWN)
	assert_int(_stage()).is_equal(-1)
	assert_dict(_data.counters).is_empty()
	# Mrs. Higgle and the clues never start it.
	for id: StringName in [PendingDeceased.HIGGLE, &"hall_poster", &"hall_leaflet", &"hall_plaque", &"hall_note"]:
		assert_int(_rules.notify(O.TALK, id)).is_equal(0)
	assert_int(_stage()).is_equal(-1)
	_start()
	_flawless()
	assert_int(_stage()).is_equal(PendingDeceased.FINAL_STAGE)
	for w: int in StampChain.WINDOWS:
		assert_int(PendingDeceased.hand_in(_rules, w)).is_equal(R.UNKNOWN)
	assert_int(PendingDeceased.hand_in(null, 3)).is_equal(R.UNKNOWN)


func test_every_valid_order_completes_the_stage_on_the_sixth_box_only() -> void:
	for order: Array in StampChain.valid_orders():
		_data = SaveData.new()
		_rules = _make(_data)
		_start()
		for i: int in order.size():
			assert_int(PendingDeceased.hand_in(_rules, int(order[i]))).is_equal(R.STAMPED)
			assert_int(_data.counter(PendingDeceased.WINDOWS_STAMPED)).is_equal(i + 1)
			var want: int = PendingDeceased.FINAL_STAGE if i == 5 else PendingDeceased.CHAIN_STAGE
			assert_int(_stage()).override_failure_message("%s at %d" % [str(order), i]).is_equal(want)
		assert_int(int(order[5])).is_equal(1)
		assert_bool(PendingDeceased.at_window_one(_data)).is_true()
		assert_int(_data.counter(PendingDeceased.CARD)).is_equal(StampChain.FULL_CARD)
		assert_array(_paid).is_empty()
		assert_array(_data.stamps).is_empty()


func test_a_rejection_blanks_the_saved_card_and_bumps_the_saved_ticket_once() -> void:
	_start()
	assert_int(PendingDeceased.hand_in(_rules, 3)).is_equal(R.STAMPED)
	assert_int(PendingDeceased.hand_in(_rules, 4)).is_equal(R.STAMPED)
	assert_int(_data.counter(PendingDeceased.WINDOWS_STAMPED)).is_equal(2)
	assert_int(PendingDeceased.hand_in(_rules, 2)).is_equal(R.REJECTED)
	assert_int(_data.counter(PendingDeceased.CARD)).is_equal(0)
	assert_int(_data.counter(PendingDeceased.WINDOWS_STAMPED)).is_equal(0)
	assert_int(_data.counter(PendingDeceased.TICKET)).is_equal(9813)
	assert_int(_stage()).is_equal(PendingDeceased.CHAIN_STAGE)
	# A box already on the card is no rejection.
	assert_int(PendingDeceased.hand_in(_rules, 3)).is_equal(R.STAMPED)
	assert_int(PendingDeceased.hand_in(_rules, 3)).is_equal(R.ALREADY)
	assert_int(_data.counter(PendingDeceased.TICKET)).is_equal(9813)
	assert_int(PendingDeceased.hand_in(_rules, 1)).is_equal(R.REJECTED)
	assert_int(PendingDeceased.ticket(_data)).is_equal(9814)
	# Through a save and back, the card and ticket stay.
	assert_int(PendingDeceased.hand_in(_rules, 3)).is_equal(R.STAMPED)
	var loaded: SaveData = SaveCodec.decode(SaveCodec.encode(_data)).data
	assert_int(PendingDeceased.ticket(loaded)).is_equal(9814)
	assert_array(PendingDeceased.chain(loaded).stamped_windows()).is_equal([3])
	assert_int(loaded.counter(PendingDeceased.WINDOWS_STAMPED)).is_equal(1)


func test_the_stamp_and_core_come_at_window_one_once() -> void:
	_start()
	_flawless()
	assert_array(_paid).is_empty()
	var before: int = _data.wallet.cores
	assert_int(_rules.notify(O.TALK, PendingDeceased.PENDLEWORTH)).is_greater_equal(1)
	assert_bool(_rules.state.is_done(QUEST)).is_true()
	assert_int(_data.wallet.cores).is_equal(before + 1)
	assert_array(_paid).is_equal([[1, 0]])
	assert_array(_data.stamps).is_equal([&"pending_deceased"] as Array[StringName])
	assert_array(_stamped).is_equal([&"pending_deceased"] as Array[StringName])
	# The first stamp issues the slip.
	assert_bool(_data.flag(StampBook.ISSUED_FLAG)).is_true()
	assert_int(PendingDeceased.display_number(_data)).is_equal(9812)
	# Nothing more, however often anyone talks or hands in.
	assert_int(_rules.notify(O.TALK, PendingDeceased.PENDLEWORTH)).is_equal(0)
	assert_bool(_rules.advance(QUEST)).is_false()
	for w: int in StampChain.WINDOWS:
		assert_int(PendingDeceased.hand_in(_rules, w)).is_equal(R.UNKNOWN)
	assert_int(_data.wallet.cores).is_equal(before + 1)
	assert_array(_data.stamps).has_size(1)


func test_the_display_shows_one_until_done_then_the_ticket_held() -> void:
	assert_int(PendingDeceased.display_number(_data)).is_equal(1)
	_start()
	assert_int(PendingDeceased.hand_in(_rules, 6)).is_equal(R.REJECTED)
	assert_int(PendingDeceased.hand_in(_rules, 5)).is_equal(R.REJECTED)
	_flawless()
	assert_int(PendingDeceased.display_number(_data)).is_equal(1)
	_rules.notify(O.TALK, PendingDeceased.PENDLEWORTH)
	assert_int(PendingDeceased.display_number(_data)).is_equal(9814)


func test_a_full_slip_gets_no_stamp_and_the_quest_still_pays_its_core() -> void:
	for id: StringName in [&"debug_1", &"debug_2", &"debug_3"]:
		_rules.give_stamp(id)
	_stamped.clear()
	_start()
	_flawless()
	_rules.notify(O.TALK, PendingDeceased.PENDLEWORTH)
	assert_bool(_rules.state.is_done(QUEST)).is_true()
	assert_array(_data.stamps).is_equal([&"debug_1", &"debug_2", &"debug_3"] as Array[StringName])
	assert_array(_stamped).is_empty()
	assert_array(_paid).is_equal([[1, 0]])


func test_quartus_stamp_counts_as_pendleworths_so_it_never_stamps_twice() -> void:
	# Chunk 8 removed Quill; a version 3 save made while he stood (chunks 0
	# to 7) can still hold his stamp under his own id.
	_data.stamps.append(&"notary_bureau_terrace")
	_stamped.clear()
	_start()
	_flawless()
	_rules.notify(O.TALK, PendingDeceased.PENDLEWORTH)
	assert_bool(_rules.state.is_done(QUEST)).is_true()
	assert_array(_data.stamps).is_equal([&"notary_bureau_terrace"] as Array[StringName])
	assert_array(_stamped).is_empty()
	assert_array(_paid).is_equal([[1, 0]])


func test_the_quest_survives_a_save_at_every_stage_and_pays_once() -> void:
	# 0: not started; 1: chain, card blank; 2: chain, three boxes after a
	# rejection; 3: at Window 1; 4: done.
	for n: int in 5:
		_data = SaveData.new()
		_rules = _make(_data)
		if n >= 1:
			_start()
		if n >= 2:
			PendingDeceased.hand_in(_rules, 4)
			for w: int in [3, 4, 6]:
				PendingDeceased.hand_in(_rules, w)
		if n >= 3:
			for w: int in [2, 5, 1]:
				PendingDeceased.hand_in(_rules, w)
		if n >= 4:
			_rules.notify(O.TALK, PendingDeceased.PENDLEWORTH)
		var loaded: SaveData = SaveCodec.decode(SaveCodec.encode(_data)).data
		assert_object(SaveCodec.to_dict(loaded)).is_equal(SaveCodec.to_dict(_data))
		_data = loaded
		_rules = _make(loaded)
		var want_stage: Array[int] = [-1, 1, 1, 2, 3]
		assert_int(_stage()).override_failure_message("save %d" % n).is_equal(want_stage[n])
		if n == 2:
			assert_array(PendingDeceased.chain(loaded).stamped_windows()).is_equal([3, 4, 6])
		if n >= 2:
			assert_int(PendingDeceased.ticket(loaded)).is_equal(9813)
		# Finish from here.
		if n == 0:
			_start()
		if n <= 2:
			for w: int in ORDER:
				PendingDeceased.hand_in(_rules, w)
		if n <= 3:
			_rules.notify(O.TALK, PendingDeceased.PENDLEWORTH)
		assert_bool(_rules.state.is_done(QUEST)).is_true()
		assert_int(loaded.wallet.cores).override_failure_message("cores %d" % n).is_equal(1)
		assert_array(loaded.stamps).is_equal([&"pending_deceased"] as Array[StringName])
		assert_int(PendingDeceased.display_number(loaded)).is_equal(9812 if n < 2 else 9813)
