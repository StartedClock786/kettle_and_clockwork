extends GdUnitTestSuite
## Slice 3 chunk 0: QuestDef holds a quest's stages as data and reports what
## is wrong with it. QuestState and QuestRules come in chunk 8.

const HEROES: Array[StringName] = [&"brute", &"gunslinger", &"vampire"]
const O := QuestStageDef.Objective


func _stage(objective: QuestStageDef.Objective, target: StringName, text: String) -> QuestStageDef:
	var s := QuestStageDef.new()
	s.objective = objective
	s.target_id = target
	s.short_text = text
	return s


## The stand-in Vampire rescue from section 4.8, built in code.
func _rescue() -> QuestDef:
	var q := QuestDef.new()
	q.quest_id = &"quest_vampire_rescue"
	q.display_name = "Cell Block G"
	q.stages.append(_stage(O.TALK, &"vampire_cell", "Find out who is in Cell Block G."))
	q.stages.append(_stage(O.CLEAR, &"cell_guardroom", "Clear the garlic keepers."))
	q.stages.append(_stage(O.COLLECT, &"cell_key", "Get the cell key from the Warden."))
	var free := _stage(O.TALK, &"vampire_cell", "Free the Vampire.")
	free.take_items.append(&"cell_key")
	free.recruit_hero = &"vampire"
	free.set_flags.append(&"hero_vampire_recruited")
	q.stages.append(free)
	return q


func test_the_stand_in_rescue_is_valid() -> void:
	assert_array(Array(_rescue().validate(HEROES))).is_empty()


func test_every_objective_type_exists() -> void:
	assert_array(QuestStageDef.Objective.keys()).contains_exactly(
			["TALK", "REACH", "CLEAR", "COLLECT", "DEFEAT", "FLAG", "HAVE_ALL", "COUNT"])


func test_a_new_stage_pays_nothing() -> void:
	var s := QuestStageDef.new()
	assert_int(s.reward_cores).is_equal(0)
	assert_int(s.reward_shards).is_equal(0)
	assert_str(String(s.reward_stamp)).is_empty()
	assert_str(String(s.recruit_hero)).is_empty()
	assert_array(s.give_items).is_empty()


func test_reports_an_empty_id_name_or_stage_list() -> void:
	var q := QuestDef.new()
	var problems: PackedStringArray = q.validate()
	assert_int(problems.size()).is_equal(3)


func test_reports_a_stage_without_target_or_text() -> void:
	var q := _rescue()
	q.stages[1].target_id = &""
	q.stages[2].short_text = " "
	var problems: PackedStringArray = q.validate(HEROES)
	assert_int(problems.size()).is_equal(2)
	assert_str(problems[0]).contains("stage 1").contains("CLEAR")
	assert_str(problems[1]).contains("stage 2")


func test_reports_a_negative_reward_and_an_unknown_recruit() -> void:
	var q := _rescue()
	q.stages[0].reward_cores = -1
	q.stages[3].recruit_hero = &"minotaur"
	var problems: PackedStringArray = q.validate(HEROES)
	assert_int(problems.size()).is_equal(2)
	assert_str(problems[1]).contains("minotaur")


func test_reports_taking_an_item_the_quest_never_hands_out() -> void:
	var q := _rescue()
	q.stages[2].target_id = &"warden_hat"
	var problems: PackedStringArray = q.validate(HEROES)
	assert_int(problems.size()).is_equal(1)
	assert_str(problems[0]).contains("cell_key")


func test_an_item_given_earlier_may_be_taken_later_but_only_once() -> void:
	var q := QuestDef.new()
	q.quest_id = &"q"
	q.display_name = "Q"
	var give := _stage(O.TALK, &"a", "Get the slip.")
	give.give_items.append(&"appointment_slip")
	var take := _stage(O.TALK, &"b", "Hand it in.")
	take.take_items.append(&"appointment_slip")
	q.stages.append_array([give, take])
	assert_array(Array(q.validate())).is_empty()
	var again := _stage(O.TALK, &"c", "Hand it in twice.")
	again.take_items.append(&"appointment_slip")
	q.stages.append(again)
	assert_int(q.validate().size()).is_equal(1)
