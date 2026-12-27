extends GdUnitTestSuite
## Slice 5.5 chunk 0 (plan sections 3 rules 1, 4 and 5, 4.3 and 4.4): every line
## of "Where it leads", the three modes, finished goals, the stamps (section 2
## row 12). The doors against the ones that really stand:
## test/slow/scene_links_slow_test.gd.

const O := QuestStageDef.Objective
const Mode := QuestStageDef.GuideMode
const Kind := GuideRules.Kind
const PARTY: Array[StringName] = [&"brute", &"gunslinger"]

var _data: SaveData
var _rules: QuestRules
var _step: QuestStageDef


func before_test() -> void:
	_data = SaveData.new()
	_rules = QuestRules.new(_data, [_quest(&"errand"), _quest(&"stamps")])
	_step = _rules.def(&"errand").stages[0]
	_rules.advance(&"errand")


func after_test() -> void:
	Tuning.load_all()


func _quest(id: StringName) -> QuestDef:
	var d := QuestDef.new()
	d.quest_id = id
	d.display_name = String(id)
	var s := QuestStageDef.new()
	s.target_id = id
	s.short_text = "Go."
	d.stages.append(s)
	return d


func _goal(scene: StringName, node: StringName = &"someone",
		district: StringName = &"") -> GuideGoal:
	var g := GuideGoal.new()
	g.scene = scene
	g.node = node
	g.district = district
	return g


func _ask(scene: StringName, district: StringName = &"",
		party: Array[StringName] = PARTY) -> GuideRules.Answer:
	return GuideRules.answer(_rules, party, scene, district)


func _nodes(a: GuideRules.Answer) -> Array[StringName]:
	var out: Array[StringName] = []
	for t: GuideRules.Target in a.targets:
		out.append(t.goal.node)
	return out


# --- where it leads ---

func test_nothing_to_follow_or_no_goal() -> void:
	assert_int(_ask(WorldMap.CITADEL).kind).is_equal(Kind.NOTHING)
	_step.guide_goals = [_goal(WorldMap.CITADEL)]
	_rules.notify(O.TALK, &"errand")
	assert_int(_ask(WorldMap.CITADEL).kind).is_equal(Kind.NOTHING)


func test_a_goal_in_this_scene() -> void:
	_step.guide_goals = [_goal(WorldMap.CITADEL, &"edmund")]
	var a: GuideRules.Answer = _ask(WorldMap.CITADEL)
	assert_int(a.kind).is_equal(Kind.GOAL)
	assert_array(_nodes(a)).is_equal([&"edmund"])
	assert_str(a.text).is_empty()


func test_a_goal_elsewhere_leads_through_the_next_door(from: StringName, to: StringName,
		door: StringName, _test_parameters := [
			[&"citadel", &"barracks", &"barracks"],
			[&"infirmary", &"barracks", &"citadel"],
			[&"infirmary", &"citadel", &"citadel"],
			[&"citadel", &"camp", &"camp"],
			[&"infirmary", &"camp", &"citadel"],
			[&"camp", &"barracks", &"citadel"],
			[&"citadel", &"bell_train", &"great_tally_works"],
			[&"bell_train", &"citadel", &"great_tally_works"],
		]) -> void:
	_step.guide_goals = [_goal(to)]
	var a: GuideRules.Answer = _ask(from)
	assert_int(a.kind).is_equal(Kind.DOOR)
	assert_array(a.doors).is_equal([door])


func test_the_wrong_time_leads_to_camp_and_there_to_the_bonfire() -> void:
	_step.guide_goals = [_goal(WorldMap.CITADEL)]
	_step.guide_phase = DayPhase.Show.NIGHT
	var a: GuideRules.Answer = _ask(WorldMap.CITADEL)
	assert_int(a.kind).is_equal(Kind.DOOR)
	assert_array(a.doors).is_equal([WorldMap.CAMP])
	assert_str(a.text).is_equal("Rest until night.")
	assert_array(_ask(&"barracks").doors).is_equal([WorldMap.CITADEL])
	a = _ask(WorldMap.CAMP)
	assert_int(a.kind).is_equal(Kind.BONFIRE)
	assert_str(a.text).is_equal("Rest until night.")
	_data.time_phase = SaveData.PHASE_NIGHT
	assert_int(_ask(WorldMap.CITADEL).kind).is_equal(Kind.GOAL)
	_step.guide_phase = DayPhase.Show.DAY
	assert_str(_ask(WorldMap.CITADEL).text).is_equal("Rest until day.")


