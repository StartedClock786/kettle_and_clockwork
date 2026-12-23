extends GdUnitTestSuite
## Slice 4 chunk 19 (plan section 4.11): F1's *Start quest...* list and
## *Complete current stage*. Every Slice 4 quest is listed; any can be
## started whatever its conditions and stepped stage by stage to its end;
## each reward is paid exactly once, by QuestRules; everything is saved.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")

var _dir: String
var _gs: Node
var _panel: TuningPanel


func before_test() -> void:
	_dir = create_temp_dir("quest_buttons_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	_gs.new_game()
	_panel = auto_free(TuningPanel.new())
	_panel.game_state = _gs
	add_child(_panel)


func after_test() -> void:
	SaveStoreTestHelper.remove_tree(_dir)


func test_the_list_names_every_slice4_quest() -> void:
	assert_int(_panel.quest_list.item_count).is_equal(12)
	for i: int in TuningPanel.SLICE4_QUESTS.size():
		var def: QuestDef = _gs.quests.def(TuningPanel.SLICE4_QUESTS[i])
		assert_object(def).is_not_null()
		assert_str(_panel.quest_list.get_item_text(i)).is_equal(def.display_name)


func test_the_buttons_act_on_the_picked_quest() -> void:
	_panel.quest_list.select(5)
	assert_str(String(_panel.picked_quest())).is_equal("quest_heritage_tour")
	_panel.complete_stage_button.pressed.emit()
	assert_bool(_gs.quests.state.is_started(&"quest_heritage_tour")).is_false()
	_panel.start_quest_button.pressed.emit()
	assert_int(_gs.quests.state.stage(&"quest_heritage_tour")).is_equal(0)
	_panel.complete_stage_button.pressed.emit()
	assert_int(_gs.quests.state.stage(&"quest_heritage_tour")).is_equal(1)
	assert_int(SaveStore.new(_dir).read().data.quests.size()).is_equal(1)


func test_every_quest_steps_to_its_end_and_pays_once() -> void:
	for id: StringName in TuningPanel.SLICE4_QUESTS:
		_gs.new_game()
		var owed: int = 0
		for s: QuestStageDef in _gs.quests.def(id).stages:
			owed += s.reward_cores
		assert_bool(_panel.start_quest(id)).override_failure_message(String(id)).is_true()
		assert_bool(_panel.start_quest(id)).is_false()
		var presses: int = 0
		while not _gs.quests.state.is_done(id) and presses < 10:
			assert_bool(_panel.complete_stage(id)).override_failure_message(String(id)).is_true()
			presses += 1
		assert_bool(_gs.quests.state.is_done(id)).override_failure_message(String(id)).is_true()
		assert_bool(_panel.complete_stage(id)).is_false()
		# A COUNT stage leaves its counter at the target, as play does.
		for s: QuestStageDef in _gs.quests.def(id).stages:
			if s.objective == QuestStageDef.Objective.COUNT:
				assert_int(_gs.data.counter(s.target_id)).override_failure_message(String(id)) \
					.is_equal(s.target_count)
		assert_int(_gs.wallet().cores).override_failure_message(String(id)).is_equal(owed)
		assert_bool(SaveStore.new(_dir).read().data.quests[id]["done"]).is_true()
