extends GdUnitTestSuite
## The "?" over quest givers in play (Slice 5.5 plan section 2 row 17).

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")

var _dir: String
var _gs: Node
var _router: Node


func before_test() -> void:
	_dir = create_temp_dir("quest_mark_%d" % Time.get_ticks_usec())
	var host: Node2D = auto_free(Node2D.new())
	add_child(host)
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, host)
	add_child(_router)
	_gs.new_game()


func after_test() -> void:
	SaveStoreTestHelper.remove_tree(_dir)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


## The npc ids with a "?" you can see in this scene, sorted.
func _marked() -> Array[String]:
	var out: Array[String] = []
	for node: Node in _router.current_region().find_children("*", "Area2D", true, false):
		var t: Talkable = node as Talkable
		if t != null and t.quest_mark != null and t.quest_mark.is_visible_in_tree():
			out.append(String(t.npc_id))
	out.sort()
	return out


func _go(scene: StringName, spawn: StringName) -> void:
	_router.start_game()
	_router.go_to(scene, spawn)
	await _frames(3)


func test_a_new_game_marks_the_citadels_givers_by_day() -> void:
	await _go(WorldMap.CITADEL, WorldMap.CITADEL_ENTRY_SPAWN)
	assert_array(_marked()).is_equal(
		["agnes", "ambrose", "dimble", "dossie", "edmund", "reaper", "tax_clerk"])


func test_by_night_only_those_who_are_there_are_marked() -> void:
	_gs.data.time_phase = DayPhase.NIGHT
	var r := RegionState.new()
	r.tobin_kill = 34
	_gs.data.regions[&"citadel"] = r
	_gs.data.set_flag(QuestGate.standin_flag(&"necromancer"), true)
	await _go(WorldMap.CITADEL, WorldMap.CITADEL_ENTRY_SPAWN)
	# Mortimer's quest can start too, but he only knocks.
	assert_bool(_gs.quests.can_start(SkeletonCloset.QUEST)).is_true()
	assert_array(_marked()).is_equal(["agnes", "nell", "tax_clerk"])


func test_the_mark_goes_while_they_talk_and_stays_gone() -> void:
	await _go(WorldMap.LAB, WorldMap.LAB_START_SPAWN)
	var clerk: Talkable = _router.current_region().get_node("LabClerk") as Talkable
	assert_bool(clerk.quest_mark.visible).is_true()
	var p: Player = _router.current_region().player(1)
	p.global_position = clerk.global_position + Vector2(0, 30)
	var box: DialogueBox = clerk.interact(p)
	await _frames(2)
	assert_bool(clerk.quest_mark.visible).is_false()
	box.auto_step = false
	for i: int in 80:
		if not clerk.is_talking():
			break
		box.press_dash()
		box.press_interact()
		await get_tree().process_frame
	await _frames(2)
	assert_bool(_gs.quests.state.is_started(&"quest_lab_errand")).is_true()
	assert_bool(clerk.quest_mark.visible).is_false()


func test_a_bubble_takes_the_marks_place() -> void:
	await _go(WorldMap.LAB, WorldMap.LAB_START_SPAWN)
	var clerk: Talkable = _router.current_region().get_node("LabClerk") as Talkable
	var bubble := SpeechBubble.new()
	clerk.add_child(bubble)
	bubble.say("Kettle!", 5.0)
	await _frames(2)
	assert_bool(clerk.quest_mark.visible).is_false()
	bubble.hide()
	await _frames(2)
	assert_bool(clerk.quest_mark.visible).is_true()
