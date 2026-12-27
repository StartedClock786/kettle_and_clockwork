extends GdUnitTestSuite
## Slice 5.5 chunk 1 (plan sections 4.1 and 4.2): the Quest Log window and the
## new-step text, in camp with a real GameState. Real keys are in
## test/input/quest_log_input_test.gd; the Citadel, a building and quit and
## continue in test/slow/quest_log_slow_test.gd.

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


func _hit(p: Player, amount: float) -> void:
	var hb: Hitbox = auto_free(Hitbox.new())
	hb.damage = amount
	hb.source_id = &"walker"
	p.receive_hit(hb)


# --- the window ---

func test_an_empty_log_says_so_and_nothing_can_be_followed() -> void:
	_camp()
	var log: QuestLogView = _p().open_quest_log()
	assert_array(log.list_lines()).is_empty()
	assert_array(log.detail_lines()).is_equal(["No errands. Enjoy it while it lasts."])
	log.move(1)
	assert_bool(log.follow()).is_false()
	log.guide()
	assert_bool(log.is_open()).is_true()
	log.close()
	assert_bool(_p().has_modal()).is_false()


func test_it_opens_on_the_followed_quest_and_following_another_is_saved() -> void:
	_camp()
	_do(&"a", 1)
	_do(&"b", 1)
	_gs.follow_quest(&"b")
	var log: QuestLogView = _p().open_quest_log()
	assert_array(log.list_lines()).is_equal(["  %s" % log.model.rows[0].title,
		">*%s" % log.model.rows[1].title])
	assert_str(log.detail_lines()[1]).is_equal("Step 2 of b.")
	log.move(1)  # wraps round
	assert_str(log.detail_lines()[1]).is_equal("Step 2 of a.")
	assert_str(String(_gs.quests.followed())).is_equal("b")
	assert_bool(log.follow()).is_true()
	assert_int(log.model.followed_index()).is_equal(0)
	assert_str(String(SaveStore.new(_dir).read().data.quest_followed)).is_equal("a")
	assert_bool(log.is_open()).is_true()


func test_the_guide_key_follows_closes_and_says_the_step() -> void:
	_camp()
	_do(&"a", 1)
	_do(&"b", 1)
	_p().step_text.remaining = 0.0
	var log: QuestLogView = _p().open_quest_log()
	log.move(1)
	log.guide()
	assert_bool(_p().has_modal()).is_false()
	assert_str(String(_gs.quests.followed())).is_equal("b")
	_p().step(TICK, Vector2.ZERO, Vector2.ZERO, false)
	assert_bool(_p().step_text.is_showing()).is_true()
	assert_str(_p().step_text.text).is_equal("Step 2 of b.")


func test_the_details_show_what_to_find_what_is_missing_where_and_key_items() -> void:
	_camp([&"a"])
	var s: QuestStageDef = _gs.quests.def(&"a").stages[1]
	s.objective = O.HAVE_ALL
	s.target_items.assign([&"jam", &"head_cabbage"])
	s.guide_phase = DayPhase.Show.NIGHT
	s.guide_hero = &"vampire"
	var goal := GuideGoal.new()
	goal.scene = WorldMap.CITADEL
	goal.district = &"bakers_row"
	goal.node = &"someone"
	s.guide_goals.assign([goal])
	_do(&"a", 1)
	_gs.give_key_item(&"jam")
	var log: QuestLogView = _p().open_quest_log()
	assert_array(log.detail_lines().slice(1)).is_equal(["Step 2 of a.", "[x] Jam",
		"[  ] Head Cabbage", "Only at night.", "Bring the Vampire.", "Where: Baker's Row"])
	assert_str(log.items_line()).is_equal("Key items: Jam")


func test_an_open_log_follows_what_happens_and_keeps_its_selection() -> void:
	_camp([&"a", &"b", &"c"])
	for id: StringName in [&"a", &"b", &"c"]:
		_do(id, 1)
	var log: QuestLogView = _p().open_quest_log()
	log.move(1)
	_do(&"b", 2)
	log.refresh()
	assert_str(log.detail_lines()[1]).is_equal("Step 3 of b.")
	_do(&"a", 2)
	_do(&"a", 3)  # the row above goes away
	log.refresh()
	assert_int(log.list_lines().size()).is_equal(2)
	assert_str(String(log.selected_id)).is_equal("b")
	_do(&"b", 3)
	_do(&"c", 2)
	_do(&"c", 3)
	log.refresh()
	assert_array(log.detail_lines()).is_equal([QuestLogModel.EMPTY])


func test_every_real_quest_at_once_fits_the_screen() -> void:
	_gs.new_game()
	_router.start_game()
	var defs: Dictionary = _gs.quests.defs
	for id: StringName in defs:
		_gs.quests.state.start(id)
	for i: int in 12:
		_gs.data.key_items.append(StringName("some_quite_long_item_%d" % i))
	var log: QuestLogView = _p().open_quest_log()
	assert_int(log.list_lines().size()).is_equal(defs.size())
	# Not one letter wide, and so thousands of px tall, on its first frame.
	assert_float(log.get_combined_minimum_size().y).is_less(540.0)
	var screen := Rect2(Vector2.ZERO, Vector2(960, 540))
	for i: int in defs.size():
		for f: int in 3:
			await get_tree().process_frame
		var box := Rect2(log.get_rect())
		assert_bool(screen.encloses(box)).override_failure_message(
			"%s: %s" % [log.selected_id, box]).is_true()
		assert_vector(box.get_center()).is_equal_approx(screen.get_center(), Vector2.ONE)
		log.move(1)


# --- when it opens and closes ---

