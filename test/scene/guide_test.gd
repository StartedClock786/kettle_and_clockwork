extends GdUnitTestSuite
## Slice 5.5 chunk 2 (plan sections 4.3 and 4.4): the Guide in camp: its grid,
## where G leads, the ribbon, the puff, the text. Buildings, the Citadel, the
## Lab and a fight are in test/slow/guide_slow_test.gd, the real key in
## test/input/guide_input_test.gd.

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
	Tuning.load_all()
	SaveStoreTestHelper.remove_tree(_dir)
	await get_tree().process_frame  # the scenes left behind are freed now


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


func _idle(p: Player, seconds: float) -> void:
	for i: int in roundi(seconds / TICK):
		p.step(TICK, Vector2.ZERO, Vector2.ZERO, false)


# --- the grid ---

func test_the_grid_is_filled_again_only_when_something_solid_changes() -> void:
	_errand([])
	var r: Region = _region()
	var grid: GuideGrid = r.guide_grid()
	assert_object(r.guide_grid()).is_same(grid)
	assert_int(grid.fills).is_equal(1)
	var wall: StaticBody2D = _wall(Rect2(700, 32, 64, 704))
	assert_int(r.guide_grid().fills).is_equal(2)
	assert_array(grid.route(Vector2(640, 500), Vector2(900, 500))).is_empty()
	wall.collision_layer = CollisionLayers.TRIGGERS
	assert_int(r.guide_grid().fills).is_equal(3)
	assert_array(grid.route(Vector2(640, 500), Vector2(900, 500))).is_not_empty()
	wall.collision_layer = CollisionLayers.WORLD
	(wall.get_child(0) as CollisionShape2D).disabled = true
	assert_int(r.guide_grid().fills).is_equal(3)


## Something solid in the way, in the region.
func _wall(rect: Rect2) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.collision_layer = CollisionLayers.WORLD
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = rect.size
	shape.shape = box
	shape.position = rect.get_center()
	body.add_child(shape)
	_region().add_child(body)
	return body


func test_a_way_goes_round_a_wall_with_room_on_both_sides() -> void:
	_errand([])
	var from := Vector2(560, 520)
	var to := Vector2(880, 520)
	_wall(Rect2(700, 440, 40, 160))
	var grid: GuideGrid = _region().guide_grid()
	var way: PackedVector2Array = grid.straighten(grid.route(from, to))
	assert_vector(way[0]).is_equal(from)
	assert_vector(way[way.size() - 1]).is_equal(to)
	assert_float(GuideGrid.length_of(way)).is_greater(from.distance_to(to) + 10.0)
	# Straight pieces, not one per tile.
	assert_int(way.size()).is_less(9)
	for i: int in range(1, way.size()):
		for k: int in 41:
			var at: Vector2 = way[i - 1].lerp(way[i], k / 40.0)
			if grid.solids.any(func(s: Rect2) -> bool: return s.grow(11.0).has_point(at)):
				fail("touches a wall at %s" % at)
				return


func test_a_goal_inside_a_wall_or_walled_in_has_no_way() -> void:
	_errand([])
	var grid: GuideGrid = _region().guide_grid()
	assert_array(grid.route(Vector2(640, 520), Vector2(-300, 520))).is_empty()
	_wall(Rect2(800, 400, 300, 300))
	assert_array(_region().guide_grid().route(Vector2(640, 520), Vector2(950, 550))).is_empty()


func test_cutting_a_way() -> void:
	var way := PackedVector2Array([Vector2.ZERO, Vector2(100, 0), Vector2(100, 100)])
	assert_array(GuideGrid.cut(way, 150.0)).is_equal(
		PackedVector2Array([Vector2.ZERO, Vector2(100, 0), Vector2(100, 50)]))
	assert_array(GuideGrid.cut(way, 500.0)).is_equal(way)


# --- where it leads ---

func test_with_no_quest_to_follow_it_opens_the_log() -> void:
	_gs.new_game()
	_router.start_game()
	assert_object(_p().ask_guide()).is_null()
	assert_object(_p().modal as QuestLogView).is_not_null()
	assert_object(_p().guide_trail).is_null()


func test_a_step_without_a_goal_shows_its_text_alone() -> void:
	_errand([])
	var found: Guide.Lead = _p().ask_guide()
	assert_str(found.text).is_equal("Do the errand.")
	assert_object(_p().guide_trail).is_null()
	assert_float(found.length).is_less(0.0)
	_idle(_p(), 0.1)
	assert_str(_p().step_text.text).is_equal("Do the errand.")
	assert_bool(_p().step_text.is_showing()).is_true()


func test_from_camp_to_the_citadel_it_leads_to_the_kettle_not_the_gate() -> void:
	_errand([_goal(WorldMap.CITADEL, &"edmund")])
	_p().global_position = Vector2(1000, 400)  # right by the gate
	assert_object(_p().ask_guide()).is_not_null()
	assert_vector(_end_of(_p())).is_equal(_region().get_node("KettleDoor").global_position)