func test_a_hero_who_stayed_at_camp_leads_there_too() -> void:
	_step.guide_goals = [_goal(WorldMap.CITADEL)]
	_step.guide_hero = &"gunslinger"
	assert_int(_ask(WorldMap.CITADEL).kind).is_equal(Kind.GOAL)
	var others: Array[StringName] = [&"brute", &"vampire"]
	var a: GuideRules.Answer = _ask(WorldMap.CITADEL, &"", others)
	assert_array(a.doors).is_equal([WorldMap.CAMP])
	assert_str(a.text).is_equal("Bring the Gunslinger.")
	_step.guide_phase = DayPhase.Show.NIGHT
	assert_str(_ask(WorldMap.CITADEL, &"", others).text).is_equal(
		"Rest until night. Bring the Gunslinger.")


func test_of_several_goals_the_ones_here_come_first_and_finished_ones_are_left_out() -> void:
	_step.guide_goals = [_goal(WorldMap.CITADEL, &"hettie"), _goal(&"wick_and_wax", &"chandler"),
		_goal(&"customs_house", &"clerk")]
	_step.guide_goals[0].done_item = &"flint"
	_step.guide_goals[1].done_flag = &"casings_bought"
	assert_array(_nodes(_ask(WorldMap.CITADEL))).is_equal([&"hettie"])
	assert_array(_nodes(_ask(&"customs_house"))).is_equal([&"clerk"])
	_data.key_items.append(&"flint")
	assert_array(_ask(WorldMap.CITADEL).doors).is_equal([&"wick_and_wax", &"customs_house"])
	_data.set_flag(&"casings_bought", true)
	assert_array(_ask(WorldMap.CITADEL).doors).is_equal([&"customs_house"])


func test_the_goal_with_the_fewest_doors_wins() -> void:
	_step.guide_goals = [_goal(WorldMap.BELL_TRAIN), _goal(&"barracks")]
	assert_array(_ask(WorldMap.CITADEL).doors).is_equal([&"barracks"])
	_step.guide_goals.reverse()
	assert_array(_ask(WorldMap.CITADEL).doors).is_equal([&"barracks"])


func test_a_goal_marked_done_by_a_bit() -> void:
	var g: GuideGoal = _goal(WorldMap.CITADEL)
	g.done_mask = &"lamp_row_mask"
	g.done_bit = 2
	_data.set_counter(&"lamp_row_mask", 0b011)
	assert_bool(g.is_done(_data)).is_false()
	_data.set_counter(&"lamp_row_mask", 0b100)
	assert_bool(g.is_done(_data)).is_true()


# --- the three modes ---

func test_an_area_step_stops_at_its_district() -> void:
	_step.guide_mode = Mode.AREA
	_step.guide_goals = [_goal(WorldMap.CITADEL, &"", &"wharf"),
		_goal(WorldMap.CITADEL, &"", &"bakers_row")]
	assert_int(_ask(WorldMap.CITADEL, &"keep").targets.size()).is_equal(2)
	assert_int(_ask(WorldMap.CITADEL, &"").kind).is_equal(Kind.GOAL)
	var a: GuideRules.Answer = _ask(WorldMap.CITADEL, &"bakers_row")
	assert_int(a.kind).is_equal(Kind.THERE)
	assert_str(a.text).is_equal("Somewhere around here.")


func test_a_place_step_stops_at_the_room() -> void:
	_step.guide_mode = Mode.PLACE
	_step.guide_goals = [_goal(&"hall_of_windows", &"", &"bureau_terrace")]
	# In the district is not yet in the room.
	assert_int(_ask(WorldMap.CITADEL, &"bureau_terrace").kind).is_equal(Kind.DOOR)
	var a: GuideRules.Answer = _ask(&"hall_of_windows")
	assert_int(a.kind).is_equal(Kind.THERE)
	assert_str(a.text).is_equal("The rest is up to you.")