func test_it_is_refused_over_another_menu_a_talk_and_a_ride() -> void:
	_camp()
	_region().campfire(WorldMap.CAMP_CAMPFIRE).interact(_p())
	var menu: Node = _p().modal
	assert_object(menu).is_instanceof(CampfireMenu)
	assert_object(_p().open_quest_log()).is_null()
	assert_object(_p().modal).is_same(menu)
	menu.call(&"close")
	var res := DialogueBox.manager().create_resource_from_text("~ start\nA: Hello.\n=> END") \
		as DialogueResource
	var box: DialogueBox = DialogueBox.open_for(_p(), res, "start",
		DialogueContext.for_player(_p(), _gs.data))
	assert_object(_p().open_quest_log()).is_null()
	assert_object(_p().modal).is_same(box)
	box.close()
	var ride: ShortcutRide = auto_free(ShortcutRide.new())
	_p().open_modal(ride)
	assert_object(_p().open_quest_log()).is_null()
	assert_object(_p().modal).is_same(ride)
	_p().close_modal(ride)
	assert_object(_p().open_quest_log()).is_not_null()
	assert_object(_p().open_quest_log()).is_null()  # not twice


func test_a_hit_closes_it_but_a_dodged_one_does_not() -> void:
	_camp()
	var log: QuestLogView = _p().open_quest_log()
	_p().party.active_slot().dash.try_start(Vector2.RIGHT)
	_hit(_p(), 5.0)
	assert_bool(log.is_open()).is_true()
	_p().party.active_slot().dash.cancel()
	_hit(_p(), 5.0)
	assert_bool(log.is_open()).is_false()
	assert_bool(_p().has_modal()).is_false()


func test_something_taking_over_the_rig_closes_it() -> void:
	_camp()
	var log: QuestLogView = _p().open_quest_log()
	var walk: ScriptedWalk = ScriptedWalk.start(_p(), _p().global_position + Vector2(500, 0),
		1.0, _region())
	for i: int in 2:
		await get_tree().process_frame
	assert_bool(is_instance_valid(log) and log.is_open()).is_false()
	assert_object(_p().modal).is_same(walk)


func test_two_rigs_have_two_windows_and_one_followed_quest() -> void:
	_camp([&"a", &"b"], 2)
	_do(&"a", 1)
	_do(&"b", 1)
	var one: QuestLogView = _p(1).open_quest_log()
	var two: QuestLogView = _p(2).open_quest_log()
	assert_object(one.get_parent()).is_same(_p(1).get_node("HUD"))
	assert_object(two.get_parent()).is_same(_p(2).get_node("HUD"))
	two.move(1)
	two.follow()
	one.refresh()
	assert_int(one.selected).is_equal(0)
	assert_int(one.model.followed_index()).is_equal(1)
	_hit(_p(1), 5.0)
	assert_bool(one.is_open()).is_false()
	assert_bool(two.is_open()).is_true()


# --- the new step's text ---

func _idle(p: Player, seconds: float) -> void:
	for i: int in roundi(seconds / TICK):
		p.step(TICK, Vector2.ZERO, Vector2.ZERO, false)


func test_a_new_step_shows_once_for_four_seconds_on_both_screens() -> void:
	_camp([&"a", &"b"], 2)
	_do(&"a", 1)
	for i: int in [1, 2]:
		var p: Player = _p(i)
		_idle(p, 0.5)
		assert_bool(p.step_text.is_showing()).is_true()
		assert_str(p.step_text.text).is_equal("Step 2 of a.")
		_idle(p, 3.4)
		assert_bool(p.step_text.is_showing()).is_true()
		_idle(p, 0.2)
		assert_bool(p.step_text.is_showing()).is_false()
		_idle(p, 2.0)
		assert_bool(p.step_text.is_showing()).is_false()


func test_only_the_followed_quests_steps_show_and_its_end_shows_nothing() -> void:
	_camp()
	_do(&"a", 1)
	_idle(_p(), 5.0)
	_do(&"b", 1)
	_do(&"b", 2)
	_idle(_p(), 0.1)
	assert_bool(_p().step_text.is_showing()).is_false()
	_do(&"a", 2)
	_idle(_p(), 5.0)
	_do(&"a", 3)
	_idle(_p(), 0.1)
	assert_bool(_p().step_text.is_showing()).is_false()
	# b is followed now, by itself.
	assert_str(String(_gs.quests.followed())).is_equal("b")


func test_the_text_waits_for_a_menu_or_a_talk_to_end() -> void:
	_camp()
	var log: QuestLogView = _p().open_quest_log()
	_do(&"a", 1)
	_idle(_p(), 6.0)
	assert_bool(_p().step_text.is_showing()).is_false()
	log.close()
	_idle(_p(), 3.9)
	assert_bool(_p().step_text.is_showing()).is_true()
	_idle(_p(), 0.3)
	assert_bool(_p().step_text.is_showing()).is_false()


func test_the_longest_step_text_fits_under_the_notice_card() -> void:
	_camp()
	_p().show_step("Get three stamps on the slip, one after the other. ".repeat(4))
	for f: int in 3:
		_p().step(TICK, Vector2.ZERO, Vector2.ZERO, false)
		await get_tree().process_frame
	var box: Rect2 = _p().step_text.get_rect()
	assert_float(box.size.y).is_between(40.0, 120.0)
	assert_float(box.get_center().x).is_equal_approx(480.0, 1.0)
	assert_float(box.position.y).is_equal(StepText.TOP)
	_p().show_step("Short.")
	for f: int in 3:
		await get_tree().process_frame
	assert_float(_p().step_text.size.y).is_less(40.0)


func test_the_time_comes_from_the_tuning() -> void:
	_camp()
	Tuning.guide.step_text_time = 1.0
	_do(&"a", 1)
	_idle(_p(), 1.1)
	assert_bool(_p().step_text.is_showing()).is_false()
