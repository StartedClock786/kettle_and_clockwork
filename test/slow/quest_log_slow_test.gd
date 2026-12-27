extends GdUnitTestSuite
## Slice 5.5 chunk 1, the slow half: the Quest Log outdoors in the Citadel and
## inside a building, following across quit and continue, and *Collateral* from
## start to end read only from the log and the new-step text.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const RULES_TEST: GDScript = preload("res://test/unit/quest_rules_test.gd")
const O := QuestStageDef.Objective
const TICK: float = 1.0 / 60.0

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	Tuning.load_all()
	_dir = create_temp_dir("quest_log_%d" % Time.get_ticks_usec())
	_host = auto_free(Node2D.new())
	add_child(_host)
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, _host)
	add_child(_router)


func after_test() -> void:
	Tuning.load_all()
	SaveStoreTestHelper.remove_tree(_dir)


func _region() -> Region:
	return _router.current_region()


func _p(index: int = 1) -> Player:
	return _region().player(index)


## A quest of three talks, "<id>_1" (which starts it) to "<id>_3".
func _quest(id: StringName) -> QuestDef:
	var stages: Array[QuestStageDef] = []
	for n: int in [1, 2, 3]:
		stages.append(RULES_TEST.stage(O.TALK, StringName("%s_%d" % [id, n]),
			"Step %d of %s." % [n, id]))
	return RULES_TEST.quest(id, stages)


## Camp, with the quests [param ids] instead of the catalog's.
func _camp(ids: Array[StringName] = [&"a", &"b"], players: int = 1) -> void:
	var defs: Array[QuestDef] = []
	for id: StringName in ids:
		defs.append(_quest(id))
	_gs.player_count = players
	_gs.new_game()
	_gs.set_quest_defs(defs)
	_router.start_game()


## Talks step [param n] of [param id].
func _do(id: StringName, n: int) -> void:
	_gs.quest_event(O.TALK, StringName("%s_%d" % [id, n]))


## Talks to [param npc] as player 1 to the end. True if the step text showed
## during the talk.
func _talk(npc: Talkable) -> bool:
	_p().global_position = npc.global_position + Vector2(0, 30)
	var box: DialogueBox = npc.interact(_p())
	assert_object(box).is_not_null()
	box.auto_step = false
	var ended: Array[bool] = []
	box.finished.connect(func() -> void: ended.append(true))
	var showed: bool = false
	for i: int in 200:
		if not ended.is_empty():
			break
		_p().step(TICK, Vector2.ZERO, Vector2.ZERO, false)
		showed = showed or _p().step_text.is_showing()
		box.press_dash()
		box.press_interact()
		await get_tree().process_frame
	assert_array(ended).has_size(1)
	return showed


## The text on screen now, "" when none.
func _step_shown() -> String:
	_p().step(TICK, Vector2.ZERO, Vector2.ZERO, false)
	return _p().step_text.text if _p().step_text.is_showing() else ""


## The current step of Collateral as the log, opened here, says it.
func _log_says() -> String:
	var log: QuestLogView = _p().open_quest_log()
	assert_object(log).is_not_null()
	var line: String = log.detail_lines()[1]
	log.close()
	return line


func test_collateral_from_start_to_end_without_the_campfire_menu() -> void:
	_gs.new_game()
	_router.start_game()
	_router.go_to(WorldMap.CITADEL, &"edmunds_bakery_door")
	var stages: Array[QuestStageDef] = _gs.quests.def(Collateral.QUEST).stages
	assert_bool(await _talk(_region().get_node("Edmund") as Talkable)).is_false()
	assert_str(_step_shown()).is_equal(stages[1].short_text)
	assert_str(_log_says()).is_equal(stages[1].short_text)
	_router.go_to(Collateral.WARD, &"door")
	(_region().get_node("WardIvy") as WardIvy).auto_step = false
	await _talk(_region().get_node("WardMatron") as Talkable)
	assert_str(_step_shown()).is_equal(stages[2].short_text)
	assert_str(_log_says()).is_equal(stages[2].short_text)
	await _talk(_region().get_node("WardIvy") as Talkable)
	assert_str(_log_says()).is_equal(stages[3].short_text)
	_router.go_to(WorldMap.CITADEL, &"edmunds_bakery_door")
	assert_str(_log_says()).is_equal(stages[3].short_text)
	await _talk(_region().get_node("Edmund") as Talkable)
	assert_bool(_gs.quests.state.is_done(Collateral.QUEST)).is_true()


func test_the_choice_survives_quit_and_continue() -> void:
	_gs.new_game()
	_router.start_game()
	for id: StringName in [&"quest_appointment", &"quest_collateral"]:
		assert_bool(_gs.advance_quest(id)).is_true()
	var log: QuestLogView = _p().open_quest_log()
	log.move(1)
	log.follow()
	_gs.save()
	_gs.end_game()
	assert_bool(_gs.continue_game()).is_true()
	_router.go_to(WorldMap.CITADEL, WorldMap.CITADEL_ENTRY_SPAWN)
	log = _p().open_quest_log()
	assert_str(String(log.selected_id)).is_equal("quest_collateral")
	assert_int(log.model.followed_index()).is_equal(1)
