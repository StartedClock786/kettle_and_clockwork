extends GdUnitTestSuite
## Slice 4 chunk 9 (plan section 4.8 quest 4, section 2 "Choices", section 3
## rules 2 and 3): *Kill #34* from the real catalog, run through QuestRules.
## It cannot start before Tobin is tagged (and only at night, when Nell
## waits); six TALK stages in order with their Errands lines, under the
## title "Kill #N"; the Core comes from the Quartermaster, once, whichever
## choice; the ending's reading for the world (Nell, Mara Ashe, the pail);
## the quest survives a save at every stage.

const O := QuestStageDef.Objective
const QUEST: StringName = &"quest_kill_34"
## The plan's stages: target, Errands line.
const STAGES: Array = [
	[&"nell", "A girl with a lunch pail waits at the barracks gate every evening."],
	[&"barracks_roster", "Nell's father, Tobin Ashe, hasn't come home. Check the roster in the Barracks."],
	[&"infirmary_orderly", "The roster says \"Status: pending\". Ask the orderly at the Infirmary, Garrison Steps."],
	[&"lost_found_helmet", "He isn't at the Infirmary. Look through the Lost & Found, Garrison Steps."],
	[&"quartermaster", "Take the helmet to the Quartermaster, Garrison Steps."],
	[&"nell", "Go back to Nell at the barracks gate. She waits in the evening."],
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


## Tobin tagged at [param kill] by [param hero], and night.
func _tag(kill: int = 37, hero: StringName = &"gunslinger") -> void:
	MilitiaLog.record(_data.region(&"citadel"), kill, hero)
	_data.time_phase = SaveData.PHASE_NIGHT


## Talks the quest up to (not including) stage index [param n].
func _run_to(n: int) -> void:
	for i: int in n:
		_rules.notify(O.TALK, STAGES[i][0])
	assert_int(_stage()).is_equal(n if n > 0 else -1)


## The return as dialogue does it: the choice flag, then the talk.
func _return(option: StringName) -> void:
	var ctx := DialogueContext.make("brute", _data)
	ctx.choose(String(QUEST), String(option), ["truth", "lie"])
	_rules.notify(O.TALK, Kill34.NELL)


func test_the_catalog_has_the_quest_as_the_plan_lists_it() -> void:
	var catalog: QuestCatalog = load("res://src/data/quest_catalog.tres") as QuestCatalog
	var d: QuestDef = catalog.quest(QUEST)
	assert_object(d).is_not_null()
	assert_str(d.display_name).is_equal("Kill #34")
	assert_array(Array(d.validate(SaveData.HERO_IDS))).is_empty()
	assert_object(d.start_conditions).is_not_null()
	assert_str(String(d.start_conditions.kill_rule)).is_equal("tobin_tagged")
	assert_int(d.start_conditions.phase).is_equal(QuestStartConditions.PhaseRule.NIGHT)
	assert_int(d.stages.size()).is_equal(STAGES.size())
	for i: int in STAGES.size():
		var s: QuestStageDef = d.stages[i]
		assert_int(s.objective).override_failure_message("stage %d" % i).is_equal(O.TALK)
		assert_str(String(s.target_id)).is_equal(String(STAGES[i][0]))
		assert_str(s.short_text).is_equal(STAGES[i][1])
		assert_int(s.reward_shards).is_equal(0)
		assert_str(String(s.reward_stamp)).is_empty()
		assert_str(String(s.recruit_hero)).is_empty()
		assert_int(s.reward_cores).is_equal(1 if i == Kill34.ENVELOPE_STAGE else 0)
	# The ids the people, the militia log and camp share.
	assert_str(String(Kill34.QUEST)).is_equal(String(QUEST))
	assert_str(String(MilitiaLog.QUEST)).is_equal(String(QUEST))
	assert_int(Kill34.STAGE_COUNT).is_equal(STAGES.size())
	var r: CampResidentDef = (load("res://src/data/camp_residents.tres") as CampResidentCatalog).get_def(&"hero_34")
	assert_array(r.requires_quests_done).is_equal([QUEST])


func test_it_cannot_start_before_tobin_is_tagged() -> void:
	_data.time_phase = SaveData.PHASE_NIGHT
	assert_bool(_rules.can_start(QUEST)).is_false()
	assert_int(_rules.notify(O.TALK, Kill34.NELL)).is_equal(0)
	assert_int(_stage()).is_equal(-1)
	assert_bool(DialogueContext.make("brute", _data).can_start(String(QUEST))).is_false()


func test_it_cannot_start_by_day() -> void:
	_tag()
	_data.time_phase = SaveData.PHASE_DAY
	assert_bool(_rules.can_start(QUEST)).is_false()
	_data.time_phase = SaveData.PHASE_NIGHT
	assert_bool(_rules.can_start(QUEST)).is_true()


func test_nells_first_talk_after_tobin_starts_it() -> void:
	_tag()
	assert_int(_rules.notify(O.TALK, Kill34.NELL)).is_equal(1)
	assert_int(_stage()).is_equal(1)
	assert_array(_paid).is_empty()
	assert_array(_data.key_items).is_empty()


func test_the_title_shows_tobins_number() -> void:
	_tag(41, &"brute")
	_run_to(1)
	assert_str(_rules.title(QUEST)).is_equal("Kill #41")
	assert_array(Array(_rules.errand_lines())).contains(["Kill #41: " + STAGES[1][1]])
	# Other quests keep their data's name.
	assert_str(_rules.title(&"quest_collateral")).is_equal("Collateral")


func test_it_runs_stage_by_stage_and_later_talks_do_nothing_early() -> void:
	_tag()
	_run_to(1)
	for i: int in range(1, STAGES.size()):
		assert_int(_stage()).is_equal(i)
		assert_array(Array(_rules.errand_lines())).contains(["Kill #37: " + STAGES[i][1]])
		for j: int in range(i + 1, STAGES.size()):
			if STAGES[j][0] != STAGES[i][0]:
				assert_int(_rules.notify(O.TALK, STAGES[j][0])).is_equal(0)
		if i < Kill34.RETURN_STAGE:
			assert_int(_rules.notify(O.TALK, Kill34.NELL)).is_equal(0)
		assert_int(_rules.notify(O.TALK, STAGES[i][0])).is_equal(1)
		assert_int(_stage()).is_equal(i + 1)
	assert_bool(_rules.state.is_done(QUEST)).is_true()


func test_the_clues_do_not_start_it() -> void:
	_tag()
	for id: StringName in [Kill34.ROSTER, Kill34.ORDERLY, Kill34.HELMET, Kill34.QUARTERMASTER]:
		assert_int(_rules.notify(O.TALK, id)).is_equal(0)
	assert_int(_stage()).is_equal(-1)


func test_the_envelope_pays_one_core_at_the_quartermaster() -> void:
	_tag()
	_run_to(Kill34.ENVELOPE_STAGE)
	assert_array(_paid).is_empty()
	_rules.notify(O.TALK, Kill34.QUARTERMASTER)
	assert_array(_paid).is_equal([[1, 0]])
	assert_int(_data.wallet.cores).is_equal(1)
	# Talking to him again pays nothing.
	assert_int(_rules.notify(O.TALK, Kill34.QUARTERMASTER)).is_equal(0)
	assert_int(_data.wallet.cores).is_equal(1)


func test_both_choices_pay_the_same_and_end_it() -> void:
	for option: StringName in Kill34.OPTIONS:
		_data = SaveData.new()
		_rules = _make(_data)
		_tag()
		_run_to(Kill34.RETURN_STAGE)
		_return(option)
		assert_bool(_rules.state.is_done(QUEST)).override_failure_message(String(option)).is_true()
		assert_array(_paid).is_equal([[1, 0]])
		assert_int(_data.wallet.cores).is_equal(1)
		assert_str(String(Kill34.choice(_data))).is_equal(String(option))
		assert_bool(_data.flag(QuestRules.choice_flag(QUEST, option))).is_true()
		var other: StringName = Kill34.LIE if option == Kill34.TRUTH else Kill34.TRUTH
		assert_bool(_data.flag(QuestRules.choice_flag(QUEST, other))).is_false()
		assert_array(_data.stamps).is_empty()
		assert_array(_data.key_items).is_empty()


func test_the_choice_flags_are_named_as_the_plan_says() -> void:
	assert_str(String(QuestRules.choice_flag(QUEST, Kill34.TRUTH))).is_equal("choice_kill_34_truth")
	assert_str(String(QuestRules.choice_flag(QUEST, Kill34.LIE))).is_equal("choice_kill_34_lie")


func test_nell_waits_by_night_until_the_end() -> void:
	assert_bool(Kill34.nell_shows(_data, DayPhase.NIGHT)).is_true()
	assert_bool(Kill34.nell_shows(_data, DayPhase.DAY)).is_false()
	assert_int(Kill34.nell_show(_data)).is_equal(DayPhase.Show.NIGHT)
	_tag()
	_run_to(Kill34.RETURN_STAGE)
	assert_bool(Kill34.nell_shows(_data, DayPhase.NIGHT)).is_true()
	assert_bool(Kill34.nell_shows(_data, DayPhase.DAY)).is_false()
	assert_bool(Kill34.mara_enlisted(_data)).is_false()


func test_the_truth_sends_nell_home_and_mara_enlists() -> void:
	_tag()
	_run_to(Kill34.RETURN_STAGE)
	_return(Kill34.TRUTH)
	assert_bool(Kill34.mara_enlisted(_data)).is_true()
	assert_bool(Kill34.nell_shows(_data, DayPhase.NIGHT)).is_false()
	assert_bool(Kill34.nell_shows(_data, DayPhase.DAY)).is_false()
	assert_bool(Kill34.pail_rusty(_data)).is_false()


func test_a_lie_keeps_nell_in_both_phases_and_the_pail_rusts_once_the_bridge_is_down() -> void:
	_tag()
	_run_to(Kill34.RETURN_STAGE)
	_return(Kill34.LIE)
	assert_bool(Kill34.mara_enlisted(_data)).is_false()
	assert_bool(Kill34.nell_shows(_data, DayPhase.NIGHT)).is_true()
	assert_bool(Kill34.nell_shows(_data, DayPhase.DAY)).is_true()
	assert_int(Kill34.nell_show(_data)).is_equal(DayPhase.Show.BOTH)
	assert_bool(Kill34.pail_rusty(_data)).is_false()
	_data.set_flag(&"bridge_citadel_lowered", true)
	assert_bool(Kill34.pail_rusty(_data)).is_true()


func test_the_quest_survives_a_save_at_every_stage() -> void:
	for n: int in range(1, STAGES.size() + 1):
		_data = SaveData.new()
		_rules = _make(_data)
		_tag(36, &"vampire")
		for i: int in n:
			if i == Kill34.RETURN_STAGE:
				_return(Kill34.LIE)
			else:
				_rules.notify(O.TALK, STAGES[i][0])
		var back: SaveData = SaveCodec.decode(SaveCodec.encode(_data)).data
		assert_object(back).is_not_null()
		assert_int(QuestState.new(back.quests).stage(QUEST)).override_failure_message("n %d" % n).is_equal(n)
		assert_bool(QuestState.new(back.quests).is_done(QUEST)).is_equal(n == STAGES.size())
		assert_int(MilitiaLog.tobin_kill(back)).is_equal(36)
		assert_str(String(MilitiaLog.tobin_hero(back))).is_equal("vampire")
		assert_int(back.wallet.cores).is_equal(1 if n > Kill34.ENVELOPE_STAGE else 0)
		if n == STAGES.size():
			assert_str(String(Kill34.choice(back))).is_equal("lie")
