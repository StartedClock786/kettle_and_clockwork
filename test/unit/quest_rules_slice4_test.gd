extends GdUnitTestSuite
## Slice 4 chunk 3 (plan section 3 rules 2 and 3): QuestRules with start
## conditions, HAVE_ALL and COUNT, counters and choice flags. A quest whose
## conditions do not hold never starts (by its objective or by dialogue's
## advance); HAVE_ALL completes in every order and at once when its items
## are already held; COUNT completes exactly at its target; rewards are
## still paid once; a choice is one flag and changes no reward.

const O := QuestStageDef.Objective
const H := preload("res://test/unit/quest_rules_test.gd")


static func _locked(id: StringName, flag: StringName) -> QuestDef:
	var q: QuestDef = H.quest(id, [H.stage(O.TALK, &"giver"), H.stage(O.TALK, &"giver", "Back.")])
	q.start_conditions = QuestStartConditions.new()
	q.start_conditions.flags = [flag]
	q.stages[1].reward_cores = 1
	return q


static func _have_all(items: Array[StringName]) -> QuestDef:
	var s := QuestStageDef.new()
	s.objective = O.HAVE_ALL
	s.target_items = items
	s.short_text = "Find them all."
	var last: QuestStageDef = H.stage(O.TALK, &"giver", "Back.")
	last.reward_cores = 1
	return H.quest(&"hunt", [H.stage(O.TALK, &"giver"), s, last])


static func _count(target: int) -> QuestDef:
	var s := QuestStageDef.new()
	s.objective = O.COUNT
	s.target_id = &"lamps_lit"
	s.target_count = target
	s.short_text = "Light the lamps."
	s.reward_cores = 2
	return H.quest(&"lamps", [H.stage(O.TALK, &"giver"), s, H.stage(O.TALK, &"giver", "Back.")])


# --- start conditions ---

func test_a_locked_quest_does_not_start_on_its_objective() -> void:
	var r := QuestRules.new(SaveData.new(), [_locked(&"q", &"open")])
	assert_int(r.notify(O.TALK, &"giver")).is_equal(0)
	assert_bool(r.state.is_started(&"q")).is_false()
	assert_bool(r.can_start(&"q")).is_false()


func test_a_locked_quest_does_not_start_through_dialogue() -> void:
	var r := QuestRules.new(SaveData.new(), [_locked(&"q", &"open")])
	assert_bool(r.advance(&"q")).is_false()
	assert_bool(r.state.is_started(&"q")).is_false()


func test_it_starts_once_its_conditions_hold() -> void:
	var data := SaveData.new()
	var r := QuestRules.new(data, [_locked(&"q", &"open")])
	data.set_flag(&"open", true)
	assert_bool(r.can_start(&"q")).is_true()
	assert_int(r.notify(O.TALK, &"giver")).is_equal(1)
	assert_int(r.state.stage(&"q")).is_equal(1)


func test_a_started_quest_keeps_running_if_a_condition_stops_holding() -> void:
	var data := SaveData.new()
	data.set_flag(&"open", true)
	var r := QuestRules.new(data, [_locked(&"q", &"open")])
	r.notify(O.TALK, &"giver")
	data.set_flag(&"open", false)
	assert_bool(r.can_start(&"q")).is_true()
	assert_int(r.notify(O.TALK, &"giver")).is_equal(1)
	assert_bool(r.state.is_done(&"q")).is_true()
	assert_int(data.wallet.cores).is_equal(1)


func test_a_stand_in_hero_opens_a_hero_locked_quest() -> void:
	var q: QuestDef = _locked(&"q", &"x")
	q.start_conditions.flags = []
	q.start_conditions.heroes = [&"duelist"]
	var data := SaveData.new()
	var r := QuestRules.new(data, [q])
	assert_bool(r.can_start(&"q")).is_false()
	data.set_flag(QuestGate.standin_flag(&"duelist"), true)
	assert_bool(r.can_start(&"q")).is_true()
	assert_bool(r.advance(&"q")).is_true()


func test_the_errands_page_does_not_list_a_locked_quest() -> void:
	var r := QuestRules.new(SaveData.new(), [_locked(&"q", &"open")])
	r.notify(O.TALK, &"giver")
	assert_array(r.errand_lines()).is_equal([QuestRules.NO_ERRANDS])


func test_a_flag_that_opens_a_quest_and_is_its_first_objective_starts_it() -> void:
	var q: QuestDef = H.quest(&"q", [H.stage(O.FLAG, &"asked"), H.stage(O.TALK, &"giver")])
	q.start_conditions = QuestStartConditions.new()
	q.start_conditions.flags = [&"asked"]
	var data := SaveData.new()
	var r := QuestRules.new(data, [q])
	data.set_flag(&"asked", true)
	assert_int(r.notify(O.FLAG, &"asked")).is_equal(1)
	assert_int(r.state.stage(&"q")).is_equal(1)


# --- HAVE_ALL ---

@warning_ignore("unused_parameter")
func test_have_all_completes_in_every_order(order: Array, test_parameters := [
		[["a", "b", "c"]], [["a", "c", "b"]], [["b", "a", "c"]],
		[["b", "c", "a"]], [["c", "a", "b"]], [["c", "b", "a"]]]) -> void:
	var data := SaveData.new()
	var r := QuestRules.new(data, [_have_all([&"a", &"b", &"c"])])
	r.notify(O.TALK, &"giver")
	for i: int in order.size():
		var item := StringName(order[i])
		data.key_items.append(item)
		var n: int = r.notify(O.COLLECT, item)
		assert_int(n).is_equal(1 if i == order.size() - 1 else 0)
	assert_int(r.state.stage(&"hunt")).is_equal(2)


