extends GdUnitTestSuite
## Slice 5.5 chunk 2: the Guide through its real key. The rest is in
## test/scene/guide_test.gd; tools/test.sh dev leaves this folder out.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const RULES_TEST: GDScript = preload("res://test/unit/quest_rules_test.gd")
const O := QuestStageDef.Objective
const Mode := QuestStageDef.GuideMode
const TICK: float = 1.0 / 60.0

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	Tuning.load_all()
	_dir = create_temp_dir("guide_%d" % Time.get_ticks_usec())
	_host = auto_free(Node2D.new())
	add_child(_host)
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, _host)
	add_child(_router)


func after_test() -> void:
	for a: String in ["p1_guide", "p2_guide", "p1_move_left"]:
		Input.action_release(a)
	Tuning.load_all()
	SaveStoreTestHelper.remove_tree(_dir)


func _region() -> Region:
	return _router.current_region()


func _p(index: int = 1) -> Player:
	return _region().player(index)


func _goal(scene: StringName, node: StringName, district: StringName = &"") -> GuideGoal:
	var g := GuideGoal.new()
	g.scene = scene
	g.node = node
	g.district = district
	return g


## A started, followed errand whose one step wants [param goals].
func _errand(goals: Array[GuideGoal], mode: Mode = Mode.SPOT, players: int = 1) -> QuestStageDef:
	var s: QuestStageDef = RULES_TEST.stage(O.TALK, &"errand_end", "Do the errand.")
	s.guide_goals = goals
	s.guide_mode = mode
	var defs: Array[QuestDef] = [RULES_TEST.quest(&"errand", [s] as Array[QuestStageDef])]
	_gs.player_count = players
	_gs.new_game()
	_gs.set_quest_defs(defs)
	_gs.quests.state.start(&"errand")
	_gs.follow_quest(&"errand")
	_router.start_game()
	return s


func _end_of(p: Player) -> Vector2:
	return p.guide_trail.end_point()


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func test_g_shows_the_ribbon_and_never_stops_a_walking_hero() -> void:
	_errand([_goal(WorldMap.CITADEL, &"edmund")], Mode.SPOT, 2)
	_p().global_position = Vector2(560, 560)
	Input.action_press("p1_move_left")
	await _frames(4)
	var speed: Vector2 = _p().velocity
	assert_float(speed.x).is_less(-50.0)
	Input.action_press("p1_guide")
	for i: int in 5:
		await _frames(1)
		assert_vector(_p().velocity).is_equal(speed)
	Input.action_release("p1_guide")
	Input.action_release("p1_move_left")
	assert_object(_p().guide_trail).is_not_null()
	assert_bool(_p().has_modal()).is_false()
	assert_object(_p(2).guide_trail).is_null()
	await _frames(2)
	Input.action_press("p2_guide")
	await _frames(3)
	Input.action_release("p2_guide")
	assert_object(_p(2).guide_trail).is_not_null()


func test_g_with_nothing_to_follow_opens_the_log_and_leaves_it_open() -> void:
	_gs.new_game()
	_router.start_game()
	Input.action_press("p1_guide")
	await _frames(6)
	Input.action_release("p1_guide")
	assert_object(_p().modal as QuestLogView).is_not_null()
