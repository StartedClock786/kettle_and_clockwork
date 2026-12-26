extends GdUnitTestSuite
## Slice 4 chunk 4 (plan sections 4.3 and 4.4): the pure rules of camp's
## residents and the city after the boss. Who is at camp in which phase, who
## calls the hours, and the #34 hero's number in words.

const IDS: Array[StringName] = [&"ivy", &"hero_34", &"mortimer", &"florian",
	&"ame1_intern", &"horace", &"gus_lantern", &"bell_hammer", &"the_refund", &"agnes"]


func _catalog() -> CampResidentCatalog:
	return load("res://src/data/camp_residents.tres") as CampResidentCatalog


func _def(id: StringName) -> CampResidentDef:
	return _catalog().get_def(id)


func _done(data: SaveData, quest: StringName) -> void:
	data.quests[quest] = {"stage": 9, "done": true}


## A save where [param def]'s conditions all hold.
func _satisfy(data: SaveData, def: CampResidentDef) -> void:
	for q: StringName in def.requires_quests_done:
		_done(data, q)
	for f: StringName in def.requires_flags:
		data.set_flag(f, true)


# --- conditions and phases ---

func test_nobody_is_at_camp_on_a_new_game() -> void:
	for phase: StringName in [DayPhase.DAY, DayPhase.NIGHT]:
		assert_array(ResidentRules.present_ids(_catalog(), SaveData.new(), phase)).is_empty()


func test_each_resident_appears_exactly_when_its_conditions_and_phase_hold() -> void:
	for id: StringName in IDS:
		var def: CampResidentDef = _def(id)
		var data := SaveData.new()
		_satisfy(data, def)
		var day: bool = def.phase != CampResidentDef.Phase.NIGHT
		var night: bool = def.phase != CampResidentDef.Phase.DAY
		assert_bool(ResidentRules.is_present(def, data, DayPhase.DAY)) \
				.override_failure_message("%s by day" % id).is_equal(day)
		assert_bool(ResidentRules.is_present(def, data, DayPhase.NIGHT)) \
				.override_failure_message("%s by night" % id).is_equal(night)
		# Only it: every other resident whose conditions differ stays away.
		var present: Array[StringName] = ResidentRules.present_ids(_catalog(), data,
			DayPhase.DAY if day else DayPhase.NIGHT)
		assert_array(present).contains([id])
		for other: StringName in present:
			if other != id:
				var od: CampResidentDef = _def(other)
				assert_bool(ResidentRules.conditions_hold(od, data)).is_true()


func test_a_condition_missing_keeps_the_resident_away() -> void:
	for id: StringName in IDS:
		var def: CampResidentDef = _def(id)
		var conditions: int = def.requires_quests_done.size() + def.requires_flags.size()
		for skip: int in conditions:
			var data := SaveData.new()
			var i: int = 0
			for q: StringName in def.requires_quests_done:
				if i != skip:
					_done(data, q)
				i += 1
			for f: StringName in def.requires_flags:
				if i != skip:
					data.set_flag(f, true)
				i += 1
			assert_bool(ResidentRules.conditions_hold(def, data)) \
					.override_failure_message("%s without condition %d" % [id, skip]).is_false()


func test_a_started_but_unfinished_quest_is_not_enough() -> void:
	var data := SaveData.new()
	data.quests[&"quest_collateral"] = {"stage": 2, "done": false}
	assert_bool(ResidentRules.conditions_hold(_def(&"ivy"), data)).is_false()


func test_ame1_needs_the_intern_choice_as_well_as_the_quest() -> void:
	var data := SaveData.new()
	_done(data, &"quest_death_and_taxes")
	assert_bool(ResidentRules.conditions_hold(_def(&"ame1_intern"), data)).is_false()
	data.set_flag(&"choice_death_and_taxes_scrap", true)
	assert_bool(ResidentRules.conditions_hold(_def(&"ame1_intern"), data)).is_false()
	data.set_flag(&"choice_death_and_taxes_intern", true)
	assert_bool(ResidentRules.conditions_hold(_def(&"ame1_intern"), data)).is_true()


func test_keeps_phase_for_each_phase_kind() -> void:
	var r := CampResidentDef.new()
	r.phase = CampResidentDef.Phase.DAY
	assert_bool(ResidentRules.keeps_phase(r, DayPhase.DAY)).is_true()
	assert_bool(ResidentRules.keeps_phase(r, DayPhase.NIGHT)).is_false()
	r.phase = CampResidentDef.Phase.NIGHT
	assert_bool(ResidentRules.keeps_phase(r, DayPhase.DAY)).is_false()
	assert_bool(ResidentRules.keeps_phase(r, DayPhase.NIGHT)).is_true()
	r.phase = CampResidentDef.Phase.BOTH
	assert_bool(ResidentRules.keeps_phase(r, DayPhase.DAY)).is_true()
	assert_bool(ResidentRules.keeps_phase(r, DayPhase.NIGHT)).is_true()
	assert_bool(ResidentRules.keeps_phase(null, DayPhase.DAY)).is_false()


