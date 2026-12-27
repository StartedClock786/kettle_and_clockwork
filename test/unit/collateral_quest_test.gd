extends GdUnitTestSuite
## Slice 4 chunk 6 (plan section 4.8 quest 1, section 2 "Stamp quests" and
## "Choices", section 3 rule 2): *Collateral* from the real catalog, run
## through QuestRules. Four TALK stages in order with their Errands lines;
## Edmund's first talk hands over the loaf; Ivy's stage stamps the slip only
## while it has room (and never twice with Crumb's alias), takes the loaf and
## sends her out of the Ward; the Core comes at the return, once, whichever
## choice; the quest survives a save at every stage.

const O := QuestStageDef.Objective
const QUEST: StringName = &"quest_collateral"
## The plan's stages: target, Errands line.
const STAGES: Array = [
	[&"edmund", "Edmund the baker has a loaf for someone at the Collateral Ward."],
	[&"ward_matron", "Take Edmund's loaf to the Collateral Ward. Ask the Matron for Ivy."],
	[&"ivy", "Talk to Ivy at the intake window in the Collateral Ward."],
	[&"edmund", "Go back to Edmund outside his bakery on Baker's Row. He's there by day."],
]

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


## Talks the quest up to (not including) stage index [param n].
func _run_to(n: int) -> void:
	for i: int in n:
		_rules.notify(O.TALK, STAGES[i][0])
	assert_int(_stage()).is_equal(n if n > 0 else -1)


## The return as dialogue does it: the choice flag, then the talk.
func _return(option: StringName) -> void:
	var ctx := DialogueContext.make("brute", _data)
	ctx.choose(String(QUEST), String(option), ["tell", "dont_tell"])
	_rules.notify(O.TALK, Collateral.EDMUND)


func test_the_catalog_has_the_quest_as_the_plan_lists_it() -> void:
	var catalog: QuestCatalog = load("res://src/data/quest_catalog.tres") as QuestCatalog
	var d: QuestDef = catalog.quest(QUEST)
	assert_object(d).is_not_null()
	assert_str(d.display_name).is_equal("Collateral")
	assert_array(Array(d.validate(SaveData.HERO_IDS))).is_empty()
	assert_object(d.start_conditions).is_null()
	assert_int(d.stages.size()).is_equal(STAGES.size())
	for i: int in STAGES.size():
		var s: QuestStageDef = d.stages[i]
		assert_int(s.objective).override_failure_message("stage %d" % i).is_equal(O.TALK)
		assert_str(String(s.target_id)).is_equal(String(STAGES[i][0]))
		assert_str(s.short_text).is_equal(STAGES[i][1])
		assert_int(s.reward_shards).is_equal(0)
		assert_str(String(s.recruit_hero)).is_empty()
		assert_int(s.reward_cores).is_equal(1 if i == Collateral.RETURN_STAGE else 0)
		assert_str(String(s.reward_stamp)).is_equal("collateral" if i == Collateral.WINDOW_STAGE else "")
	assert_array(Array(d.stages[0].give_items)).is_equal([&"edmunds_loaf"])
	assert_array(Array(d.stages[2].take_items)).is_equal([&"edmunds_loaf"])
	assert_array(Array(d.stages[2].set_flags)).is_equal([&"ivy_left_ward"])
	# The ids the people, the stamp book and camp share.
	assert_str(String(Collateral.QUEST)).is_equal(String(QUEST))
	assert_str(String(Collateral.STAMP)).is_equal(String(StampBook.COLLATERAL))
	assert_int(Collateral.STAGE_COUNT).is_equal(STAGES.size())
	var ivy: CampResidentDef = (load("res://src/data/camp_residents.tres") as CampResidentCatalog).get_def(&"ivy")
	assert_array(ivy.requires_quests_done).is_equal([QUEST])


