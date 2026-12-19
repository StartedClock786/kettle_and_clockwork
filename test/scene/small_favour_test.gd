extends GdUnitTestSuite
## Slice 4 chunk 16 (plan section 4.8 quest 11, chunk 16 tests): *Just One
## Small Favour*, Part 1, in a small region built in code, with a real
## GameState. Covered: Ambrose's talk starts the quest; it runs his show
## title only while a pebble he has not seen is held during the pebbles
## stage; a show happens when the talk ends, before its TALK event: three
## refusals ("FAR TOO AMBITIOUS"), then the fourth accepted ("PERFECT."),
## the first one shown, whichever order; that same talk ends the quest with
## the keepsake; then he walks off and is gone, and a region loaded after
## has no Ambrose. A pebble lies only while the pebbles stage runs and is
## not held.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const O := QuestStageDef.Objective
const FAR: Vector2 = Vector2(900, 460)

var _dir: String
var _gs: Node
var _region: Region
var _ambrose: Ambrose
var _pebble: QuestProp


func before_test() -> void:
	_dir = create_temp_dir("small_favour_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	_gs.new_game()


func after_test() -> void:
	SaveStoreTestHelper.remove_tree(_dir)


func _build() -> Region:
	var r := Region.new()
	r.name = "Region"
	r.region_id = &"citadel"
	r.is_combat_region = true
	r.cols = 30
	r.rows = 16
	r.game_state = _gs
	var ground := TileMapLayer.new()
	ground.name = "Ground"
	r.add_child(ground)
	_ambrose = Ambrose.new()
	_ambrose.name = "Ambrose"
	_ambrose.position = Vector2(300, 200)
	r.add_child(_ambrose)
	_pebble = QuestProp.new()
	_pebble.name = "Pebble1"
	_pebble.item_id = SmallFavour.PEBBLES[0]
	_pebble.quest_id = SmallFavour.QUEST
	_pebble.stage = SmallFavour.PEBBLES_STAGE
	_pebble.label = "Pebble"
	_pebble.position = Vector2(600, 200)
	r.add_child(_pebble)
	add_child(r)
	auto_free(r)
	_region = r
	for p: Player in r.players():
		p.position = FAR
		p.set_physics_process(false)
	return r


func _settle() -> void:
	await get_tree().process_frame
	await get_tree().process_frame


func _p() -> Player:
	return _region.player(1)


func _stage() -> int:
	return SmallFavour.stage(_gs.data)


func _ctx() -> DialogueContext:
	return DialogueContext.for_player(_p(), _gs.data)


## A talk with him ends, after showing [param which] (as his interact
## would have picked it).
func _talk(which: int = -1) -> void:
	_ambrose.showing = which
	_ambrose.call(&"_on_finished", _p())


func _hold(ids: Array) -> void:
	for i: int in ids:
		if not _gs.data.key_items.has(SmallFavour.PEBBLES[i]):
			_gs.data.key_items.append(SmallFavour.PEBBLES[i])


func test_his_talk_starts_the_quest() -> void:
	_build()
	await _settle()
	assert_str(_ambrose.title_for(_ctx())).is_equal("ambrose")
	_talk()
	assert_int(_stage()).is_equal(SmallFavour.PEBBLES_STAGE)
	assert_str(_ambrose.title_for(_ctx())).is_equal("ambrose")


func test_his_show_title_only_with_an_unseen_pebble_in_the_pebbles_stage() -> void:
	_hold([2])
	_build()
	await _settle()
	assert_str(_ambrose.title_for(_ctx())).is_equal("ambrose")
	_talk()
	assert_str(_ambrose.title_for(_ctx())).is_equal(Ambrose.SHOW_TITLE)
	_talk(SmallFavour.next_pebble(_gs.data))
	assert_str(_ambrose.title_for(_ctx())).is_equal("ambrose")


func test_three_refusals_then_the_first_shown_and_the_same_talk_ends_it() -> void:
	for order: Array in [[0, 1, 2, 3], [3, 1, 0, 2], [2, 3, 1, 0]]:
		before_test()
		_build()
		await _settle()
		_talk()
		_hold([0, 1, 2, 3])
		_ambrose.set_process(false)
		for i: int in 3:
			_talk(order[i])
			assert_int(_ambrose.last_result).is_equal(PebbleShow.Result.REFUSED)
			assert_str(_ambrose.last_stamp.text).is_equal("FAR TOO AMBITIOUS")
			assert_int(_stage()).is_equal(SmallFavour.PEBBLES_STAGE)
		_talk(order[3])
		assert_int(_ambrose.last_result).is_equal(PebbleShow.Result.ACCEPTED)
		assert_str(_ambrose.last_stamp.text).is_equal("PERFECT.")
		assert_int(SmallFavour.accepted(_gs.data)).is_equal(order[0])
		assert_bool(SmallFavour.is_done(_gs.data)).is_true()
		assert_bool(_gs.data.key_items.has(SmallFavour.KEEPSAKE)).is_true()
		for id: StringName in SmallFavour.PEBBLES:
			assert_bool(_gs.data.key_items.has(id)).is_false()
		assert_int(_gs.data.wallet.cores).is_equal(0)
		_region.free()


func test_once_done_he_walks_off_and_a_later_load_has_no_ambrose() -> void:
	_build()
	await _settle()
	_gs.data.quests[SmallFavour.QUEST] = {"stage": SmallFavour.STAGE_COUNT, "done": true}
	_ambrose.set_process(false)
	_ambrose.step(0.1)
	assert_bool(_ambrose.leaving).is_true()
	assert_bool(_ambrose.is_in_group(&"interactables")).is_false()
	assert_object(_ambrose.interact(_p())).is_null()
	var a: Ambrose = _ambrose
	for i: int in 200:
		if a.is_queued_for_deletion():
			break
		a.step(0.05)
	assert_bool(a.is_queued_for_deletion()).is_true()
	_region.free()
	_build()
	await _settle()
	assert_bool(not is_instance_valid(_ambrose) or _ambrose.is_queued_for_deletion()).is_true()


func test_a_pebble_lies_only_during_the_pebbles_stage_until_picked_up() -> void:
	_build()
	await _settle()
	_pebble.refresh()
	assert_bool(_pebble.visible).is_false()
	_talk()
	_pebble.refresh()
	assert_bool(_pebble.visible).is_true()
	assert_int(_pebble.interact(_p())).is_equal(PropRules.Pick.TAKEN)
	assert_bool(_gs.data.key_items.has(SmallFavour.PEBBLES[0])).is_true()
	assert_bool(_pebble.visible).is_false()
	_gs.data.quests[SmallFavour.QUEST] = {"stage": SmallFavour.RETURN_STAGE, "done": false}
	_gs.data.key_items.erase(SmallFavour.PEBBLES[0])
	_pebble.refresh()
	assert_bool(_pebble.visible).is_false()