func test_everyone_at_once_by_day_and_by_night() -> void:
	var data := SaveData.new()
	for id: StringName in IDS:
		_satisfy(data, _def(id))
	assert_array(ResidentRules.present_ids(_catalog(), data, DayPhase.DAY)).contains_exactly(
		[&"ivy", &"hero_34", &"florian", &"ame1_intern", &"horace", &"bell_hammer", &"the_refund", &"agnes"])
	assert_array(ResidentRules.present_ids(_catalog(), data, DayPhase.NIGHT)).contains_exactly(
		[&"ivy", &"hero_34", &"mortimer", &"horace", &"gus_lantern", &"bell_hammer", &"the_refund", &"agnes"])


# --- the city after the boss ---

func test_the_crier_and_the_bells_follow_the_boss_and_overtime() -> void:
	var data := SaveData.new()
	assert_bool(ResidentRules.crier_shown(data)).is_false()
	assert_bool(ResidentRules.crier_asleep(data)).is_false()
	assert_int(ResidentRules.phase_caller(data)).is_equal(ResidentRules.Caller.NONE)
	# Overtime done without the boss (impossible in play) still calls nothing.
	_done(data, ResidentRules.OVERTIME_QUEST)
	assert_int(ResidentRules.phase_caller(data)).is_equal(ResidentRules.Caller.NONE)
	assert_bool(ResidentRules.crier_asleep(data)).is_false()
	data = SaveData.new()
	data.set_flag(QuestGate.BOSS_FLAG, true)
	assert_bool(ResidentRules.crier_shown(data)).is_true()
	assert_bool(ResidentRules.crier_asleep(data)).is_false()
	assert_int(ResidentRules.phase_caller(data)).is_equal(ResidentRules.Caller.CRIER)
	data.quests[ResidentRules.OVERTIME_QUEST] = {"stage": 1, "done": false}
	assert_int(ResidentRules.phase_caller(data)).is_equal(ResidentRules.Caller.CRIER)
	_done(data, ResidentRules.OVERTIME_QUEST)
	assert_bool(ResidentRules.crier_asleep(data)).is_true()
	assert_int(ResidentRules.phase_caller(data)).is_equal(ResidentRules.Caller.BELLS)
	assert_int(ResidentRules.phase_caller(null)).is_equal(ResidentRules.Caller.NONE)


func test_call_text() -> void:
	assert_str(ResidentRules.call_text(DayPhase.DAY)).is_equal("DAY!")
	assert_str(ResidentRules.call_text(DayPhase.NIGHT)).is_equal("NIGHT!")


func test_the_reveal_is_due_until_seen_and_coachmen_admit_once_the_bridge_is_down() -> void:
	var data := SaveData.new()
	assert_bool(ResidentRules.reveal_due(data)).is_true()
	data.set_flag(ResidentRules.WHIPPLE_REVEAL_FLAG, true)
	assert_bool(ResidentRules.reveal_due(data)).is_false()
	assert_bool(ResidentRules.coachmen_admit_seven(SaveData.new())).is_false()
	data.set_flag(Drawbridge.CITADEL_FLAG, true)
	assert_bool(ResidentRules.coachmen_admit_seven(data)).is_true()
	assert_str(String(ResidentRules.BRIDGE_FLAG)).is_equal(String(Drawbridge.CITADEL_FLAG))
	assert_str(String(QuestGate.BOSS_FLAG)).is_equal(String(BossArena.DEFEATED_FLAG))


# --- the #34 hero's number ---

@warning_ignore("unused_parameter")
func test_number_words(n: int, words: String, test_parameters := [
		[0, "Zero"], [7, "Seven"], [13, "Thirteen"], [20, "Twenty"], [34, "Thirty-four"],
		[40, "Forty"], [91, "Ninety-one"], [99, "Ninety-nine"], [100, "One hundred"],
		[134, "One hundred and thirty-four"], [999, "Nine hundred and ninety-nine"],
		[1000, "1000"], [-1, "-1"]]) -> void:
	assert_str(ResidentRules.number_words(n)).is_equal(words)


func test_tobin_line_is_the_real_number() -> void:
	assert_str(ResidentRules.tobin_line(34)).is_equal("...Thirty-four.")
	assert_str(ResidentRules.tobin_line(57)).is_equal("...Fifty-seven.")
