extends GdUnitTestSuite
## Slice 4 chunk 13 (plan section 4.8 quest 8, section 3 rules 2 and 3,
## chunk 13 tests): *En Garde, En Gaol* from the real catalog, run through
## QuestRules. Locked without the Duelist (the F1 stand-in or the roster
## opens it); Florian starts it; the bouts stage ends on the pardon's FLAG
## by any route: three bouts won (Fight), a full meter in any bout (Crowd),
## or the Right of Challenge before bout 1 (Duel); the three routes pay the
## same, 1 Core, once, at Florian's return; the route is saved; the quest
## survives a save at every stage. Also the chunk's tuning: the F1 sliders,
## Print values and the F2 line.

const O := QuestStageDef.Objective
const QUEST: StringName = &"quest_en_garde"
## The plan's stages: objective, target, Errands line.
const STAGES: Array = [
	[O.TALK, &"florian", "An old fencing master holds off the militia with a soup ladle in the Tax Arena pit (Gilded Heights)."],
	[O.FLAG, &"florian_pardoned", "Buy out Florian's contract: win three bouts, or win the crowd. Herald Trumpington calls each bout."],
	[O.TALK, &"florian", "Florian is pardoned. Hear the pardon out with him in the Tax Arena."],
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
	_data.set_flag(QuestGate.standin_flag(&"duelist"), true)


## Florian's first talk, with the Duelist recruited as a stand-in.
func _start() -> void:
	_standin()
	_rules.notify(O.TALK, EnGarde.FLORIAN)
	assert_int(_stage()).is_equal(EnGarde.BOUTS_STAGE)


func test_the_catalog_has_the_quest_as_the_plan_lists_it() -> void:
	var d: QuestDef = _rules.def(QUEST)
	assert_object(d).is_not_null()
	assert_str(d.display_name).is_equal("En Garde, En Gaol")
	assert_int(d.stages.size()).is_equal(STAGES.size())
	for i: int in STAGES.size():
		var s: QuestStageDef = d.stages[i]
		assert_int(s.objective).is_equal(STAGES[i][0])
		assert_str(String(s.target_id)).is_equal(String(STAGES[i][1]))
		assert_str(s.short_text).is_equal(STAGES[i][2])
		assert_int(s.reward_cores).is_equal(1 if i == EnGarde.PARDON_STAGE else 0)
		assert_int(s.reward_shards).is_equal(0)
		assert_str(String(s.reward_stamp)).is_empty()
	assert_array(d.start_conditions.heroes).is_equal([&"duelist"])
	assert_array(d.start_conditions.flags).is_empty()
	assert_bool(d.start_conditions.boss_defeated).is_false()
	assert_array(d.validate()).is_empty()


func test_camp_expects_this_quest_id() -> void:
	var cat: CampResidentCatalog = load("res://src/data/camp_residents.tres") as CampResidentCatalog
	assert_array(cat.get_def(&"florian").requires_quests_done).is_equal([QUEST])


func test_it_is_locked_without_the_duelist() -> void:
	assert_bool(_rules.can_start(QUEST)).is_false()
	assert_int(_rules.notify(O.TALK, EnGarde.FLORIAN)).is_equal(0)
	assert_int(_stage()).is_equal(-1)
	assert_array(_rules.gate.failing(_rules.def(QUEST))).is_equal([QuestGate.Reason.HERO])
	# Pretend active alone does not recruit him.
	_rules.gate.pretend_hero = &"duelist"
	assert_bool(_rules.can_start(QUEST)).is_false()


func test_the_stand_in_duelist_opens_it() -> void:
	_standin()
	assert_bool(_rules.can_start(QUEST)).is_true()
	_rules.notify(O.TALK, EnGarde.FLORIAN)
	assert_int(_stage()).is_equal(EnGarde.BOUTS_STAGE)
	assert_bool(EnGarde.bouts_run(_data)).is_true()


func test_the_real_duelist_in_the_roster_opens_it_too() -> void:
	_data.roster.append(&"duelist")
	assert_bool(_rules.can_start(QUEST)).is_true()


func test_nothing_completes_early() -> void:
	_start()
	_rules.notify(O.TALK, EnGarde.FLORIAN)
	_rules.notify(O.TALK, EnGarde.HERALD)
	_rules.notify(O.FLAG, &"something_else")
	assert_int(_stage()).is_equal(EnGarde.BOUTS_STAGE)
	assert_array(_paid).is_empty()


func test_the_fight_route_three_bouts_in_order_pardon_him() -> void:
	_start()
	assert_int(EnGarde.next_bout(_data)).is_equal(EnGarde.TWINS)
	assert_bool(EnGarde.win_bout(_rules, EnGarde.PUNGENT)).is_false()
	assert_bool(EnGarde.win_bout(_rules, EnGarde.TWINS)).is_true()
	assert_int(EnGarde.bouts_won(_data)).is_equal(1)
	assert_int(EnGarde.next_bout(_data)).is_equal(EnGarde.PUNGENT)
	assert_bool(EnGarde.challenge_open(_data)).is_false()
	assert_bool(EnGarde.win_bout(_rules, EnGarde.PUNGENT)).is_true()
	assert_int(_stage()).is_equal(EnGarde.BOUTS_STAGE)
	assert_bool(EnGarde.win_bout(_rules, EnGarde.BRASSBOTTOM)).is_true()
	assert_int(_stage()).is_equal(EnGarde.PARDON_STAGE)
	assert_bool(_data.flag(EnGarde.PARDONED)).is_true()
	assert_str(String(EnGarde.route(_data))).is_equal("fight")
	assert_int(EnGarde.next_bout(_data)).is_equal(-1)
	assert_bool(EnGarde.win_bout(_rules, 3)).is_false()
	assert_array(_paid).is_empty()


func test_a_full_meter_pardons_him_in_any_bout() -> void:
	for won: int in EnGarde.BOUT_COUNT:
		before_test()
		_start()
		for b: int in won:
			EnGarde.win_bout(_rules, b)
		assert_bool(EnGarde.pardon(_rules, EnGarde.CROWD)).is_true()
		assert_int(_stage()).is_equal(EnGarde.PARDON_STAGE)
		assert_str(String(EnGarde.route(_data))).is_equal("crowd")
		# The remaining bouts are skipped; a second pardon changes nothing.
		assert_int(EnGarde.next_bout(_data)).is_equal(-1)
		assert_bool(EnGarde.pardon(_rules, EnGarde.FIGHT)).is_false()


func test_the_duel_is_open_only_before_bout_one() -> void:
	assert_bool(EnGarde.challenge_open(_data)).is_false()
	_start()
	assert_bool(EnGarde.challenge_open(_data)).is_true()
	assert_bool(EnGarde.pardon(_rules, EnGarde.DUEL)).is_true()
	assert_str(String(EnGarde.route(_data))).is_equal("duel")
	assert_bool(EnGarde.challenge_open(_data)).is_false()
	before_test()
	_start()
	EnGarde.win_bout(_rules, EnGarde.TWINS)
	assert_bool(EnGarde.challenge_open(_data)).is_false()


func test_no_pardon_outside_the_bouts_stage_or_by_an_unknown_route() -> void:
	assert_bool(EnGarde.pardon(_rules, EnGarde.CROWD)).is_false()
	assert_bool(_data.flag(EnGarde.PARDONED)).is_false()
	_start()
	assert_bool(EnGarde.pardon(_rules, &"bribe")).is_false()
	assert_int(_stage()).is_equal(EnGarde.BOUTS_STAGE)


func test_the_three_routes_pay_the_same_core_once_at_florians_return() -> void:
	for route: StringName in EnGarde.ROUTES:
		before_test()
		_start()
		if route == EnGarde.FIGHT:
			for b: int in EnGarde.BOUT_COUNT:
				EnGarde.win_bout(_rules, b)
		else:
			EnGarde.pardon(_rules, route)
		assert_array(_paid).override_failure_message(String(route)).is_empty()
		_rules.notify(O.TALK, EnGarde.FLORIAN)
		assert_bool(EnGarde.is_done(_data)).is_true()
		assert_array(_paid).override_failure_message(String(route)).is_equal([[1, 0]])
		_rules.notify(O.TALK, EnGarde.FLORIAN)
		assert_array(_paid).is_equal([[1, 0]])
		assert_str(String(EnGarde.route(_data))).is_equal(String(route))


func test_the_world_readings_follow_the_stage() -> void:
	assert_bool(EnGarde.florian_in_arena(_data)).is_true()
	assert_bool(EnGarde.pardoned(_data)).is_false()
	assert_bool(EnGarde.has_started(_data)).is_false()
	_start()
	assert_bool(EnGarde.has_started(_data)).is_true()
	assert_bool(EnGarde.pardoned(_data)).is_false()
	EnGarde.pardon(_rules, EnGarde.CROWD)
	assert_bool(EnGarde.pardoned(_data)).is_true()
	assert_bool(EnGarde.bouts_run(_data)).is_false()
	assert_bool(EnGarde.florian_in_arena(_data)).is_true()
	_rules.notify(O.TALK, EnGarde.FLORIAN)
	assert_bool(EnGarde.florian_in_arena(_data)).is_false()


func test_the_quest_survives_a_save_at_every_stage() -> void:
	var texts: Array[String] = [SaveCodec.encode(_data)]
	_start()
	texts.append(SaveCodec.encode(_data))
	EnGarde.win_bout(_rules, EnGarde.TWINS)
	texts.append(SaveCodec.encode(_data))
	EnGarde.win_bout(_rules, EnGarde.PUNGENT)
	EnGarde.win_bout(_rules, EnGarde.BRASSBOTTOM)
	texts.append(SaveCodec.encode(_data))
	_rules.notify(O.TALK, EnGarde.FLORIAN)
	texts.append(SaveCodec.encode(_data))
	for text: String in texts:
		var back: SaveData = SaveCodec.decode(text).data
		assert_str(SaveCodec.encode(back)).is_equal(text)
	var mid: SaveData = SaveCodec.decode(texts[2]).data
	assert_int(EnGarde.stage(mid)).is_equal(EnGarde.BOUTS_STAGE)
	assert_int(EnGarde.bouts_won(mid)).is_equal(1)
	assert_int(EnGarde.next_bout(mid)).is_equal(EnGarde.PUNGENT)
	var pardoned: SaveData = SaveCodec.decode(texts[3]).data
	assert_int(EnGarde.stage(pardoned)).is_equal(EnGarde.PARDON_STAGE)
	assert_str(String(EnGarde.route(pardoned))).is_equal("fight")
	assert_bool(EnGarde.is_done(SaveCodec.decode(texts[4]).data)).is_true()


func test_f1_has_a_slider_for_every_value() -> void:
	var keys: Array[String] = []
	for p: TuningParam in TuningParams.slice4():
		keys.append(p.key)
	for k: String in [
			"quest_minigames/applause_max", "quest_minigames/applause_start",
			"quest_minigames/chain_min", "quest_minigames/chain_bonus",
			"quest_minigames/heavy_kill_bonus", "quest_minigames/no_hit_bonus",
			"quest_minigames/no_hit_period", "quest_minigames/kill_bonus",
			"quest_minigames/drain_delay", "quest_minigames/drain_rate",
			"quest_minigames/rose_threshold", "quest_minigames/rose_interval",
			"quest_minigames/rose_heal", "quest_minigames/rose_drop_radius",
			"quest_minigames/cabbage_threshold",
			"brassbottom/max_hp", "brassbottom/move_speed", "brassbottom/chop_telegraph",
			"brassbottom/chop_length", "brassbottom/chop_damage", "brassbottom/stuck_time",
			"brassbottom/stuck_damage_taken_mult", "brassbottom/cleave_arc_deg",
			"brassbottom/cleave_radius", "brassbottom/cleave_telegraph",
			"brassbottom/cleave_damage", "brassbottom/stagger_time", "brassbottom/salute_time"]:
		assert_array(keys).override_failure_message(k).contains([k])


func test_the_sliders_write_the_live_values_and_print_them() -> void:
	var tuning: Node = auto_free(preload("res://src/autoload/tuning.gd").new())
	tuning.load_all()
	var x: Dictionary = TuningParams.extra_from(tuning)
	var by_key: Dictionary = {}
	for p: TuningParam in TuningParams.slice4():
		by_key[p.key] = p
	var g: GlobalTuning = tuning.get(&"globals")
	var m: MatchupTable = tuning.get(&"matchups")
	TuningParams.write(by_key["brassbottom/chop_damage"], g, m, 33.0, {}, x)
	TuningParams.write(by_key["quest_minigames/kill_bonus"], g, m, 6.0, {}, x)
	TuningParams.write(by_key["quest_minigames/chain_min"], g, m, 4.4, {}, x)
	assert_float((tuning.get(&"brassbottom") as BrassbottomStats).chop_damage).is_equal(33.0)
	assert_float((tuning.get(&"quest_minigames") as QuestMinigameTuning).kill_bonus).is_equal(6.0)
	assert_int((tuning.get(&"quest_minigames") as QuestMinigameTuning).chain_min).is_equal(4)
	var text: String = TuningParams.print_text(g, m, {}, x)
	assert_str(text).contains("[brassbottom_stats.tres]")
	assert_str(text).contains("chop_damage = 33.0")
	assert_str(text).contains("applause_start = 25.0")


func test_f2_shows_the_meter_while_a_bout_runs() -> void:
	assert_str(DebugReadout.applause_line(null)).is_empty()
	var meter := ApplauseMeter.new(41.6)
	assert_str(DebugReadout.applause_line(meter)).is_equal("Applause: 42/100")