func test_edmunds_first_talk_starts_it_and_hands_over_the_loaf() -> void:
	assert_int(_stage()).is_equal(-1)
	assert_int(_rules.notify(O.TALK, Collateral.EDMUND)).is_equal(1)
	assert_int(_stage()).is_equal(1)
	assert_array(_data.key_items).is_equal([&"edmunds_loaf"])
	assert_array(_paid).is_empty()
	assert_array(_data.stamps).is_empty()
	assert_array(Array(_rules.errand_lines())).contains(["Collateral: " + STAGES[1][1]])
	assert_array(Array(_rules.errand_lines())).contains(["Key items: Edmunds Loaf"])


func test_it_runs_stage_by_stage_and_later_talks_do_nothing_early() -> void:
	_run_to(1)
	for i: int in range(1, STAGES.size()):
		assert_int(_stage()).is_equal(i)
		assert_array(Array(_rules.errand_lines())).contains(["Collateral: " + STAGES[i][1]])
		for j: int in range(i + 1, STAGES.size()):
			if STAGES[j][0] != STAGES[i][0]:
				assert_int(_rules.notify(O.TALK, STAGES[j][0])).is_equal(0)
		# Edmund (stage 0's target) does nothing until the return.
		if i < Collateral.RETURN_STAGE:
			assert_int(_rules.notify(O.TALK, Collateral.EDMUND)).is_equal(0)
		# Ivy's stamp also issues the slip (the Appointment quest moves too).
		assert_int(_rules.notify(O.TALK, STAGES[i][0])).is_greater_equal(1)
		assert_int(_stage()).is_equal(i + 1)
	assert_bool(_rules.state.is_done(QUEST)).is_true()


func test_ivy_and_the_matron_do_not_start_it() -> void:
	for id: StringName in [Collateral.IVY, Collateral.MATRON, Collateral.LEDGER]:
		assert_int(_rules.notify(O.TALK, id)).is_equal(0)
	assert_int(_stage()).is_equal(-1)
	assert_array(_data.stamps).is_empty()


func test_ivys_scene_stamps_takes_the_loaf_and_sends_her_out() -> void:
	_run_to(2)
	assert_bool(Collateral.ivy_at_window(_data)).is_true()
	_rules.notify(O.TALK, Collateral.IVY)
	assert_int(_stage()).is_equal(3)
	assert_array(_data.stamps).is_equal([&"collateral"] as Array[StringName])
	assert_array(_stamped).is_equal([&"collateral"] as Array[StringName])
	assert_array(_data.key_items).not_contains([&"edmunds_loaf"])
	assert_bool(_data.flag(&"ivy_left_ward")).is_true()
	assert_bool(Collateral.ivy_at_window(_data)).is_false()
	assert_array(_paid).is_empty()
	# The first stamp issues the slip (Slice 3 veto 1): the Appointment quest
	# hands it over.
	assert_bool(_data.flag(StampBook.ISSUED_FLAG)).is_true()
	assert_array(_data.key_items).contains([StampBook.SLIP])


func test_a_full_slip_gets_no_stamp_and_the_quest_goes_on() -> void:
	for id: StringName in [&"debug_1", &"debug_2", &"debug_3"]:
		_rules.give_stamp(id)
	_stamped.clear()
	_run_to(2)
	_rules.notify(O.TALK, Collateral.IVY)
	assert_int(_stage()).is_equal(3)
	assert_array(_data.stamps).is_equal([&"debug_1", &"debug_2", &"debug_3"] as Array[StringName])
	assert_array(_stamped).is_empty()
	assert_bool(_data.flag(&"ivy_left_ward")).is_true()
	assert_array(_data.key_items).not_contains([&"edmunds_loaf"])
	_return(Collateral.TELL)
	assert_bool(_rules.state.is_done(QUEST)).is_true()
	assert_array(_paid).is_equal([[1, 0]])


