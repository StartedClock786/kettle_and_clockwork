extends GdUnitTestSuite
## Slice 3 chunk 18 (Vampire Rescue Quest doc section 3, plan section 4.8
## and section 3 rule 2): "Is It Tuesday?" from the real catalog, run through
## QuestRules. Nine stages in order, each with its Errands line; the falls
## stopping raises the alarm; the cell recruits the Vampire exactly once (and
## not again when F1 already did); the quay ends it, clears the falls' flag
## and opens the ledge. It pays nothing else.

const O := QuestStageDef.Objective
const QUEST: StringName = &"quest_vampire_rescue"
## The doc's stages: objective, target, Errands line.
const STAGES: Array = [
	[O.TALK, &"vampire_falls", "A voice behind the great falls is asking for her tailor."],
	[O.TALK, &"miller", "Somebody upstream keeps the falls running. Try the mill on Baker's Row."],
	[O.TALK, &"customs_clerk", "Ask the Customs Clerk about the Miller's contract, in the Half-Sunk Customs House on the Wharf."],
	[O.TALK, &"vampire_falls", "Go back to the great falls and tell the woman behind them what the ledger says."],
	[O.TALK, &"miller", "Tell the Miller, at his wheel on Baker's Row, whose debt he's been paying."],
	[O.FLAG, &"mill_wheel_stopped", "Go to the great falls on the Wharf and watch."],
	[O.TALK, &"vampire_cell", "Go in behind the falls and open the cell."],
	[O.CLEAR, &"wharf_c2", "Beat the Garlic Keepers at the foot of the falls."],
	[O.FLAG, &"vampire_quay_seen", "Walk her out onto the quay."],
]

var _data: SaveData
var _rules: QuestRules
var _recruited: Array[StringName] = []


func before_test() -> void:
	_data = SaveData.new()
	var catalog: QuestCatalog = load("res://src/data/quest_catalog.tres") as QuestCatalog
	_rules = QuestRules.new(_data, catalog.quests)
	_recruited.clear()
	_rules.hero_recruited.connect(func(id: StringName) -> void: _recruited.append(id))


func _stage() -> int:
	return _rules.state.stage(QUEST)


## Runs the quest from the start up to (not including) stage index [param n],
## the way the game does: the voice starts it, events complete each stage.
func _run_to(n: int) -> void:
	_rules.advance(QUEST)
	for i: int in n:
		var s: Array = STAGES[i]
		if s[0] == O.FLAG:
			_data.set_flag(s[1], true)
		_rules.notify(s[0], s[1])
	assert_int(_stage()).is_equal(n)


func test_the_catalog_has_the_quest_as_the_doc_lists_it() -> void:
	var catalog: QuestCatalog = load("res://src/data/quest_catalog.tres") as QuestCatalog
	var d: QuestDef = catalog.quest(QUEST)
	assert_object(d).is_not_null()
	assert_str(d.display_name).is_equal("Is It Tuesday?")
	assert_array(Array(d.validate(SaveData.HERO_IDS))).is_empty()
	assert_int(d.stages.size()).is_equal(STAGES.size())
	for i: int in STAGES.size():
		var s: QuestStageDef = d.stages[i]
		assert_int(s.objective).override_failure_message("stage %d" % i).is_equal(STAGES[i][0])
		assert_str(String(s.target_id)).is_equal(String(STAGES[i][1]))
		assert_str(s.short_text).is_equal(STAGES[i][2])
		# The recruit is the only reward (locked 14), paid at stage 7 (locked 16a).
		assert_int(s.reward_cores + s.reward_shards).is_equal(0)
		assert_str(String(s.reward_stamp)).is_empty()
		assert_array(Array(s.give_items)).is_empty()
		assert_str(String(s.recruit_hero)).is_equal("vampire" if i == 6 else "")
	# The NPCs' ids are the quest's targets.
	assert_str(String(FallsVoice.NPC_ID)).is_equal("vampire_falls")
	assert_str(String(Miller.NPC_ID)).is_equal("miller")
	assert_str(String(CustomsClerk.NPC_ID)).is_equal("customs_clerk")
	assert_str(String(CellVampire.NPC_ID)).is_equal("vampire_cell")
	assert_str(String(VampireRescue.KEEPERS)).is_equal("wharf_c2")
	for q: StringName in [FallsVoice.QUEST, Miller.QUEST, CellVampire.QUEST, VampireRescue.QUEST]:
		assert_str(String(q)).is_equal(String(QUEST))


func test_the_voice_starts_it_at_the_first_stage_without_completing_it() -> void:
	assert_int(_stage()).is_equal(-1)
	assert_bool(_rules.advance(QUEST)).is_true()
	assert_int(_stage()).is_equal(0)
	assert_array(Array(_rules.errand_lines())).contains(["Is It Tuesday?: " + STAGES[0][2]])


