extends GdUnitTestSuite
## Slice 4 chunk 11 (plan section 4.8 quest 6, section 2 "Choices", section
## 3 rules 2 and 3): *The Glorious Heritage Tour* from the real catalog, run
## through QuestRules and [HeritageTour]. Dossie starts it (no start
## conditions); the tour's four stops in order, each exhibit before its
## plaque (a plaque before its exhibit changes nothing, a stop out of turn
## is shut); the fourth plaque ends the stage; Dossie's talk then pays
## 1 Core, once, whichever choice; nothing completes early; where the save
## puts Dossie at every stage and after either ending; the restored lies
## wash the chalk off; her walk's legs; the quest survives a save at every
## stage. Also the chunk's F1 sliders.

const O := QuestStageDef.Objective
const QUEST: StringName = &"quest_heritage_tour"
## The plan's stages: objective, target, count, Errands line.
const STAGES: Array = [
	[O.TALK, &"dossie", 0, "A brass tour-guide automaton with a little flag waits on the Bureau Terrace landing. Nobody has taken her tour in sixty years."],
	[O.COUNT, &"plaques_chalked", 4, "Follow Dossie's tour. At each stop, inspect the exhibit, then chalk the truth on its plaque. Brass Shield-Guards object."],
	[O.TALK, &"dossie", 0, "Dossie has frozen by the First Coin's glass case on the Outer Ward landing. Talk to her."],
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


## Inspects and chalks stops 0 to [param n] - 1, in order.
func _tour(n: int) -> void:
	for stop: int in n:
		assert_bool(HeritageTour.inspect(_rules, stop)).override_failure_message("inspect %d" % stop).is_true()
		assert_int(HeritageTour.chalk(_rules, stop)).override_failure_message("chalk %d" % stop) \
			.is_equal(TourRoute.Plaque.CHALK)


## The return as dialogue does it: the choice flag, then the talk.
func _return(option: StringName) -> void:
	var ctx := DialogueContext.make("brute", _data)
	ctx.choose(String(QUEST), String(option), ["truth", "lies"])
	_rules.notify(O.TALK, HeritageTour.DOSSIE)


func test_the_catalog_has_the_quest_as_the_plan_lists_it() -> void:
	var d: QuestDef = _rules.def(QUEST)
	assert_object(d).is_not_null()
	assert_str(d.display_name).is_equal("The Glorious Heritage Tour")
	assert_int(d.stages.size()).is_equal(HeritageTour.STAGE_COUNT)
	for i: int in STAGES.size():
		var s: QuestStageDef = d.stages[i]
		assert_int(s.objective).override_failure_message("stage %d" % i).is_equal(STAGES[i][0])
		assert_str(String(s.target_id)).is_equal(String(STAGES[i][1]))
		assert_int(s.target_count).is_equal(STAGES[i][2])
		assert_str(s.short_text).is_equal(STAGES[i][3])
		assert_int(s.reward_cores).is_equal(1 if i == HeritageTour.HONEST_STAGE else 0)
		assert_str(String(s.reward_stamp)).is_empty()
		assert_array(s.give_items).is_empty()
		assert_array(s.take_items).is_empty()
	assert_bool(_rules.can_start(QUEST)).is_true()
	assert_str(String(QuestRules.choice_flag(QUEST, HeritageTour.TRUTH))) \
		.is_equal("choice_heritage_tour_truth")


func test_dossies_first_talk_starts_the_tour_at_the_fountain() -> void:
	assert_int(HeritageTour.current_stop(_data)).is_equal(-1)
	_rules.notify(O.TALK, HeritageTour.DOSSIE)
	assert_int(_stage()).is_equal(HeritageTour.TOUR_STAGE)
	assert_bool(HeritageTour.tour_runs(_data)).is_true()
	assert_int(HeritageTour.current_stop(_data)).is_equal(HeritageTour.FOUNTAIN)


func test_nothing_works_before_the_tour() -> void:
	assert_bool(HeritageTour.inspect(_rules, 0)).is_false()
	assert_int(HeritageTour.chalk(_rules, 0)).is_equal(TourRoute.Plaque.SHUT)
	_rules.add_count(HeritageTour.PLAQUES, 4)
	assert_int(_stage()).is_equal(-1)
	assert_int(_data.counter(HeritageTour.EXHIBITS)).is_equal(0)


func test_each_plaque_needs_its_exhibit_first() -> void:
	_rules.notify(O.TALK, HeritageTour.DOSSIE)
	for stop: int in 4:
		# The plaque first: refused, nothing counted.
		assert_int(HeritageTour.chalk(_rules, stop)).is_equal(TourRoute.Plaque.NEED_EXHIBIT)
		assert_int(HeritageTour.plaques(_data)).is_equal(stop)
		assert_bool(HeritageTour.inspect(_rules, stop)).is_true()
		# Once is enough.
		assert_bool(HeritageTour.inspect(_rules, stop)).is_false()
		assert_int(HeritageTour.exhibits(_data)).is_equal(stop + 1)
		assert_int(HeritageTour.chalk(_rules, stop)).is_equal(TourRoute.Plaque.CHALK)
		assert_int(HeritageTour.plaques(_data)).is_equal(stop + 1)
		# Chalked: shut from then on.
		assert_int(HeritageTour.chalk(_rules, stop)).is_equal(TourRoute.Plaque.SHUT)
	assert_int(_stage()).is_equal(HeritageTour.HONEST_STAGE)


func test_the_stops_come_in_order_only() -> void:
	_rules.notify(O.TALK, HeritageTour.DOSSIE)
	for stop: int in [1, 2, 3]:
		assert_bool(HeritageTour.inspect(_rules, stop)).is_false()
		assert_int(HeritageTour.chalk(_rules, stop)).is_equal(TourRoute.Plaque.SHUT)
	assert_int(HeritageTour.exhibits(_data)).is_equal(0)
	_tour(1)
	# The fountain is done; its props are shut again.
	assert_bool(HeritageTour.inspect(_rules, 0)).is_false()
	assert_int(HeritageTour.current_stop(_data)).is_equal(HeritageTour.HALL_OF_SMILES)


func test_the_fourth_plaque_ends_the_tour_and_dossie_pays_once() -> void:
	_rules.notify(O.TALK, HeritageTour.DOSSIE)
	_tour(3)
	assert_int(_stage()).is_equal(HeritageTour.TOUR_STAGE)
	_tour_stop(3)
	assert_int(_stage()).is_equal(HeritageTour.HONEST_STAGE)
	assert_bool(HeritageTour.tour_runs(_data)).is_false()
	assert_int(HeritageTour.current_stop(_data)).is_equal(-1)
	assert_array(_paid).is_empty()
	_return(HeritageTour.TRUTH)
	assert_bool(HeritageTour.is_done(_data)).is_true()
	assert_array(_paid).is_equal([[1, 0]])
	assert_int(_data.wallet.cores).is_equal(1)
	# A second talk pays nothing more.
	_rules.notify(O.TALK, HeritageTour.DOSSIE)
	assert_int(_data.wallet.cores).is_equal(1)


func _tour_stop(stop: int) -> void:
	HeritageTour.inspect(_rules, stop)
	HeritageTour.chalk(_rules, stop)


func test_both_choices_pay_the_same() -> void:
	for option: StringName in HeritageTour.OPTIONS:
		_data = SaveData.new()
		_rules = _make(_data)
		_rules.notify(O.TALK, HeritageTour.DOSSIE)
		_tour(4)
		_return(option)
		assert_int(_data.wallet.cores).override_failure_message(String(option)).is_equal(1)
		assert_str(String(HeritageTour.choice(_data))).is_equal(String(option))
		for other: StringName in HeritageTour.OPTIONS:
			if other != option:
				assert_bool(_data.flag(QuestRules.choice_flag(QUEST, other))).is_false()


func test_talking_to_dossie_during_the_tour_completes_nothing() -> void:
	_rules.notify(O.TALK, HeritageTour.DOSSIE)
	_tour(2)
	_rules.notify(O.TALK, HeritageTour.DOSSIE)
	assert_int(_stage()).is_equal(HeritageTour.TOUR_STAGE)
	assert_int(_data.wallet.cores).is_equal(0)


func test_the_save_puts_dossie_where_she_belongs() -> void:
	assert_vector(HeritageTour.resting_spot(_data)).is_equal(HeritageTour.START)
	_rules.notify(O.TALK, HeritageTour.DOSSIE)
	for stop: int in 4:
		assert_vector(HeritageTour.resting_spot(_data)).is_equal(HeritageTour.leg_end(stop))
		_tour_stop(stop)
	# The honest tour: at the last stop.
	assert_vector(HeritageTour.resting_spot(_data)).is_equal(HeritageTour.leg_end(3))


func test_the_kept_truth_puts_her_by_the_camp_gate() -> void:
	_rules.notify(O.TALK, HeritageTour.DOSSIE)
	_tour(4)
	_return(HeritageTour.TRUTH)
	assert_vector(HeritageTour.resting_spot(_data)).is_equal(HeritageTour.GATE_WALK)
	for stop: int in 4:
		assert_bool(HeritageTour.chalk_shows(_data, stop)).is_true()


func test_the_restored_lies_put_her_back_at_her_post_and_wash_the_chalk_off() -> void:
	_rules.notify(O.TALK, HeritageTour.DOSSIE)
	_tour(4)
	assert_bool(HeritageTour.chalk_shows(_data, 3)).is_true()
	_return(HeritageTour.LIES)
	assert_vector(HeritageTour.resting_spot(_data)).is_equal(HeritageTour.START)
	for stop: int in 4:
		assert_bool(HeritageTour.chalk_shows(_data, stop)).is_false()


func test_her_legs_chain_from_her_post_to_the_last_stop() -> void:
	assert_vector(HeritageTour.leg(0)[0]).is_equal(HeritageTour.START)
	for i: int in range(1, 4):
		assert_vector(HeritageTour.leg(i)[0]).is_equal(HeritageTour.leg_end(i - 1))
	for i: int in 4:
		var leg: PackedVector2Array = HeritageTour.leg(i)
		assert_vector(leg[leg.size() - 1]).is_equal(HeritageTour.leg_end(i))
	# Outdoor stops: she waits beside the exhibit; interior stops: by the door.
	assert_float(HeritageTour.leg_end(0).distance_to(Vector2(5760, 3480))).is_less(400.0)
	assert_float(HeritageTour.leg_end(1).distance_to(Vector2(6700, 1880))).is_less(150.0)
	assert_float(HeritageTour.leg_end(2).distance_to(Vector2(6800, 800))).is_less(150.0)
	assert_float(HeritageTour.leg_end(3).distance_to(Vector2(5760, 1550))).is_less(200.0)
	assert_array(HeritageTour.STOP_INTERIORS).is_equal([&"", &"hall_of_smiles", &"guest_wing", &""])


func test_the_quest_survives_a_save_at_every_stage() -> void:
	var texts: Array[String] = []
	_rules.notify(O.TALK, HeritageTour.DOSSIE)
	for stop: int in 4:
		texts.append(SaveCodec.encode(_data))
		HeritageTour.inspect(_rules, stop)
		texts.append(SaveCodec.encode(_data))
		HeritageTour.chalk(_rules, stop)
	texts.append(SaveCodec.encode(_data))
	for text: String in texts:
		var back: SaveData = SaveCodec.decode(text).data
		assert_str(SaveCodec.encode(back)).is_equal(text)
	# A save taken at stop 1 with its exhibit seen plays on from there.
	var mid: SaveData = SaveCodec.decode(texts[3]).data
	assert_int(HeritageTour.current_stop(mid)).is_equal(1)
	assert_int(HeritageTour.exhibits(mid)).is_equal(2)
	var rules: QuestRules = _make(mid)
	assert_int(HeritageTour.chalk(rules, 1)).is_equal(TourRoute.Plaque.CHALK)


func test_f1_has_the_follow_sliders_and_they_write_the_live_values() -> void:
	var keys: Dictionary = {}
	for p: TuningParam in TuningParams.slice4():
		keys[p.key] = p
	for k: String in ["quest_minigames/follow_speed", "quest_minigames/follow_wait_distance"]:
		assert_bool(keys.has(k)).override_failure_message(k).is_true()
	var all_keys: Dictionary = {}
	for p: TuningParam in TuningParams.all():
		assert_bool(all_keys.has(p.key)).override_failure_message(p.key).is_false()
		all_keys[p.key] = true
	var tuning: Node = auto_free(load("res://src/autoload/tuning.gd").new())
	tuning.load_all()
	var t: QuestMinigameTuning = tuning.get(&"quest_minigames")
	assert_float(t.follow_speed).is_equal(120.0)
	assert_float(t.follow_wait_distance).is_equal(400.0)
	var x: Dictionary = TuningParams.extra_from(tuning)
	TuningParams.write(keys["quest_minigames/follow_speed"], tuning.get(&"globals"),
		tuning.get(&"matchups"), 90.0, {}, x)
	assert_float(t.follow_speed).is_equal(90.0)
	assert_str(TuningParams.print_text(tuning.get(&"globals"), tuning.get(&"matchups"), {}, x)) \
		.contains("follow_speed = 90.0")