func test_an_outdoor_place_leads_to_its_thing_and_a_spot_says_nothing_on_arrival() -> void:
	_step.guide_mode = Mode.PLACE
	_step.guide_goals = [_goal(WorldMap.CITADEL, &"scaffold")]
	var a: GuideRules.Answer = _ask(WorldMap.CITADEL)
	assert_int(a.kind).is_equal(Kind.GOAL)
	assert_str(GuideRules.arrival_text(a.targets[0].stage)).is_equal("The rest is up to you.")
	_step.guide_mode = Mode.SPOT
	assert_str(GuideRules.arrival_text(_step)).is_empty()


# --- the stamps (section 2 row 12) ---

func test_a_missing_stamp_is_a_district_until_its_quest_runs() -> void:
	var inner: QuestStageDef = _rules.def(&"stamps").stages[0]
	inner.guide_goals = [_goal(&"collateral_ward", &"ivy")]
	_step.guide_mode = Mode.AREA
	for row: Array in [[&"bakers_row", StampBook.COLLATERAL, &"stamps"],
			[&"garrison_steps", StampBook.OFF_WITH_HIS_HEAD, &"other"]]:
		var g: GuideGoal = _goal(WorldMap.CITADEL, &"", row[0])
		g.done_stamp = row[1]
		g.quest = row[2]
		_step.guide_goals.append(g)
	assert_int(_ask(WorldMap.CITADEL).targets.size()).is_equal(2)
	_rules.advance(&"stamps")
	var open: Array[GuideRules.Target] = GuideRules.open_targets(_rules, &"errand")
	assert_str(String(open[0].goal.node)).is_equal("ivy")
	assert_object(open[0].stage).is_same(inner)
	assert_str(String(open[1].goal.district)).is_equal("garrison_steps")
	# An old notary's stamp counts as the quest that replaced him.
	_data.stamps.append(&"notary_bakers_row")
	open = GuideRules.open_targets(_rules, &"errand")
	assert_int(open.size()).is_equal(1)
	assert_str(String(open[0].goal.district)).is_equal("garrison_steps")
	assert_str(QuestLogModel.build(_rules, PARTY).rows[0].count).is_equal("1 / 2")


func test_a_stamp_quest_that_must_wait_does_not_hide_the_others() -> void:
	var inner: QuestStageDef = _rules.def(&"stamps").stages[0]
	inner.guide_goals = [_goal(WorldMap.CITADEL, &"dimble")]
	inner.guide_phase = DayPhase.Show.NIGHT
	var a: GuideGoal = _goal(WorldMap.CITADEL, &"", &"bakers_row")
	a.quest = &"stamps"
	_step.guide_mode = Mode.AREA
	_step.guide_goals = [a, _goal(WorldMap.CITADEL, &"", &"wharf")]
	_rules.advance(&"stamps")
	var answer: GuideRules.Answer = _ask(WorldMap.CITADEL)
	assert_int(answer.targets.size()).is_equal(1)
	assert_str(String(answer.targets[0].goal.district)).is_equal("wharf")


## The real quests, with [param quest] at step [param i] and followed.
func _real_at(quest: StringName, i: int) -> QuestRules:
	_data.quests = {quest: {"stage": i, "done": false}}
	_data.quest_followed = quest
	return QuestRules.new(_data, _real_quests())


func _districts(a: GuideRules.Answer) -> Array[String]:
	var out: Array[String] = []
	for t: GuideRules.Target in a.targets:
		out.append(String(t.goal.district))
	return out


func test_at_night_only_stamps_whose_giver_is_there_are_led_to() -> void:
	var rules: QuestRules = _real_at(StampBook.QUEST, 1)
	var a: GuideRules.Answer = GuideRules.answer(rules, PARTY, WorldMap.CITADEL, &"wharf")
	assert_array(_districts(a)).is_equal(["bakers_row", "garrison_steps", "bureau_terrace"])
	_data.time_phase = DayPhase.NIGHT
	# Edmund and Dimble are gone, Pendleworth waits day and night: standing in
	# Edmund's street is not being there.
	a = GuideRules.answer(rules, PARTY, WorldMap.CITADEL, &"bakers_row")
	assert_int(a.kind).is_equal(Kind.GOAL)
	assert_array(_districts(a)).is_equal(["bureau_terrace"])
	assert_str(a.text).is_empty()