func test_the_wrong_time_or_party_in_camp_leads_to_the_bonfire() -> void:
	var s: QuestStageDef = _errand([_goal(WorldMap.CITADEL, &"nell")])
	s.guide_phase = DayPhase.Show.NIGHT
	_p().global_position = Vector2(960, 640)
	var fire: Vector2 = _region().campfire(WorldMap.CAMP_CAMPFIRE).global_position
	assert_str(_p().ask_guide().text).is_equal("Do the errand.\nRest until night.")
	assert_vector(_end_of(_p())).is_equal(fire)
	s.guide_phase = DayPhase.Show.BOTH
	s.guide_hero = &"vampire"
	assert_str(_p().ask_guide().text).is_equal("Do the errand.\nBring the Vampire.")
	assert_vector(_end_of(_p())).is_equal(fire)


# --- the ribbon, the puff and the text ---

func test_the_ribbon_starts_at_the_hero_is_cut_and_fades() -> void:
	_errand([_goal(WorldMap.CITADEL, &"edmund")])
	Tuning.guide.trail_length = 300.0
	_p().global_position = Vector2(200, 200)
	_p().ask_guide()
	var trail: GuideTrail = _p().guide_trail
	trail.auto_step = false
	assert_vector(trail.points[0]).is_equal(Vector2(200, 200))
	assert_float(trail.length()).is_between(260.0, 300.5)
	assert_float(_p().last_lead.length).is_greater(900.0)
	assert_float(trail.strength()).is_equal(1.0)
	_p().global_position += Vector2(50, 0)
	assert_vector(trail.points[0]).is_equal(Vector2(200, 200))
	trail.step(3.9)
	assert_float(trail.strength()).is_between(0.01, 0.3)
	trail.step(0.1)
	assert_bool(trail.is_queued_for_deletion()).is_true()
	assert_int(trail.find_children("*", "CollisionObject2D", true, false).size()).is_equal(0)


func test_the_text_shows_as_long_as_the_ribbon() -> void:
	_errand([_goal(WorldMap.CITADEL, &"edmund")])
	Tuning.guide.trail_time = 2.0
	_p().ask_guide()
	assert_float(_p().guide_trail.duration).is_equal(2.0)
	_idle(_p(), 1.9)
	assert_bool(_p().step_text.is_showing()).is_true()
	_idle(_p(), 0.2)
	assert_bool(_p().step_text.is_showing()).is_false()


func test_pressing_again_starts_it_anew_from_where_you_stand() -> void:
	_errand([_goal(WorldMap.CITADEL, &"edmund")])
	_p().global_position = Vector2(300, 300)
	_p().ask_guide()
	var first: GuideTrail = _p().guide_trail
	_p().global_position = Vector2(500, 500)
	_p().ask_guide()
	assert_bool(first.is_queued_for_deletion()).is_true()
	assert_vector(_p().guide_trail.points[0]).is_equal(Vector2(500, 500))
	assert_float(_p().guide_trail.age).is_equal(0.0)


func test_close_to_the_goal_a_puff_rises_there_instead() -> void:
	_errand([_goal(WorldMap.CITADEL, &"edmund")])
	var kettle: Vector2 = _region().get_node("KettleDoor").global_position
	_p().global_position = kettle + Vector2(0, 90)
	var found: Guide.Lead = _p().ask_guide()
	assert_bool(found.near).is_true()
	assert_bool(_p().guide_trail.is_puff()).is_true()
	assert_vector(_end_of(_p())).is_equal(kettle)
	_p().global_position = kettle + Vector2(-300, 90)
	assert_bool(_p().ask_guide().near).is_false()
	assert_bool(_p().guide_trail.is_puff()).is_false()


func test_it_is_refused_in_a_menu_and_the_logs_guide_key_starts_it() -> void:
	_errand([_goal(WorldMap.CITADEL, &"edmund")])
	var log: QuestLogView = _p().open_quest_log()
	assert_object(_p().ask_guide()).is_null()
	assert_object(_p().guide_trail).is_null()
	log.guide()
	assert_bool(_p().has_modal()).is_false()
	assert_object(_p().guide_trail).is_not_null()


func test_each_player_has_an_own_ribbon() -> void:
	_errand([_goal(WorldMap.CITADEL, &"edmund")], Mode.SPOT, 2)
	_p(1).global_position = Vector2(300, 300)
	_p(2).global_position = Vector2(300, 600)
	_p(1).ask_guide()
	assert_object(_p(2).guide_trail).is_null()
	_p(2).ask_guide()
	assert_bool(_p(1).guide_trail.is_queued_for_deletion()).is_false()
	assert_vector(_p(1).guide_trail.points[0]).is_equal(Vector2(300, 300))
	assert_vector(_p(2).guide_trail.points[0]).is_equal(Vector2(300, 600))


func test_f2_shows_the_followed_quest_its_goal_and_the_way() -> void:
	_errand([_goal(WorldMap.CITADEL, &"edmund")])
	var overlay: DebugOverlay = _region().get_node("DebugOverlay") as DebugOverlay
	assert_array(overlay.lines()).contains(["Guide P1: errand to edmund"])
	_p().ask_guide()
	assert_bool(overlay.lines().any(func(l: String) -> bool:
		return l.begins_with("Guide P1: errand to edmund, %d px in " % roundi(_p().last_lead.length))
		)).is_true()
	assert_str(DebugReadout.guide_line(1, _gs.quests, -1.0, 0.5)).is_equal(
		"Guide P1: errand to edmund, no way in 0.5 ms")
