extends GdUnitTestSuite
## Slice 3 chunk 12 (plan section 4.10, section 3 rule 2): the Appointment
## quest from the real catalog, run through QuestRules. The slip is given
## and taken only by quest data; stamps go on only through StampBook;
## whichever comes first (the clerk or a stamp) issues the slip; with three
## stamps one talk to the clerk keeps the appointment.
##
## Slice 4 chunk 8: the stand-in notaries and their quests are gone; exactly
## three quests stamp (plan section 2), each through its stage's
## reward_stamp, which is QuestRules.give_stamp with the quest's source.

const O := QuestStageDef.Objective
## The stamp quests' sources and the quests that give them.
const STAMPS: Array[StringName] = [StampBook.COLLATERAL, StampBook.PENDING_DECEASED,
	StampBook.OFF_WITH_HIS_HEAD]
const STAMP_QUESTS: Array[StringName] = [&"quest_collateral", &"quest_pending_deceased",
	&"quest_off_with_his_head"]

var _data: SaveData
var _rules: QuestRules


func before_test() -> void:
	_data = SaveData.new()
	var catalog: QuestCatalog = load("res://src/data/quest_catalog.tres") as QuestCatalog
	_rules = QuestRules.new(_data, catalog.quests)


func _stage() -> int:
	return _rules.state.stage(StampBook.QUEST)


## The three stamps, as the three quests' stages give them.
func _all_stamps() -> void:
	for n: StringName in STAMPS:
		_rules.give_stamp(n)


# --- the data ---

func test_the_catalog_has_the_appointment_and_exactly_three_stamp_quests() -> void:
	var catalog: QuestCatalog = load("res://src/data/quest_catalog.tres") as QuestCatalog
	var appt: QuestDef = catalog.quest(StampBook.QUEST)
	assert_object(appt).is_not_null()
	assert_int(appt.stages.size()).is_equal(3)
	assert_array(Array(appt.validate(SaveData.HERO_IDS))).is_empty()
	var found: Dictionary = {}
	for d: QuestDef in catalog.quests:
		for s: QuestStageDef in d.stages:
			if s.reward_stamp != &"":
				found[d.quest_id] = s.reward_stamp
	assert_int(found.size()).is_equal(3)
	for i: int in 3:
		assert_str(String(found.get(STAMP_QUESTS[i], &""))).is_equal(String(STAMPS[i]))
	for n: StringName in [&"quest_notary_bakers_row", &"quest_notary_bureau_terrace",
			&"quest_notary_gilded_heights"]:
		assert_object(catalog.quest(n)).override_failure_message(String(n)).is_null()


func test_the_clerk_keeps_the_slip_and_sets_the_flag_on_the_last_stage() -> void:
	var last: QuestStageDef = _rules.def(StampBook.QUEST).stages[2]
	assert_int(last.objective).is_equal(O.TALK)
	assert_str(String(last.target_id)).is_equal("tax_clerk")
	assert_array(last.take_items).is_equal([StampBook.SLIP])
	assert_array(last.set_flags).is_equal([StampBook.KEPT_FLAG])


# --- stamps ---

func test_a_stamp_goes_on_the_slip_once() -> void:
	assert_bool(_rules.give_stamp(StampBook.COLLATERAL)).is_true()
	assert_bool(_rules.give_stamp(StampBook.COLLATERAL)).is_false()
	assert_array(_data.stamps).is_equal([StampBook.COLLATERAL])


func test_a_stamp_first_issues_the_slip() -> void:
	_rules.give_stamp(StampBook.OFF_WITH_HIS_HEAD)
	assert_array(_data.key_items).is_equal([StampBook.SLIP])
	assert_int(_stage()).is_equal(1)
	assert_array(_rules.errand_lines()).is_equal([
		"The Appointment: Get three stamps on the Appointment Slip. Try Baker's Row, Garrison Steps and Bureau Terrace.",
		"Key items: Appointment Slip"])


func test_three_stamps_fill_the_slip() -> void:
	_all_stamps()
	assert_int(StampBook.new(_data).count()).is_equal(3)
	assert_int(_stage()).is_equal(2)
	assert_array(_rules.errand_lines()).contains(
		["The Appointment: Show the stamped slip to the clerk at the Tax Office."])


func test_no_fourth_stamp_from_anyone() -> void:
	_all_stamps()
	assert_bool(_rules.give_stamp(&"debug_1")).is_false()
	assert_int(_data.stamps.size()).is_equal(3)


# --- the clerk ---

func test_the_clerk_issues_the_slip_through_his_flag() -> void:
	# His dialogue sets the flag; the quest gives the slip.
	_data.set_flag(StampBook.ISSUED_FLAG, true)
	_rules.notify(O.FLAG, StampBook.ISSUED_FLAG)
	assert_array(_data.key_items).is_equal([StampBook.SLIP])
	assert_int(_stage()).is_equal(1)
	# A stamp after that does not issue a second one.
	_rules.give_stamp(StampBook.COLLATERAL)
	assert_array(_data.key_items).is_equal([StampBook.SLIP])


func test_talking_to_the_clerk_without_three_stamps_keeps_nothing() -> void:
	_rules.give_stamp(StampBook.COLLATERAL)
	_rules.notify(O.TALK, &"tax_clerk")
	_rules.give_stamp(StampBook.PENDING_DECEASED)
	_rules.notify(O.TALK, &"tax_clerk")
	assert_bool(_data.flag(StampBook.KEPT_FLAG)).is_false()
	assert_array(_data.key_items).is_equal([StampBook.SLIP])


func test_with_three_stamps_the_clerk_takes_the_slip() -> void:
	_all_stamps()
	assert_int(_rules.notify(O.TALK, &"tax_clerk")).is_equal(1)
	assert_bool(_data.flag(StampBook.KEPT_FLAG)).is_true()
	assert_array(_data.key_items).is_empty()
	assert_bool(_rules.state.is_done(StampBook.QUEST)).is_true()
	assert_array(_rules.errand_lines()).is_equal([QuestRules.NO_ERRANDS])


func test_one_talk_is_enough_even_if_he_was_never_met() -> void:
	# The stamps came first; the clerk's very first talk keeps the appointment.
	_all_stamps()
	_rules.notify(O.TALK, &"tax_clerk")
	assert_bool(StampBook.new(_data).is_kept()).is_true()


func test_the_slip_never_comes_back_after_it_is_kept() -> void:
	_all_stamps()
	_rules.notify(O.TALK, &"tax_clerk")
	_data.set_flag(StampBook.ISSUED_FLAG, true)
	_rules.notify(O.FLAG, StampBook.ISSUED_FLAG)
	_rules.notify(O.TALK, &"tax_clerk")
	_rules.give_stamp(&"debug_1")
	assert_array(_data.key_items).is_empty()
	assert_int(_data.stamps.size()).is_equal(3)


func test_the_appointment_survives_a_save_and_reload() -> void:
	_all_stamps()
	_rules.notify(O.TALK, &"tax_clerk")
	var back: SaveData = SaveCodec.decode(SaveCodec.encode(_data)).data
	var catalog: QuestCatalog = load("res://src/data/quest_catalog.tres") as QuestCatalog
	var again := QuestRules.new(back, catalog.quests)
	for n: StringName in STAMPS:
		again.give_stamp(n)
	again.notify(O.TALK, &"tax_clerk")
	assert_bool(back.flag(StampBook.KEPT_FLAG)).is_true()
	assert_array(back.key_items).is_empty()
	assert_array(back.stamps).is_equal(STAMPS)