func test_have_all_ignores_items_it_does_not_list() -> void:
	var data := SaveData.new()
	var r := QuestRules.new(data, [_have_all([&"a", &"b"])])
	r.notify(O.TALK, &"giver")
	data.key_items.append_array([&"a", &"z"])
	assert_int(r.notify(O.COLLECT, &"z")).is_equal(0)
	assert_int(r.state.stage(&"hunt")).is_equal(1)


func test_have_all_completes_at_once_when_everything_is_already_held() -> void:
	var data := SaveData.new()
	data.key_items.append_array([&"a", &"b"])
	var r := QuestRules.new(data, [_have_all([&"a", &"b"])])
	assert_int(r.notify(O.TALK, &"giver")).is_equal(2)
	assert_int(r.state.stage(&"hunt")).is_equal(2)


func test_have_all_counts_items_given_by_a_stage() -> void:
	var first: QuestStageDef = H.stage(O.TALK, &"giver")
	first.give_items = [&"a", &"b"]
	var q: QuestDef = _have_all([&"a", &"b"])
	q.stages[0] = first
	var data := SaveData.new()
	var r := QuestRules.new(data, [q])
	assert_int(r.notify(O.TALK, &"giver")).is_equal(2)


# --- COUNT ---

func test_count_completes_exactly_at_its_target() -> void:
	var data := SaveData.new()
	var r := QuestRules.new(data, [_count(3)])
	r.notify(O.TALK, &"giver")
	assert_int(r.add_count(&"lamps_lit")).is_equal(1)
	assert_int(r.add_count(&"lamps_lit")).is_equal(2)
	assert_int(r.state.stage(&"lamps")).is_equal(1)
	assert_int(data.wallet.cores).is_equal(0)
	assert_int(r.add_count(&"lamps_lit")).is_equal(3)
	assert_int(r.state.stage(&"lamps")).is_equal(2)
	assert_int(data.wallet.cores).is_equal(2)


func test_counting_past_the_target_pays_once() -> void:
	var data := SaveData.new()
	var r := QuestRules.new(data, [_count(1)])
	r.notify(O.TALK, &"giver")
	r.add_count(&"lamps_lit")
	r.add_count(&"lamps_lit")
	r.add_count(&"lamps_lit", 5)
	assert_int(data.wallet.cores).is_equal(2)
	assert_int(data.counter(&"lamps_lit")).is_equal(7)


## Slice 4 chunk 7: a counter that can go back down (the Stamp Card's boxes
## after a rejection) completes only when it is set to the target.
func test_set_count_goes_up_and_down_and_completes_only_at_its_target() -> void:
	var data := SaveData.new()
	var r := QuestRules.new(data, [_count(3)])
	r.notify(O.TALK, &"giver")
	assert_int(r.set_count(&"lamps_lit", 2)).is_equal(2)
	assert_int(r.set_count(&"lamps_lit", 0)).is_equal(0)
	assert_int(r.set_count(&"lamps_lit", -4)).is_equal(0)
	assert_int(r.state.stage(&"lamps")).is_equal(1)
	assert_int(r.set_count(&"lamps_lit", 3)).is_equal(3)
	assert_int(r.state.stage(&"lamps")).is_equal(2)
	assert_int(data.wallet.cores).is_equal(2)
	r.set_count(&"lamps_lit", 0)
	r.set_count(&"lamps_lit", 3)
	assert_int(data.wallet.cores).is_equal(2)
	assert_int(r.set_count(&"", 5)).is_equal(0)


func test_a_counter_already_at_its_target_completes_the_stage_at_once() -> void:
	var data := SaveData.new()
	data.set_counter(&"lamps_lit", 8)
	var r := QuestRules.new(data, [_count(8)])
	assert_int(r.notify(O.TALK, &"giver")).is_equal(2)


func test_counters_are_saved_and_survive_a_reload() -> void:
	var data := SaveData.new()
	var r := QuestRules.new(data, [_count(3)])
	r.notify(O.TALK, &"giver")
	r.add_count(&"lamps_lit", 2)
	var back: SaveData = SaveCodec.decode(SaveCodec.encode(data)).data
	var r2 := QuestRules.new(back, [_count(3)])
	assert_int(back.counter(&"lamps_lit")).is_equal(2)
	r2.add_count(&"lamps_lit")
	assert_int(r2.state.stage(&"lamps")).is_equal(2)
	assert_int(back.wallet.cores).is_equal(2)


func test_another_counter_completes_nothing() -> void:
	var r := QuestRules.new(SaveData.new(), [_count(1)])
	r.notify(O.TALK, &"giver")
	r.add_count(&"windows_stamped")
	assert_int(r.state.stage(&"lamps")).is_equal(1)


# --- choices ---

func test_the_choice_flag_name() -> void:
	assert_str(String(QuestRules.choice_flag(&"quest_death_and_taxes", &"intern"))) \
		.is_equal("choice_death_and_taxes_intern")
	assert_str(String(QuestRules.choice_flag(&"collateral", &"tell"))) \
		.is_equal("choice_collateral_tell")


func test_the_saved_choice_is_read_back() -> void:
	var data := SaveData.new()
	var r := QuestRules.new(data, [])
	var options: Array[StringName] = [&"scrap", &"intern"]
	assert_str(String(r.choice(&"quest_death_and_taxes", options))).is_equal("")
	data.set_flag(QuestRules.choice_flag(&"quest_death_and_taxes", &"intern"), true)
	assert_str(String(r.choice(&"quest_death_and_taxes", options))).is_equal("intern")
