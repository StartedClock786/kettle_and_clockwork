extends GdUnitTestSuite
## Slice 4 chunk 10 (plan section 4.8 quest 5, section 2 "Choices", section 3
## rules 2 and 3): *Death and Taxes* from the real catalog, run through
## QuestRules. The Reaper starts it (no start conditions); the squad's CLEAR,
## then AME-1's DEFEAT (which gives the scythe), then the Reaper again, who
## takes the scythe and pays 1 Core, once, whichever choice; nothing
## completes early; the world's readings (pending in the yard only at
## stage 1, AME-1 only at stage 2, the scythe back after it); the quest
## survives a save at every stage. Also the chunk's tuning: the defaults and
## the F1 sliders.

const O := QuestStageDef.Objective
const QUEST: StringName = &"quest_death_and_taxes"
## The plan's stages: objective, target, Errands line.
const STAGES: Array = [
	[O.TALK, &"reaper", "A skeleton in a cardigan sits on the Grand Stair at the Gilded Heights landing, with a box of desk things."],
	[O.CLEAR, &"pending_squad", "Nobody dies in the Impound Vault Yard (Outer Ward). Knock the Pending Militia into coffin carts or over the ledge."],
	[O.DEFEAT, &"ame1", "AME-1 waits in the Impound Vault. Pass the DUE tag: swap heroes, or dash through a guard."],
	[O.TALK, &"reaper", "Take the scythe back to the Reaper on the Grand Stair. He sits there by day."],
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


## Plays the quest up to (not including) stage index [param n].
func _run_to(n: int) -> void:
	for i: int in n:
		_rules.notify(STAGES[i][0], STAGES[i][1])
	assert_int(_stage()).is_equal(n if n > 0 else -1)


## The return as dialogue does it: the choice flag, then the talk.
func _return(option: StringName) -> void:
	var ctx := DialogueContext.make("brute", _data)
	ctx.choose(String(QUEST), String(option), ["scrap", "intern"])
	_rules.notify(O.TALK, DeathAndTaxes.REAPER)


func test_the_catalog_has_the_quest_as_the_plan_lists_it() -> void:
	var d: QuestDef = _rules.def(QUEST)
	assert_object(d).is_not_null()
	assert_str(d.display_name).is_equal("Death and Taxes")
	assert_int(d.stages.size()).is_equal(DeathAndTaxes.STAGE_COUNT)
	for i: int in STAGES.size():
		var s: QuestStageDef = d.stages[i]
		assert_int(s.objective).override_failure_message("stage %d" % i).is_equal(STAGES[i][0])
		assert_str(String(s.target_id)).is_equal(String(STAGES[i][1]))
		assert_str(s.short_text).is_equal(STAGES[i][2])
		assert_int(s.reward_cores).is_equal(1 if i == DeathAndTaxes.RETURN_STAGE else 0)
		assert_str(String(s.reward_stamp)).is_empty()
	assert_array(d.stages[DeathAndTaxes.AME1_STAGE].give_items).is_equal([DeathAndTaxes.SCYTHE])
	assert_array(d.stages[DeathAndTaxes.RETURN_STAGE].take_items).is_equal([DeathAndTaxes.SCYTHE])
	# No start conditions: the Reaper can start it any day.
	assert_bool(_rules.can_start(QUEST)).is_true()
	# The camp resident chunk 4 built reads this quest's id and choice flag.
	assert_str(String(QuestRules.choice_flag(QUEST, DeathAndTaxes.INTERN))) \
		.is_equal("choice_death_and_taxes_intern")
	assert_str(String(QuestRules.choice_flag(QUEST, DeathAndTaxes.SCRAP))) \
		.is_equal("choice_death_and_taxes_scrap")


func test_the_reapers_first_talk_starts_it() -> void:
	_rules.notify(O.TALK, DeathAndTaxes.REAPER)
	assert_int(_stage()).is_equal(DeathAndTaxes.PENDING_STAGE)
	assert_bool(DeathAndTaxes.pending_runs(_data)).is_true()
	assert_bool(DeathAndTaxes.ame1_runs(_data)).is_false()


func test_nothing_completes_early() -> void:
	# Neither the squad nor AME-1 starts it.
	_rules.notify(O.CLEAR, DeathAndTaxes.SQUAD)
	_rules.notify(O.DEFEAT, DeathAndTaxes.AME1)
	assert_int(_stage()).is_equal(-1)
	_run_to(1)
	# AME-1 and the Reaper wait for the squad.
	_rules.notify(O.DEFEAT, DeathAndTaxes.AME1)
	_rules.notify(O.TALK, DeathAndTaxes.REAPER)
	assert_int(_stage()).is_equal(DeathAndTaxes.PENDING_STAGE)
	_rules.notify(O.CLEAR, DeathAndTaxes.SQUAD)
	assert_int(_stage()).is_equal(DeathAndTaxes.AME1_STAGE)
	# The Reaper waits for AME-1; a second squad clear is nothing.
	_rules.notify(O.TALK, DeathAndTaxes.REAPER)
	_rules.notify(O.CLEAR, DeathAndTaxes.SQUAD)
	assert_int(_stage()).is_equal(DeathAndTaxes.AME1_STAGE)
	assert_bool(_data.key_items.has(DeathAndTaxes.SCYTHE)).is_false()


func test_ame1s_defeat_gives_the_scythe_and_the_reaper_takes_it() -> void:
	_run_to(DeathAndTaxes.RETURN_STAGE)
	assert_bool(_data.key_items.has(DeathAndTaxes.SCYTHE)).is_true()
	assert_bool(DeathAndTaxes.scythe_back(_data)).is_true()
	assert_bool(DeathAndTaxes.ame1_runs(_data)).is_false()
	assert_bool(DeathAndTaxes.pending_runs(_data)).is_false()
	_return(DeathAndTaxes.SCRAP)
	assert_bool(_data.key_items.has(DeathAndTaxes.SCYTHE)).is_false()
	assert_bool(DeathAndTaxes.is_done(_data)).is_true()
	assert_bool(DeathAndTaxes.scythe_back(_data)).is_true()


func test_the_core_comes_once_at_the_return_whichever_choice() -> void:
	for option: StringName in DeathAndTaxes.OPTIONS:
		_data = SaveData.new()
		_rules = _make(_data)
		_run_to(DeathAndTaxes.RETURN_STAGE)
		assert_int(_data.wallet.cores).is_equal(0)
		assert_array(_paid).is_empty()
		_return(option)
		assert_int(_data.wallet.cores).is_equal(1)
		assert_array(_paid).is_equal([[1, 0]])
		assert_str(String(DeathAndTaxes.choice(_data))).is_equal(String(option))
		# Talking to him again pays nothing more.
		_rules.notify(O.TALK, DeathAndTaxes.REAPER)
		assert_int(_data.wallet.cores).is_equal(1)
		# No stamp: this is not a stamp quest.
		assert_array(_data.stamps).is_empty()


func test_the_choice_keeps_one_flag() -> void:
	_run_to(DeathAndTaxes.RETURN_STAGE)
	var ctx := DialogueContext.make("brute", _data)
	ctx.choose(String(QUEST), "scrap", ["scrap", "intern"])
	ctx.choose(String(QUEST), "intern", ["scrap", "intern"])
	assert_bool(_data.flag(&"choice_death_and_taxes_intern")).is_true()
	assert_bool(_data.flag(&"choice_death_and_taxes_scrap")).is_false()


func test_the_world_readings_follow_the_stage() -> void:
	assert_int(DeathAndTaxes.stage(_data)).is_equal(-1)
	assert_bool(DeathAndTaxes.pending_runs(_data)).is_false()
	assert_bool(DeathAndTaxes.scythe_back(_data)).is_false()
	assert_bool(DeathAndTaxes.pending_runs(null)).is_false()
	assert_bool(DeathAndTaxes.scythe_back(null)).is_false()
	_run_to(DeathAndTaxes.PENDING_STAGE)
	assert_bool(DeathAndTaxes.pending_runs(_data)).is_true()
	_rules.notify(O.CLEAR, DeathAndTaxes.SQUAD)
	assert_bool(DeathAndTaxes.pending_runs(_data)).is_false()
	assert_bool(DeathAndTaxes.ame1_runs(_data)).is_true()
	assert_bool(DeathAndTaxes.scythe_back(_data)).is_false()


func test_the_quest_survives_a_save_at_every_stage() -> void:
	for n: int in range(1, STAGES.size() + 1):
		_data = SaveData.new()
		_rules = _make(_data)
		for i: int in n:
			if i == DeathAndTaxes.RETURN_STAGE:
				_return(DeathAndTaxes.INTERN)
			else:
				_rules.notify(STAGES[i][0], STAGES[i][1])
		var back: SaveData = SaveCodec.decode(SaveCodec.encode(_data)).data
		assert_object(back).is_not_null()
		assert_int(QuestState.new(back.quests).stage(QUEST)).override_failure_message("n %d" % n).is_equal(n)
		assert_bool(DeathAndTaxes.is_done(back)).is_equal(n == STAGES.size())
		assert_bool(back.key_items.has(DeathAndTaxes.SCYTHE)).is_equal(n == DeathAndTaxes.RETURN_STAGE)
		assert_int(back.wallet.cores).is_equal(1 if n == STAGES.size() else 0)
		if n == STAGES.size():
			assert_str(String(DeathAndTaxes.choice(back))).is_equal("intern")


# --- tuning ---

func test_the_tuning_defaults_are_the_plans() -> void:
	var q: QuestMinigameTuning = load("res://src/data/quest_minigame_tuning.tres") as QuestMinigameTuning
	assert_float(q.pending_time).is_equal(4.0)
	assert_float(q.pending_stand_hp).is_equal(0.5)
	assert_float(q.coffin_cart_radius).is_equal(32.0)
	assert_float(q.ledge_margin).is_equal(24.0)
	var a: Ame1Stats = load("res://src/data/ame1_stats.tres") as Ame1Stats
	assert_float(a.max_hp).is_equal(420.0)
	assert_float(a.move_speed).is_equal(70.0)
	assert_float(a.sweep_arc_deg).is_equal(150.0)
	assert_float(a.sweep_radius).is_equal(90.0)
	assert_float(a.sweep_telegraph).is_equal(0.7)
	assert_float(a.sweep_damage).is_equal(20.0)
	assert_float(a.refile_time).is_equal(2.0)
	assert_int(a.guard_count).is_equal(2)
	assert_float(a.guard_interval).is_equal(12.0)
	assert_float(a.file_time).is_equal(3.0)
	assert_float(a.file_damage_taken_mult).is_equal(1.5)


func test_f1_has_a_slider_for_every_value() -> void:
	var keys: Array[String] = []
	for p: TuningParam in TuningParams.slice4():
		keys.append(p.key)
	for k: String in ["quest_minigames/pending_time", "quest_minigames/pending_stand_hp",
			"quest_minigames/coffin_cart_radius", "quest_minigames/ledge_margin",
			"ame1/max_hp", "ame1/move_speed", "ame1/sweep_arc_deg", "ame1/sweep_radius",
			"ame1/sweep_telegraph", "ame1/sweep_damage", "ame1/refile_time", "ame1/guard_count",
			"ame1/guard_interval", "ame1/file_time", "ame1/file_damage_taken_mult"]:
		assert_bool(keys.has(k)).override_failure_message(k).is_true()
	# Every key is unique across the whole panel.
	var all_keys: Dictionary = {}
	for p: TuningParam in TuningParams.all():
		assert_bool(all_keys.has(p.key)).override_failure_message(p.key).is_false()
		all_keys[p.key] = true


func test_the_sliders_write_the_live_values_and_print_them() -> void:
	var tuning: Node = auto_free(load("res://src/autoload/tuning.gd").new())
	tuning.load_all()
	var x: Dictionary = TuningParams.extra_from(tuning)
	var by_key: Dictionary = {}
	for p: TuningParam in TuningParams.slice4():
		by_key[p.key] = p
	var g: GlobalTuning = tuning.get(&"globals")
	var m: MatchupTable = tuning.get(&"matchups")
	TuningParams.write(by_key["ame1/sweep_damage"], g, m, 33.0, {}, x)
	TuningParams.write(by_key["ame1/guard_count"], g, m, 3.4, {}, x)
	TuningParams.write(by_key["quest_minigames/pending_time"], g, m, 2.5, {}, x)
	assert_float((tuning.get(&"ame1") as Ame1Stats).sweep_damage).is_equal(33.0)
	assert_int((tuning.get(&"ame1") as Ame1Stats).guard_count).is_equal(3)
	assert_float((tuning.get(&"quest_minigames") as QuestMinigameTuning).pending_time).is_equal(2.5)
	var text: String = TuningParams.print_text(g, m, {}, x)
	assert_str(text).contains("[ame1_stats.tres]")
	assert_str(text).contains("sweep_damage = 33.0")
	assert_str(text).contains("guard_count = 3")
	assert_str(text).contains("pending_time = 2.5")
