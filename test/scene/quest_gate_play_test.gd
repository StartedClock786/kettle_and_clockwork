extends GdUnitTestSuite
## Slice 4 chunk 3 (plan section 2, section 3 rules 2 and 3) in play, in the
## Lab with a real GameState: a giver whose quest cannot start plays its
## "not now" title; F1's stand-in heroes open a hero-locked quest without
## joining the roster or the party; Pretend active changes the dialogue's
## hero and hero-only checks, not the body, the party or the save; the Lab
## Clerk's second errand runs end to end; a guarded prop waits for its
## cluster; a quest enemy counts for nothing and is gone after a rest
## unless its stage still runs; dialogue's choices set one flag.
##
## Tests of 0.2 s or more (16 Dec 2026 timing) are in test/slow/quest_gate_play_slow_test.gd;
## tools/test.sh dev leaves that folder out.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const O := QuestStageDef.Objective
const H := preload("res://test/unit/quest_rules_test.gd")
const STANCE: StringName = &"quest_lab_stance"
const ERRAND: StringName = &"quest_lab_errand"

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	_dir = create_temp_dir("quest_gate_%d" % Time.get_ticks_usec())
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


func _lab(defs: Array = []) -> Region:
	_gs.new_game()
	if not defs.is_empty():
		var typed: Array[QuestDef] = []
		typed.assign(defs)
		_gs.set_quest_defs(typed)
	_router.start_game()
	_router.go_to(WorldMap.LAB, WorldMap.LAB_START_SPAWN)
	return _region()


func _panel() -> TuningPanel:
	return _region().get_node("TuningPanel") as TuningPanel


func _on_disk() -> SaveData:
	return SaveStore.new(_dir).read().data


## Talks to [param npc] as player 1 to the end; returns every line shown.
func _talk(npc: Talkable) -> Array[String]:
	_p1().global_position = npc.global_position + Vector2(0, 30)
	var box: DialogueBox = npc.interact(_p1())
	assert_object(box).is_not_null()
	box.auto_step = false
	var lines: Array[String] = []
	var ended: Array[bool] = []
	box.finished.connect(func() -> void: ended.append(true))
	for i: int in 80:
		if not ended.is_empty():
			break
		if box.line != null:
			var l: String = "%s: %s" % [box.line.character, box.line.text]
			if lines.is_empty() or lines[-1] != l:
				lines.append(l)
		box.press_dash()
		box.press_interact()
		await get_tree().process_frame
	assert_array(ended).has_size(1)
	return lines


func _clerk() -> Talkable:
	return _region().get_node("LabClerk") as Talkable


func _dummy() -> Talkable:
	return _region().get_node("LabStanceDummy") as Talkable


## The Lab errand already done (as after its last stage).
func _errand_done() -> void:
	_gs.data.quests[ERRAND] = {"stage": 3, "done": true}
	_gs.data.set_flag(&"lab_errand_done", true)


func test_the_stand_in_buttons_never_touch_the_roster_or_party() -> void:
	_lab()
	for hero: StringName in QuestGate.STANDIN_HEROES:
		assert_bool(_panel().recruit_standin(hero)).is_true()
		assert_bool(_panel().recruit_standin(hero)).is_false()
		assert_bool(_gs.quest_gate().is_recruited(hero)).is_true()
	assert_array(_gs.data.roster).is_equal(SaveData.STARTER_HEROES)
	assert_array(_gs.data.party).is_equal(SaveData.STARTER_HEROES)
	assert_bool(_panel().recruit_standin(&"vampire")).is_false()
	assert_object(_panel().standin_buttons.get(&"engineer")).is_not_null()


# --- guarded props ---

func _prop_quest() -> QuestDef:
	var hunt := QuestStageDef.new()
	hunt.objective = O.HAVE_ALL
	hunt.target_items = [&"jam", &"cabbage"]
	hunt.short_text = "Find the jam and the cabbage."
	return H.quest(&"props", [H.stage(O.TALK, &"giver"), hunt, H.stage(O.TALK, &"giver", "Back.")])


func _prop(item: StringName, guard: StringName) -> QuestProp:
	var p := QuestProp.new()
	p.item_id = item
	p.quest_id = &"props"
	p.stage = 1
	p.guard_cluster = guard
	p.position = _p1().position + Vector2(40, 0)
	_region().add_child(p)
	return p


# --- quest enemies ---

func _quest_walker(quest_id: StringName, stage: int) -> Enemy:
	var e: Enemy = (load("res://scenes/walker.tscn") as PackedScene).instantiate() as Enemy
	e.quest_enemy = quest_id != &""
	e.quest_id = quest_id
	e.quest_stage = stage
	e.position = _p1().position + Vector2(300, 0)
	_region().add_child(e)
	return e


## The Test Field (a combat region with a loot director).
func _field() -> Region:
	_gs.new_game()
	_router.start_game()
	_router.go_to(WorldMap.TEST_FIELD, WorldMap.TEST_FIELD_ENTRY_SPAWN)
	assert_object(_region().loot_director()).is_not_null()
	return _region()
