extends GdUnitTestSuite
## Slice 3 chunk 8 (plan section 4.8): the quest system in play, in the Lab
## with a real GameState. The region's QuestDirector turns talks, quest
## areas, cleared clusters and bosses into events; GameState raises item and
## flag events; dialogue's advance_quest and set_flag run through
## QuestRules; rewards are paid once and saved; the recruit reward shows on
## the Party page; the Campfire Ledger has an Errands page; the Lab's
## three-stage errand runs end to end.
##
## Tests of 0.2 s or more (16 Dec 2026 timing) are in test/slow/quest_slow_test.gd;
## tools/test.sh dev leaves that folder out.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const O := QuestStageDef.Objective

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	_dir = create_temp_dir("quest_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	_host = auto_free(Node2D.new())
	add_child(_host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, _host)
	add_child(_router)


func after_test() -> void:
	SaveStoreTestHelper.remove_tree(_dir)


func _region() -> Region:
	return _router.current_region()


func _p1() -> Player:
	return _region().player(1)


## New Game, optionally with test quests instead of the catalog's, then the
## Lab.
func _lab(defs: Array = []) -> Region:
	_gs.new_game()
	if not defs.is_empty():
		var typed: Array[QuestDef] = []
		typed.assign(defs)
		_gs.set_quest_defs(typed)
	_router.start_game()
	_router.go_to(WorldMap.LAB, WorldMap.LAB_START_SPAWN)
	return _region()


func _on_disk() -> SaveData:
	return SaveStore.new(_dir).read().data


static func _stage(objective: QuestStageDef.Objective, target: StringName,
		text: String = "Do it.") -> QuestStageDef:
	return preload("res://test/unit/quest_rules_test.gd").stage(objective, target, text)


static func _quest(id: StringName, stages: Array[QuestStageDef]) -> QuestDef:
	return preload("res://test/unit/quest_rules_test.gd").quest(id, stages)


## A quest that starts on talking to [param npc] and then waits for
## [param objective] on [param target]; the second stage pays 1 Core.
func _two_step(npc: StringName, objective: QuestStageDef.Objective,
		target: StringName) -> QuestDef:
	var second := _stage(objective, target, "Second.")
	second.reward_cores = 1
	return _quest(&"q", [_stage(O.TALK, npc, "First."), second])


## A Talkable in the Lab running [param text] as its dialogue.
func _npc(npc_id: StringName, text: String) -> Talkable:
	var t := Talkable.new()
	t.npc_id = npc_id
	t.speaker_name = "Kettle"
	t.dialogue_resource = DialogueBox.manager().create_resource_from_text(text) as DialogueResource
	t.position = _p1().position + Vector2(0, -30)
	_region().add_child(t)
	_region().quest_director.wire_node(t)
	return t


## Talks to [param npc] as player 1 to the end of the conversation.
func _talk(npc: Talkable) -> void:
	var box: DialogueBox = npc.interact(_p1())
	assert_object(box).is_not_null()
	box.auto_step = false
	var ended: Array[bool] = []
	box.finished.connect(func() -> void: ended.append(true))
	for i: int in 60:
		if not ended.is_empty():
			break
		box.press_dash()
		box.press_interact()
		await get_tree().process_frame
	assert_array(ended).has_size(1)


func _menu() -> CampfireMenu:
	_region().campfire(WorldMap.LAB_CAMPFIRE).interact(_p1())
	return _p1().modal as CampfireMenu


func _errands() -> CampfireMenu:
	var menu: CampfireMenu = _menu()
	menu.select_item("Ledger")
	menu.choose()
	menu.select_item(CampfireMenu.ERRANDS_PAGE)
	menu.choose()
	return menu


# --- wiring ---

func test_every_region_has_a_quest_director_wired_to_the_game_state() -> void:
	var lab: Region = _lab()
	assert_object(lab.quest_director).is_not_null()
	assert_object(lab.quest_director.game_state).is_same(_gs)
	assert_object(lab.quest_director.get_parent()).is_same(lab)


func test_a_player_entering_a_quest_area_is_a_reach_event() -> void:
	var lab: Region = _lab([_two_step(&"a", O.REACH, &"lab_shelf")])
	_gs.quest_event(O.TALK, &"a")
	var shelf: QuestArea = lab.get_node("LabShelf") as QuestArea
	_p1().global_position = shelf.global_position
	for i: int in 4:
		await get_tree().physics_frame
	assert_bool(_gs.quests.state.is_done(&"q")).is_true()
	assert_int(_gs.wallet().cores).is_equal(1)


func test_a_cleared_cluster_is_a_clear_event() -> void:
	var lab: Region = _lab([_two_step(&"a", O.CLEAR, &"lab_patrol")])
	_gs.quest_event(O.TALK, &"a")
	var c := EncounterCluster.new()
	c.name = "lab_patrol"
	lab.add_child(c)
	lab.quest_director.wire_node(c)
	c.cluster_cleared.emit(c)
	assert_bool(_gs.quests.state.is_done(&"q")).is_true()


func test_advance_quest_in_dialogue_runs_through_quest_rules_and_pays() -> void:
	var pay := _stage(O.REACH, &"never", "Get it.")
	pay.reward_cores = 2
	_lab([_quest(&"q", [pay, _stage(O.TALK, &"never_npc", "Then.")])])
	var npc: Talkable = _npc(&"kettle",
		"~ start\ndo advance_quest(\"q\")\ndo advance_quest(\"q\")\nKettle: Done.\n=> END\n")
	await _talk(npc)
	# The first call starts it (nothing paid), the second completes stage 0.
	assert_int(_gs.quests.state.stage(&"q")).is_equal(1)
	assert_int(_gs.wallet().cores).is_equal(2)
	assert_int(_on_disk().wallet.cores).is_equal(2)


# --- rewards in play ---

func test_rewards_are_paid_once_across_a_quit_and_continue() -> void:
	_lab([_two_step(&"a", O.REACH, &"lab_shelf")])
	_gs.quest_event(O.TALK, &"a")
	_gs.quest_event(O.REACH, &"lab_shelf")
	assert_int(_gs.wallet().cores).is_equal(1)
	assert_bool(_gs.continue_game()).is_true()
	_gs.quest_event(O.TALK, &"a")
	_gs.quest_event(O.REACH, &"lab_shelf")
	assert_bool(_gs.advance_quest(&"q")).is_false()
	assert_int(_gs.wallet().cores).is_equal(1)
	assert_int(_on_disk().wallet.cores).is_equal(1)


func test_the_lab_clerk_dialogue_answers_for_every_hero() -> void:
	var res: DialogueResource = load("res://dialogue/lab_errand.dialogue") as DialogueResource
	for hero: String in ["brute", "gunslinger", "vampire"]:
		var data := SaveData.new()
		var ctx := DialogueContext.make(hero, data)
		var line: DialogueLine = await DialogueBox.manager().get_next_dialogue_line(
			res, "start", [ctx])
		var speakers: Array[String] = []
		while line != null:
			speakers.append(line.character)
			line = await DialogueBox.manager().get_next_dialogue_line(res, line.next_id, [ctx])
		assert_array(speakers).contains([hero.capitalize()])


func test_the_f2_overlay_shows_the_active_quest_stage() -> void:
	var lab: Region = _lab()
	var overlay: Node = lab.get_node("DebugOverlay")
	assert_bool(overlay.call(&"lines").any(func(l: String) -> bool: return l.begins_with("Quests:"))).is_false()
	_gs.quest_event(O.TALK, &"lab_clerk")
	assert_array(overlay.call(&"lines")).contains(["Quests: quest_lab_errand 2/3"])


class _FakeBoss:
	extends Node
	signal defeated(boss_id: StringName)
