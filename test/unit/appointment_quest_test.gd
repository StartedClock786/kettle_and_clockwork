extends GdUnitTestSuite
## Slice 3 chunk 12 (plan section 4.10, section 3 rule 2): the Appointment
## quest and the three stand-in notaries' quests from the real catalog,
## run through QuestRules. The slip is given and taken only by quest data;
## stamps go on only through StampBook; whichever comes first (the clerk or
## a notary) issues the slip; with three stamps one talk to the clerk keeps
## the appointment.

const O := QuestStageDef.Objective
const NOTARIES: Array[StringName] = [&"notary_bakers_row", &"notary_bureau_terrace",
	&"notary_gilded_heights"]

var _data: SaveData
var _rules: QuestRules


func before_test() -> void:
	_data = SaveData.new()
	var catalog: QuestCatalog = load("res://src/data/quest_catalog.tres") as QuestCatalog
	_rules = QuestRules.new(_data, catalog.quests)


func _stage() -> int:
	return _rules.state.stage(StampBook.QUEST)


func _all_notaries() -> void:
	for n: StringName in NOTARIES:
		_rules.notify(O.TALK, n)


# --- the data ---

func test_the_catalog_has_the_appointment_and_three_notary_quests() -> void:
	var catalog: QuestCatalog = load("res://src/data/quest_catalog.tres") as QuestCatalog
	var appt: QuestDef = catalog.quest(StampBook.QUEST)
	assert_object(appt).is_not_null()
	assert_int(appt.stages.size()).is_equal(3)
	assert_array(Array(appt.validate(SaveData.HERO_IDS))).is_empty()
	for n: StringName in NOTARIES:
		var d: QuestDef = catalog.quest(StringName("quest_" + String(n)))
		assert_object(d).override_failure_message(String(n)).is_not_null()
		assert_int(d.stages.size()).is_equal(1)
		assert_int(d.stages[0].objective).is_equal(O.TALK)
		assert_str(String(d.stages[0].target_id)).is_equal(String(n))
		assert_str(String(d.stages[0].reward_stamp)).is_equal(String(n))


func test_the_clerk_keeps_the_slip_and_sets_the_flag_on_the_last_stage() -> void:
	var last: QuestStageDef = _rules.def(StampBook.QUEST).stages[2]
	assert_int(last.objective).is_equal(O.TALK)
	assert_str(String(last.target_id)).is_equal("tax_clerk")
	assert_array(last.take_items).is_equal([StampBook.SLIP])
	assert_array(last.set_flags).is_equal([StampBook.KEPT_FLAG])


# --- notaries ---

func test_a_notary_talk_puts_his_stamp_on_the_slip() -> void:
	_rules.notify(O.TALK, &"notary_bakers_row")
	assert_array(_data.stamps).is_equal([&"notary_bakers_row"])
	assert_bool(_rules.state.is_done(&"quest_notary_bakers_row")).is_true()


func test_a_notary_stamps_once_however_often_you_talk() -> void:
	_rules.notify(O.TALK, &"notary_bakers_row")
	_rules.notify(O.TALK, &"notary_bakers_row")
	assert_array(_data.stamps).is_equal([&"notary_bakers_row"])


func test_a_notary_met_first_issues_the_slip() -> void:
	_rules.notify(O.TALK, &"notary_gilded_heights")
	assert_array(_data.key_items).is_equal([StampBook.SLIP])
	assert_int(_stage()).is_equal(1)
	assert_array(_rules.errand_lines()).is_equal([
		"The Appointment: Have the Appointment Slip stamped by three notaries.",
		"Key items: Appointment Slip"])


func test_three_notaries_fill_the_slip() -> void:
	_all_notaries()
	assert_int(StampBook.new(_data).count()).is_equal(3)
	assert_int(_stage()).is_equal(2)
	assert_array(_rules.errand_lines()).contains(
		["The Appointment: Show the stamped slip to the clerk at the Tax Office."])


func test_no_fourth_stamp_from_anyone() -> void:
	_all_notaries()
	assert_bool(_rules.give_stamp(&"debug_1")).is_false()
	assert_int(_data.stamps.size()).is_equal(3)


# --- the clerk ---

func test_the_clerk_issues_the_slip_through_his_flag() -> void:
	# His dialogue sets the flag; the quest gives the slip.
	_data.set_flag(StampBook.ISSUED_FLAG, true)
	_rules.notify(O.FLAG, StampBook.ISSUED_FLAG)
	assert_array(_data.key_items).is_equal([StampBook.SLIP])
	assert_int(_stage()).is_equal(1)
	# A notary after that does not issue a second one.
	_rules.notify(O.TALK, &"notary_bakers_row")
	assert_array(_data.key_items).is_equal([StampBook.SLIP])


func test_talking_to_the_clerk_without_three_stamps_keeps_nothing() -> void:
	_rules.notify(O.TALK, &"notary_bakers_row")
	_rules.notify(O.TALK, &"tax_clerk")
	_rules.notify(O.TALK, &"notary_bureau_terrace")
	_rules.notify(O.TALK, &"tax_clerk")
	assert_bool(_data.flag(StampBook.KEPT_FLAG)).is_false()
	assert_array(_data.key_items).is_equal([StampBook.SLIP])


func test_with_three_stamps_the_clerk_takes_the_slip() -> void:
	_all_notaries()
	assert_int(_rules.notify(O.TALK, &"tax_clerk")).is_equal(1)
	assert_bool(_data.flag(StampBook.KEPT_FLAG)).is_true()
	assert_array(_data.key_items).is_empty()
	assert_bool(_rules.state.is_done(StampBook.QUEST)).is_true()
	assert_array(_rules.errand_lines()).is_equal([QuestRules.NO_ERRANDS])


func test_one_talk_is_enough_even_if_he_was_never_met() -> void:
	# The stamps came first; the clerk's very first talk keeps the appointment.
	_all_notaries()
	_rules.notify(O.TALK, &"tax_clerk")
	assert_bool(StampBook.new(_data).is_kept()).is_true()


func test_the_slip_never_comes_back_after_it_is_kept() -> void:
	_all_notaries()
	_rules.notify(O.TALK, &"tax_clerk")
	_data.set_flag(StampBook.ISSUED_FLAG, true)
	_rules.notify(O.FLAG, StampBook.ISSUED_FLAG)
	_rules.notify(O.TALK, &"tax_clerk")
	_rules.give_stamp(&"debug_1")
	assert_array(_data.key_items).is_empty()
	assert_int(_data.stamps.size()).is_equal(3)


func test_the_appointment_survives_a_save_and_reload() -> void:
	_all_notaries()
	_rules.notify(O.TALK, &"tax_clerk")
	var back: SaveData = SaveCodec.decode(SaveCodec.encode(_data)).data
	var catalog: QuestCatalog = load("res://src/data/quest_catalog.tres") as QuestCatalog
	var again := QuestRules.new(back, catalog.quests)
	for n: StringName in NOTARIES:
		again.notify(O.TALK, n)
	again.notify(O.TALK, &"tax_clerk")
	assert_bool(back.flag(StampBook.KEPT_FLAG)).is_true()
	assert_array(back.key_items).is_empty()
	assert_array(back.stamps).is_equal(NOTARIES)
