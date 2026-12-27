extends GdUnitTestSuite
## Slice 5.5 chunk 1: the Quest Log through its real actions. The rest is in
## test/scene/quest_log_test.gd; tools/test.sh dev leaves this folder out.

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


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _tap(action: String) -> void:
	Input.action_press(action)
	await _frames(3)
	Input.action_release(action)
	await _frames(2)


func test_the_keys_open_select_follow_and_close() -> void:
	_camp([&"a", &"b"], 2)
	_do(&"a", 1)
	_do(&"b", 1)
	await _frames(2)
	await _tap("p1_quest_log")
	var log: QuestLogView = _p().modal as QuestLogView
	assert_object(log).is_not_null()
	assert_bool(_p(2).has_modal()).is_false()
	var at: Vector2 = _p().global_position
	await _tap("p1_move_down")
	assert_str(String(log.selected_id)).is_equal("b")
	assert_vector(_p().global_position).is_equal(at)
	await _tap("p2_interact")
	assert_str(String(_gs.quests.followed())).is_equal("a")
	await _tap("p1_interact")
	assert_str(String(_gs.quests.followed())).is_equal("b")
	await _tap("p1_move_up")
	assert_str(String(log.selected_id)).is_equal("a")
	for key: String in ["p1_quest_log", "p1_dash", "ui_cancel"]:
		if not _p().has_modal():
			await _tap("p1_quest_log")
		assert_bool(_p().has_modal()).is_true()
		await _tap(key)
		assert_bool(_p().has_modal()).override_failure_message(key).is_false()
	await _tap("p1_quest_log")
	await _tap("p1_move_up")
	await _tap("p1_guide")
	assert_bool(_p().has_modal()).is_false()
	assert_str(String(_gs.quests.followed())).is_equal("a")
	await _tap("p2_quest_log")
	assert_bool(_p(1).has_modal()).is_false()
	assert_object(_p(2).modal as QuestLogView).is_not_null()
