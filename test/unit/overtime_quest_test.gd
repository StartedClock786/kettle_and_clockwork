extends GdUnitTestSuite
## Slice 4 chunk 15 (plan section 4.8 quest 10, section 3 rules 2 and 3,
## chunk 15 tests): *Overtime* from the real catalog, run through
## QuestRules. Locked until the Engineer (the F1 stand-in or the roster)
## and the boss; Pettibone starts it; the hatch opens the bell train; the
## three repairs in any order (once each, only during their stage) complete
## the COUNT; the return pays 1 Core whatever the chime; the bells take
## over once the repairs are done; the quest survives a save at every stage.

const O := QuestStageDef.Objective
const QUEST: StringName = &"quest_overtime"
## The plan's stages: objective, target, Errands line.
const STAGES: Array = [
	[O.TALK, &"pettibone", "Crier Pettibone has called the hours on the Grand Stair since the Tally's bells stopped. He has almost no voice left."],
	[O.TALK, &"tally_hatch", "The bell train runs behind the gears. Open the hatch in the Great Tally Works (the Keep)."],
	[O.COUNT, &"bell_repairs", "Repair the bell train: the Drive Wheel, the Escapement and the Hammer Line. Mind the Sentries."],
	[O.TALK, &"pettibone", "The bells are mended. Tell Pettibone on the Grand Stair, and pick the chime."],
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


func _standin() -> void:
	_data.set_flag(QuestGate.standin_flag(&"engineer"), true)


func _boss() -> void:
	_data.set_flag(QuestGate.BOSS_FLAG, true)


## Pettibone's first talk with the Engineer (stand-in) and the boss beaten.
func _start() -> void:
	_standin()
	_boss()
	_rules.notify(O.TALK, Overtime.PETTIBONE)
	assert_int(_stage()).is_equal(Overtime.HATCH_STAGE)


func _to_repairs() -> void:
	_start()
	_rules.notify(O.TALK, Overtime.HATCH)
	assert_int(_stage()).is_equal(Overtime.REPAIRS_STAGE)


func _repair_all() -> void:
	for i: int in Overtime.REPAIR_COUNT:
		assert_bool(Overtime.repair(_rules, i)).is_true()


func test_the_catalog_has_the_quest_as_the_plan_lists_it() -> void:
	var d: QuestDef = _rules.def(QUEST)
	assert_object(d).is_not_null()
	assert_str(d.display_name).is_equal("Overtime")
	assert_int(d.stages.size()).is_equal(STAGES.size())
	assert_int(Overtime.STAGE_COUNT).is_equal(STAGES.size())
	for i: int in STAGES.size():
		var s: QuestStageDef = d.stages[i]
		assert_int(s.objective).is_equal(STAGES[i][0])
		assert_str(String(s.target_id)).is_equal(String(STAGES[i][1]))
		assert_str(s.short_text).is_equal(STAGES[i][2])
		assert_int(s.reward_shards).is_equal(0)
		assert_str(String(s.reward_stamp)).is_empty()
		assert_array(s.give_items).is_empty()
		assert_array(s.take_items).is_empty()
		assert_int(s.reward_cores).is_equal(1 if i == Overtime.RETURN_STAGE else 0)
	assert_int(d.stages[Overtime.REPAIRS_STAGE].target_count).is_equal(3)
	assert_array(d.start_conditions.heroes).is_equal([&"engineer"])
	assert_bool(d.start_conditions.boss_defeated).is_true()
	assert_int(d.start_conditions.phase).is_equal(QuestStartConditions.PhaseRule.ANY)
	assert_array(d.start_conditions.flags).is_empty()
	assert_array(d.validate()).is_empty()


func test_it_needs_the_engineer_and_the_boss() -> void:
	# Neither.
	_rules.notify(O.TALK, Overtime.PETTIBONE)
	assert_int(_stage()).is_equal(-1)
	assert_bool(_rules.can_start(QUEST)).is_false()
	# The boss without the Engineer.
	_boss()
	_rules.notify(O.TALK, Overtime.PETTIBONE)
	assert_int(_stage()).is_equal(-1)
	assert_bool(_rules.can_start(QUEST)).is_false()
	# The Engineer without the boss.
	_data.set_flag(QuestGate.BOSS_FLAG, false)
	_standin()
	assert_bool(_rules.can_start(QUEST)).is_false()
	_rules.notify(O.TALK, Overtime.PETTIBONE)
	assert_int(_stage()).is_equal(-1)
	# Both: it starts, by day or by night.
	_boss()
	_data.time_phase = DayPhase.NIGHT
	assert_bool(_rules.can_start(QUEST)).is_true()
	_rules.notify(O.TALK, Overtime.PETTIBONE)
	assert_int(_stage()).is_equal(Overtime.HATCH_STAGE)


func test_a_real_engineer_in_the_roster_opens_it_too() -> void:
	_boss()
	_data.roster.append(&"engineer")
	assert_bool(_rules.can_start(QUEST)).is_true()


func test_the_hatch_counts_only_at_its_stage() -> void:
	_standin()
	_boss()
	_rules.notify(O.TALK, Overtime.HATCH)
	assert_int(_stage()).is_equal(-1)
	assert_bool(Overtime.hatch_open(_data)).is_false()
	_rules.notify(O.TALK, Overtime.PETTIBONE)
	assert_bool(Overtime.hatch_open(_data)).is_false()
	_rules.notify(O.TALK, Overtime.HATCH)
	assert_int(_stage()).is_equal(Overtime.REPAIRS_STAGE)
	assert_bool(Overtime.hatch_open(_data)).is_true()
	assert_bool(Overtime.bells_ringing(_data)).is_false()


func test_a_repair_counts_only_while_the_repairs_stage_runs() -> void:
	assert_bool(Overtime.repair(_rules, Overtime.DRIVE_WHEEL)).is_false()
	_start()
	assert_bool(Overtime.repair(_rules, Overtime.DRIVE_WHEEL)).is_false()
	assert_int(_data.counter(Overtime.REPAIRS)).is_equal(0)
	assert_int(_data.counter(Overtime.REPAIR_MASK)).is_equal(0)
	_rules.notify(O.TALK, Overtime.HATCH)
	assert_bool(Overtime.repair(_rules, Overtime.DRIVE_WHEEL)).is_true()
	assert_int(_data.counter(Overtime.REPAIRS)).is_equal(1)
	assert_bool(Overtime.is_repaired(_data, Overtime.DRIVE_WHEEL)).is_true()
	assert_bool(Overtime.is_repaired(_data, Overtime.ESCAPEMENT)).is_false()


func test_each_repair_counts_once() -> void:
	_to_repairs()
	assert_bool(Overtime.repair(_rules, Overtime.ESCAPEMENT)).is_true()
	assert_bool(Overtime.repair(_rules, Overtime.ESCAPEMENT)).is_false()
	assert_int(_data.counter(Overtime.REPAIRS)).is_equal(1)
	assert_int(_stage()).is_equal(Overtime.REPAIRS_STAGE)


func test_out_of_range_repairs_do_nothing() -> void:
	_to_repairs()
	assert_bool(Overtime.repair(_rules, -1)).is_false()
	assert_bool(Overtime.repair(_rules, 3)).is_false()
	assert_bool(Overtime.repair(null, 0)).is_false()
	assert_bool(Overtime.is_repaired(_data, 3)).is_false()
	assert_int(_data.counter(Overtime.REPAIRS)).is_equal(0)


@warning_ignore("unused_parameter")
func test_the_three_repairs_in_any_order_complete_the_stage(order: Array, test_parameters := [
		[[0, 1, 2]], [[0, 2, 1]], [[1, 0, 2]], [[1, 2, 0]], [[2, 0, 1]], [[2, 1, 0]]]) -> void:
	_to_repairs()
	for k: int in order.size():
		assert_int(_stage()).is_equal(Overtime.REPAIRS_STAGE)
		assert_bool(Overtime.bells_ringing(_data)).is_false()
		assert_bool(Overtime.repair(_rules, int(order[k]))).is_true()
		assert_int(_data.counter(Overtime.REPAIRS)).is_equal(k + 1)
	assert_int(_stage()).is_equal(Overtime.RETURN_STAGE)
	assert_bool(Overtime.bells_ringing(_data)).is_true()
	assert_int(_data.counter(Overtime.REPAIR_MASK)).is_equal(7)
	for i: int in Overtime.REPAIR_COUNT:
		assert_bool(Overtime.is_repaired(_data, i)).is_true()
	# Nothing more counts once the stage is over.
	assert_bool(Overtime.repair(_rules, 0)).is_false()
	assert_array(_paid).is_empty()


@warning_ignore("unused_parameter")
func test_the_return_pays_one_core_whatever_the_chime(chime: String, test_parameters := [
		["citadel"], ["kettle"], [""]]) -> void:
	_to_repairs()
	_repair_all()
	if chime != "":
		_data.set_flag(QuestRules.choice_flag(QUEST, StringName(chime)), true)
	_rules.notify(O.TALK, Overtime.PETTIBONE)
	assert_bool(_rules.state.is_done(QUEST)).is_true()
	assert_array(_paid).is_equal([[1, 0]])
	assert_str(String(Overtime.chime(_data))).is_equal(chime)
	# Paid once.
	_rules.notify(O.TALK, Overtime.PETTIBONE)
	assert_array(_paid).is_equal([[1, 0]])
	assert_bool(Overtime.bells_ringing(_data)).is_true()
	assert_bool(Overtime.hatch_open(_data)).is_true()


func test_the_choice_flags_follow_the_plan() -> void:
	assert_str(String(QuestRules.choice_flag(QUEST, Overtime.CITADEL_CHIME))).is_equal("choice_overtime_citadel")
	assert_str(String(QuestRules.choice_flag(QUEST, Overtime.KETTLE_TUNE))).is_equal("choice_overtime_kettle")


func test_the_bells_take_over_from_pettibone_when_it_is_done() -> void:
	_to_repairs()
	_repair_all()
	assert_int(ResidentRules.phase_caller(_data)).is_equal(ResidentRules.Caller.CRIER)
	assert_bool(ResidentRules.crier_asleep(_data)).is_false()
	_rules.notify(O.TALK, Overtime.PETTIBONE)
	assert_int(ResidentRules.phase_caller(_data)).is_equal(ResidentRules.Caller.BELLS)
	assert_bool(ResidentRules.crier_asleep(_data)).is_true()


func test_the_bell_hammer_comes_to_camp_once_it_is_done() -> void:
	var catalog: CampResidentCatalog = Tuning.camp_residents
	_to_repairs()
	_repair_all()
	for phase: StringName in [DayPhase.DAY, DayPhase.NIGHT]:
		assert_bool(ResidentRules.present_ids(catalog, _data, phase).has(&"bell_hammer")).is_false()
	_rules.notify(O.TALK, Overtime.PETTIBONE)
	for phase: StringName in [DayPhase.DAY, DayPhase.NIGHT]:
		assert_bool(ResidentRules.present_ids(catalog, _data, phase).has(&"bell_hammer")).is_true()


func test_pettibone_runs_the_quest_lines_only_while_they_apply() -> void:
	# Before: only when it may start.
	assert_bool(Overtime.pettibone_runs_quest(_data, false)).is_false()
	assert_bool(Overtime.pettibone_runs_quest(_data, true)).is_true()
	_start()
	assert_bool(Overtime.pettibone_runs_quest(_data, false)).is_true()
	_rules.notify(O.TALK, Overtime.HATCH)
	_repair_all()
	assert_bool(Overtime.pettibone_runs_quest(_data, false)).is_true()
	_rules.notify(O.TALK, Overtime.PETTIBONE)
	# Done: he snores (his own dialogue).
	assert_bool(Overtime.pettibone_runs_quest(_data, true)).is_false()
	assert_bool(Overtime.pettibone_runs_quest(null, false)).is_false()


func test_the_quest_survives_a_save_at_every_stage() -> void:
	_standin()
	_boss()
	var steps: Array[Callable] = [
		func() -> void: _rules.notify(O.TALK, Overtime.PETTIBONE),
		func() -> void: _rules.notify(O.TALK, Overtime.HATCH),
		func() -> void: Overtime.repair(_rules, Overtime.HAMMER_LINE),
		func() -> void: Overtime.repair(_rules, Overtime.DRIVE_WHEEL),
		func() -> void: Overtime.repair(_rules, Overtime.ESCAPEMENT),
		func() -> void:
			_data.set_flag(QuestRules.choice_flag(QUEST, Overtime.KETTLE_TUNE), true)
			_rules.notify(O.TALK, Overtime.PETTIBONE),
	]
	for step: Callable in steps:
		step.call()
		var copy: SaveData = SaveCodec.from_dict(SaveCodec.to_dict(_data))
		assert_int(QuestState.new(copy.quests).stage(QUEST)).is_equal(_stage())
		assert_bool(QuestState.new(copy.quests).is_done(QUEST)).is_equal(_rules.state.is_done(QUEST))
		assert_int(copy.counter(Overtime.REPAIRS)).is_equal(_data.counter(Overtime.REPAIRS))
		assert_int(Overtime.mask(copy)).is_equal(Overtime.mask(_data))
		assert_bool(Overtime.hatch_open(copy)).is_equal(Overtime.hatch_open(_data))
		assert_bool(Overtime.bells_ringing(copy)).is_equal(Overtime.bells_ringing(_data))
	assert_str(String(Overtime.chime(_data))).is_equal("kettle")