func test_at_night_with_only_day_givers_left_it_says_rest_until_day() -> void:
	var rules: QuestRules = _real_at(StampBook.QUEST, 1)
	_data.stamps.append(StampBook.PENDING_DECEASED)
	_data.time_phase = DayPhase.NIGHT
	var a: GuideRules.Answer = GuideRules.answer(rules, PARTY, WorldMap.CITADEL, &"bakers_row")
	assert_str(a.text).is_equal("Rest until day.")
	assert_array(a.doors).is_equal([WorldMap.CAMP])
	_data.time_phase = DayPhase.DAY
	a = GuideRules.answer(rules, PARTY, WorldMap.CITADEL, &"bakers_row")
	assert_int(a.kind).is_equal(Kind.THERE)
	assert_str(a.text).is_equal("Somewhere around here.")


func test_the_quay_asks_for_the_vampire() -> void:
	var rules: QuestRules = _real_at(VampireRescue.QUEST, VampireRescue.QUAY_STAGE)
	var a: GuideRules.Answer = GuideRules.answer(rules, PARTY, WorldMap.CITADEL, &"wharf")
	assert_str(a.text).is_equal("Bring the Vampire.")
	assert_array(a.doors).is_equal([WorldMap.CAMP])
	assert_array(QuestLogModel.build(rules, PARTY).rows[0].missing).is_equal(["Bring the Vampire."])
	a = GuideRules.answer(rules, [&"vampire", &"brute"], WorldMap.CITADEL, &"wharf")
	assert_int(a.kind).is_equal(Kind.THERE)


# --- goals that take turns (chunk 3) ---

func test_a_goal_may_be_open_only_while_a_counter_is_in_its_range() -> void:
	var g: GuideGoal = _goal(&"guest_wing", &"dossie_guest_wing")
	g.count_id = &"plaques"
	g.count_from = 2
	g.count_done = 3
	for row: Array in [[0, false], [1, false], [2, true], [3, false], [4, false]]:
		_data.set_counter(&"plaques", row[0])
		assert_bool(g.is_open(_data)).override_failure_message(str(row)).is_equal(row[1])


func test_a_goal_may_wait_for_items() -> void:
	var g: GuideGoal = _goal(WorldMap.CITADEL, &"", &"bakers_row")
	g.after_items = [&"pebble_1", &"pebble_2"]
	_data.key_items.append(&"pebble_1")
	assert_bool(g.is_open(_data)).is_false()
	_data.key_items.append(&"pebble_2")
	assert_bool(g.is_open(_data)).is_true()


# --- every real quest (chunk 3) ---

func _real_quests() -> Array[QuestDef]:
	return (load("res://src/data/quest_catalog.tres") as QuestCatalog).quests


func test_every_step_of_every_quest_has_a_valid_goal() -> void:
	var steps: int = 0
	for q: QuestDef in _real_quests():
		assert_array(Array(q.validate())).is_empty()
		for i: int in q.stages.size():
			assert_array(q.stages[i].guide_goals).override_failure_message(
				"%s step %d has no goal" % [q.quest_id, i + 1]).is_not_empty()
			steps += 1
	assert_int(steps).is_greater_equal(63)


## A PLACE or an AREA must not name what solves it: outdoors only these nodes
## may be named, indoors only the guide of the tour.
func test_a_place_or_an_area_names_no_solution() -> void:
	const FINE: Array[StringName] = [&"", &"scaffold", &"manor_front", &"pending_squad", &"dossie",
		&"dossie_hall_of_smiles", &"dossie_guest_wing"]
	for q: QuestDef in _real_quests():
		for i: int in q.stages.size():
			var s: QuestStageDef = q.stages[i]
			for g: GuideGoal in s.guide_goals:
				var may: bool = s.guide_mode == Mode.SPOT or FINE.has(g.node)
				if s.guide_mode == Mode.AREA:
					may = g.node == &""
				assert_bool(may).override_failure_message(
					"%s step %d names %s" % [q.quest_id, i + 1, g.node]).is_true()


func test_the_puzzle_steps_are_places() -> void:
	for row: Array in [[&"quest_pending_deceased", 1], [&"quest_off_with_his_head", 2],
			[&"quest_heritage_tour", 1], [&"quest_skeleton_closet", 1], [&"quest_overtime", 2],
			[&"quest_en_garde", 1], [&"quest_structurally_unsound", 2]]:
		var q: QuestDef = (load("res://src/data/quest_catalog.tres") as QuestCatalog).quest(row[0])
		assert_int(q.stages[row[1]].guide_mode).override_failure_message(String(row[0])) \
			.is_equal(Mode.PLACE)