func test_it_runs_stage_by_stage_with_each_errands_line() -> void:
	_rules.advance(QUEST)
	for i: int in STAGES.size():
		assert_int(_stage()).is_equal(i)
		assert_array(Array(_rules.errand_lines())).contains(["Is It Tuesday?: " + STAGES[i][2]])
		# Every later stage's event does nothing yet.
		for j: int in range(i + 1, STAGES.size()):
			if STAGES[j][1] != STAGES[i][1]:
				assert_int(_rules.notify(STAGES[j][0], STAGES[j][1])).is_equal(0)
		if STAGES[i][0] == O.FLAG:
			_data.set_flag(STAGES[i][1], true)
		assert_int(_rules.notify(STAGES[i][0], STAGES[i][1])).is_equal(1)
	assert_bool(_rules.state.is_done(QUEST)).is_true()
	assert_array(Array(_rules.errand_lines())).is_equal(["No errands."])


func test_the_miller_before_the_customs_house_moves_nothing() -> void:
	_run_to(2)
	assert_int(_rules.notify(O.TALK, &"miller")).is_equal(0)
	assert_int(_rules.notify(O.TALK, &"vampire_falls")).is_equal(0)
	assert_int(_stage()).is_equal(2)


func test_stopping_the_wheel_raises_the_alarm() -> void:
	_run_to(5)
	assert_bool(_data.flag(&"gaol_alarm_raised")).is_false()
	_data.set_flag(&"mill_wheel_stopped", true)
	_rules.notify(O.FLAG, &"mill_wheel_stopped")
	assert_int(_stage()).is_equal(6)
	assert_bool(_data.flag(&"gaol_alarm_raised")).is_true()


func test_the_cell_recruits_him_exactly_once() -> void:
	_run_to(6)
	assert_bool(_data.roster.has(&"vampire")).is_false()
	_rules.notify(O.TALK, &"vampire_cell")
	assert_bool(_data.roster.has(&"vampire")).is_true()
	assert_bool(_data.flag(&"hero_vampire_recruited")).is_true()
	assert_array(_recruited).is_equal([&"vampire"])
	assert_int(_data.roster.count(&"vampire")).is_equal(1)
	# The quest goes on (stages 8 and 9 only finish the story).
	assert_int(_stage()).is_equal(7)
	assert_bool(_rules.state.is_done(QUEST)).is_false()
	# Nothing recruits him again.
	_rules.notify(O.TALK, &"vampire_cell")
	_rules.notify(O.CLEAR, &"wharf_c2")
	_data.set_flag(&"vampire_quay_seen", true)
	_rules.notify(O.FLAG, &"vampire_quay_seen")
	assert_array(_recruited).has_size(1)
	assert_int(_data.roster.count(&"vampire")).is_equal(1)


func test_a_vampire_already_recruited_by_f1_is_not_recruited_twice() -> void:
	_data.roster.append(&"vampire")
	_run_to(6)
	_rules.notify(O.TALK, &"vampire_cell")
	assert_int(_stage()).is_equal(7)
	assert_array(_recruited).is_empty()
	assert_int(_data.roster.count(&"vampire")).is_equal(1)


func test_the_quay_clears_the_falls_flag_and_opens_the_ledge() -> void:
	_run_to(8)
	assert_bool(_data.flag(&"mill_wheel_stopped")).is_true()
	assert_bool(_data.flag(&"falls_ledge_open")).is_false()
	_data.set_flag(&"vampire_quay_seen", true)
	_rules.notify(O.FLAG, &"vampire_quay_seen")
	assert_bool(_rules.state.is_done(QUEST)).is_true()
	assert_bool(_data.flag(&"mill_wheel_stopped")).is_false()
	assert_bool(_data.flag(&"falls_ledge_open")).is_true()
	assert_bool(_data.flag(&"gaol_alarm_raised")).is_true()


func test_the_quest_survives_a_save_and_reload_and_pays_once() -> void:
	_run_to(6)
	_rules.notify(O.TALK, &"vampire_cell")
	var text: String = SaveCodec.encode(_data)
	var loaded: SaveData = SaveCodec.decode(text).data
	var catalog: QuestCatalog = load("res://src/data/quest_catalog.tres") as QuestCatalog
	var again := QuestRules.new(loaded, catalog.quests)
	var recruits: Array[StringName] = []
	again.hero_recruited.connect(func(id: StringName) -> void: recruits.append(id))
	assert_int(again.state.stage(QUEST)).is_equal(7)
	again.notify(O.TALK, &"vampire_cell")
	assert_array(recruits).is_empty()
	assert_int(loaded.roster.count(&"vampire")).is_equal(1)