func test_crumbs_stamp_counts_as_collaterals_so_it_never_stamps_twice() -> void:
	# Chunk 8 removed Crumb; a version 3 save made while he stood (chunks 0
	# to 7) can still hold his stamp under his own id.
	_data.stamps.append(&"notary_bakers_row")
	_stamped.clear()
	_run_to(2)
	_rules.notify(O.TALK, Collateral.IVY)
	assert_array(_data.stamps).is_equal([&"notary_bakers_row"] as Array[StringName])
	assert_array(_stamped).is_empty()
	assert_int(_stage()).is_equal(3)
	# And his id after Ivy's stamp is refused.
	var fresh := SaveData.new()
	_rules = _make(fresh)
	_data = fresh
	_run_to(3)
	assert_bool(_rules.give_stamp(&"notary_bakers_row")).is_false()
	assert_int(_rules.notify(O.TALK, &"notary_bakers_row")).is_equal(0)
	assert_array(fresh.stamps).is_equal([&"collateral"] as Array[StringName])


func test_the_core_comes_only_at_the_return_and_only_once() -> void:
	_run_to(3)
	assert_array(_paid).is_empty()
	var before: int = _data.wallet.cores
	_return(Collateral.TELL)
	assert_int(_data.wallet.cores).is_equal(before + 1)
	assert_array(_paid).is_equal([[1, 0]])
	assert_bool(_rules.state.is_done(QUEST)).is_true()
	for id: StringName in [Collateral.EDMUND, Collateral.IVY, Collateral.MATRON]:
		assert_int(_rules.notify(O.TALK, id)).is_equal(0)
	assert_bool(_rules.advance(QUEST)).is_false()
	assert_int(_data.wallet.cores).is_equal(before + 1)
	assert_array(_data.stamps).has_size(1)


func test_both_choices_pay_the_same_and_keep_one_choice_flag() -> void:
	var results: Dictionary = {}
	for option: StringName in Collateral.OPTIONS:
		_data = SaveData.new()
		_rules = _make(_data)
		_run_to(3)
		_return(option)
		assert_bool(_rules.state.is_done(QUEST)).is_true()
		assert_str(String(Collateral.choice(_data))).is_equal(String(option))
		var set: Array = []
		for o: StringName in Collateral.OPTIONS:
			if _data.flag(QuestRules.choice_flag(QUEST, o)):
				set.append(o)
		assert_array(set).is_equal([option])
		results[option] = [_data.wallet.cores, _data.wallet.shards, _data.stamps.duplicate(),
			_data.key_items.duplicate(), _paid.duplicate()]
	assert_array(results[Collateral.TELL]).is_equal(results[Collateral.DONT_TELL])
	assert_str(String(QuestRules.choice_flag(QUEST, Collateral.DONT_TELL))).is_equal("choice_collateral_dont_tell")


func test_the_quest_survives_a_save_at_every_stage_and_pays_once() -> void:
	for n: int in range(0, STAGES.size() + 1):
		_data = SaveData.new()
		_rules = _make(_data)
		_run_to(mini(n, STAGES.size()))
		var loaded: SaveData = SaveCodec.decode(SaveCodec.encode(_data)).data
		assert_object(SaveCodec.to_dict(loaded)).is_equal(SaveCodec.to_dict(_data))
		_data = loaded
		_rules = _make(loaded)
		assert_int(_stage()).override_failure_message("stage %d" % n).is_equal(n if n > 0 else -1)
		for i: int in range(n, STAGES.size()):
			if i == Collateral.RETURN_STAGE:
				_return(Collateral.DONT_TELL)
			else:
				_rules.notify(O.TALK, STAGES[i][0])
		assert_bool(_rules.state.is_done(QUEST)).is_true()
		assert_int(loaded.wallet.cores).override_failure_message("cores %d" % n).is_equal(1)
		assert_array(loaded.stamps).is_equal([&"collateral"] as Array[StringName])
		assert_array(loaded.key_items).not_contains([&"edmunds_loaf"])
		assert_bool(loaded.flag(&"ivy_left_ward")).is_true()