func test_the_pebbles_lead_to_a_street_until_all_are_held_then_back_to_ambrose() -> void:
	var rules := QuestRules.new(_data, _real_quests())
	_data.quests[SmallFavour.QUEST] = {"stage": SmallFavour.PEBBLES_STAGE, "done": false}
	var streets := func() -> Array:
		var out: Array = []
		for t: GuideRules.Target in GuideRules.open_targets(rules, SmallFavour.QUEST):
			if not out.has(String(t.goal.district)):
				out.append(String(t.goal.district))
		return out
	assert_array(streets.call()).contains_exactly_in_any_order(["bakers_row", "wharf"])
	_data.key_items.append_array([&"pebble_1", &"pebble_2"] as Array[StringName])
	assert_array(streets.call()).is_equal(["wharf"])
	_data.key_items.append_array([&"pebble_3", &"pebble_4"] as Array[StringName])
	assert_array(streets.call()).is_equal(["bakers_row"])


# --- the data's own check ---

func test_a_quest_with_a_broken_goal_is_refused() -> void:
	var d: QuestDef = _rules.def(&"errand")
	var no_range: GuideGoal = _goal(WorldMap.CITADEL, &"x")
	no_range.count_id = &"plaques"
	var bad: Array = [
		[Mode.SPOT, _goal(&"atlantis"), "unknown scene"],
		[Mode.SPOT, _goal(WorldMap.CITADEL, &"x", &"atlantis"), "unknown district"],
		[Mode.SPOT, _goal(&"barracks", &""), "without a node"],
		[Mode.AREA, _goal(WorldMap.CITADEL), "without a district"],
		[Mode.PLACE, _goal(WorldMap.CITADEL, &""), "outdoors without a node"],
		[Mode.SPOT, null, "missing goal"],
		[Mode.SPOT, no_range, "empty count range"],
	]
	for row: Array in bad:
		_step.guide_mode = row[0]
		_step.guide_goals = [row[1]]
		assert_str("\n".join(d.validate())).contains(row[2])
	_step.guide_mode = Mode.PLACE
	_step.guide_goals = [_goal(&"barracks", &"")]
	assert_array(d.validate()).is_empty()


# --- the doors ---

func test_a_path_leaves_out_the_start_and_knows_when_there_is_none() -> void:
	assert_array(SceneLinks.path(&"infirmary", WorldMap.BELL_TRAIN)).is_equal(
		[WorldMap.CITADEL, WorldMap.GREAT_TALLY_WORKS, WorldMap.BELL_TRAIN])
	assert_array(SceneLinks.path(WorldMap.CAMP, WorldMap.CAMP)).is_empty()
	assert_array(SceneLinks.path(WorldMap.CAMP, WorldMap.LAB)).is_empty()


# --- tuning (section 4.7) ---

func test_the_guide_values_are_the_plans_and_all_on_the_panel() -> void:
	var on_disk: GuideTuning = load("res://src/data/guide_tuning.tres") as GuideTuning
	var want: Dictionary = {"trail_length": 700.0, "trail_time": 4.0, "step_text_time": 4.0,
		"near_distance": 160.0, "carriage_hint_distance": 2500.0}
	var text: String = TuningParams.print_text(Tuning.globals, Tuning.matchups, Tuning.heroes,
		TuningParams.extra_from(Tuning))
	assert_str(text).contains("[guide_tuning.tres]\ntrail_length = 700.0")
	var on_panel: Array[String] = []
	for p: TuningParam in TuningParams.slice5_5():
		on_panel.append(p.field)
		assert_str(p.group).is_equal("Guide")
		TuningParams.write(p, Tuning.globals, Tuning.matchups, p.max_value, Tuning.heroes,
			TuningParams.extra_from(Tuning))
		assert_float(Tuning.guide.get(p.field)).is_equal(p.max_value)
	assert_array(on_panel).contains_exactly_in_any_order(want.keys())
	for field: String in want:
		assert_float(on_disk.get(field)).is_equal(want[field])
		assert_float(GuideTuning.new().get(field)).is_equal(want[field])
