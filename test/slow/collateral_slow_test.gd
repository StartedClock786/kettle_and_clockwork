extends GdUnitTestSuite
## Slice 4 chunk 6, the slow half of collateral_test.gd (test/scene): the
## whole of *Collateral* through real talks in the real Citadel and Ward,
## once per choice, with a quit and continue at every stage (the identical
## state comes back each time); Ivy walks out and her window stays empty;
## the return pays 1 Core either way. A full slip gets no stamp and the
## quest still ends with its Core.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const QUEST: StringName = Collateral.QUEST

var _dirs: Array[String] = []
var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	_dir = create_temp_dir("collateral_%d" % Time.get_ticks_usec())
	_dirs.append(_dir)
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	_host = auto_free(Node2D.new())
	add_child(_host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, _host)
	add_child(_router)
	_gs.new_game()
	_router.start_game()


func after() -> void:
	for dir: String in _dirs:
		SaveStoreTestHelper.remove_tree(dir)


func _region() -> Region:
	return _router.current_region() as Region


func _p(index: int = 1) -> Player:
	return _region().player(index)


func _on_disk() -> SaveData:
	return SaveStore.new(_dir).read().data


func _stage() -> int:
	return _gs.quests.state.stage(QUEST)


func _citadel() -> Region:
	_router.go_to(WorldMap.CITADEL, &"edmunds_bakery_door")
	return _region()


func _ward() -> Region:
	_router.go_to(Collateral.WARD, &"door")
	var ivy: WardIvy = _ivy()
	if ivy != null:
		ivy.auto_step = false
	return _region()


func _edmund() -> Edmund:
	return _region().get_node_or_null("Edmund") as Edmund


func _ivy() -> WardIvy:
	return _region().get_node_or_null("WardIvy") as WardIvy


func _matron() -> WardMatron:
	return _region().get_node_or_null("WardMatron") as WardMatron


func _ledger() -> WardLedger:
	return _region().get_node_or_null("WardLedger") as WardLedger


## Talks to [param npc] as player 1 to the end, taking choice [param pick].
func _talk(npc: Talkable, pick: int = 0) -> Array[String]:
	_p().global_position = npc.global_position + Vector2(0, 30)
	var box: DialogueBox = npc.interact(_p())
	assert_object(box).override_failure_message("no box from %s" % npc.name).is_not_null()
	if box == null:
		return []
	box.auto_step = false
	var lines: Array[String] = []
	if box.line != null:
		lines.append(box.full_text())
	box.line_shown.connect(func(_c: String, text: String) -> void: lines.append(text))
	var ended: Array[bool] = []
	box.finished.connect(func() -> void: ended.append(true))
	for i: int in 200:
		if not ended.is_empty():
			break
		box.press_dash()
		if box.is_choosing():
			box.select(pick)
		box.press_interact()
		await get_tree().process_frame
	assert_array(ended).has_size(1)
	return lines


## Quits and continues: the live save must equal the file, and stays equal
## after the reload.
func _quit_and_continue() -> void:
	var before: Dictionary = SaveCodec.to_dict(_gs.data)
	assert_object(SaveCodec.to_dict(_on_disk())).is_equal(before)
	_gs.end_game()
	assert_bool(_gs.continue_game()).is_true()
	assert_object(SaveCodec.to_dict(_gs.data)).is_equal(before)


func _walk_ivy_out() -> void:
	var ivy: WardIvy = _ivy()
	for i: int in 200:
		ivy.tick(0.1)
		if ivy.is_gone():
			break


# --- the quest through real talks, quit and continue at every stage ---

func _run_whole_quest(pick: int) -> void:
	# Stage 0: Edmund hands over the loaf.
	_citadel()
	var lines: Array[String] = await _talk(_edmund())
	assert_bool(lines.has("Would you take this to the Collateral Ward? For a girl named Ivy.")).is_true()
	assert_int(_stage()).is_equal(Collateral.WARD_STAGE)
	assert_array(_gs.data.key_items).contains([Collateral.LOAF])
	assert_int(_gs.data.wallet.cores).is_equal(0)
	_quit_and_continue()
	# Ivy before the Matron moves nothing.
	_ward()
	await _talk(_ivy())
	assert_int(_stage()).is_equal(Collateral.WARD_STAGE)
	assert_bool(_ivy().at_window()).is_true()
	# Stage 1: the Matron reads the ledger.
	await _talk(_matron())
	assert_int(_stage()).is_equal(Collateral.WINDOW_STAGE)
	_quit_and_continue()
	_ward()
	assert_bool(_ivy().at_window()).is_true()
	# Stage 2: Ivy. The stamp, the loaf, and she walks out.
	lines = await _talk(_ivy())
	assert_bool(lines.has("PAID. *THUNK.*")).is_true()
	assert_int(_stage()).is_equal(Collateral.RETURN_STAGE)
	assert_array(_gs.data.stamps).is_equal([&"collateral"] as Array[StringName])
	assert_array(_gs.data.key_items).not_contains([Collateral.LOAF])
	assert_array(_gs.data.key_items).contains([StampBook.SLIP])
	assert_bool(_gs.data.flag(Collateral.LEFT_FLAG)).is_true()
	_ivy().tick(0.1)
	assert_int(_ivy().state).is_equal(WardIvy.State.WALKING_OUT)
	assert_bool(_ivy().is_in_group(&"interactables")).is_false()
	assert_object(_ivy().interact(_p())).is_null()
	_walk_ivy_out()
	assert_bool(_ivy().is_gone()).is_true()
	var exit: Node2D = _region().get_node("ExitGate") as Node2D
	assert_vector(_ivy().global_position + _ivy().body_offset).is_equal(exit.global_position)
	_quit_and_continue()
	# Her window stays empty after a reload.
	_ward()
	assert_bool(_ivy().is_gone()).is_true()
	assert_bool(_ivy().is_in_group(&"interactables")).is_false()
	assert_object(_ivy().interact(_p())).is_null()
	# Stage 3: back to Edmund, the choice, the Core.
	_citadel()
	lines = await _talk(_edmund(), pick)
	assert_str(lines[-1]).contains("For when she came home.")
	assert_bool(_gs.quests.state.is_done(QUEST)).is_true()
	assert_int(_gs.data.wallet.cores).is_equal(1)
	assert_str(String(Collateral.choice(_gs.data))).is_equal(String(Collateral.OPTIONS[pick]))
	_quit_and_continue()
	# Talking to him again gives nothing more.
	_citadel()
	await _talk(_edmund())
	assert_int(_gs.data.wallet.cores).is_equal(1)
	assert_array(_gs.data.stamps).has_size(1)


func test_the_whole_quest_telling_edmund() -> void:
	await _run_whole_quest(0)


func test_the_whole_quest_not_telling_edmund_pays_the_same() -> void:
	await _run_whole_quest(1)


func test_the_stamp_waits_for_room_a_full_slip_still_finishes_the_quest() -> void:
	for i: int in 3:
		_gs.quests.give_stamp(StringName("debug_%d" % (i + 1)))
	assert_int(_gs.data.stamps.size()).is_equal(3)
	_citadel()
	await _talk(_edmund())
	_ward()
	await _talk(_matron())
	await _talk(_ivy())
	assert_int(_stage()).is_equal(Collateral.RETURN_STAGE)
	assert_array(_gs.data.stamps).not_contains([&"collateral"])
	assert_int(_gs.data.stamps.size()).is_equal(3)
	_citadel()
	await _talk(_edmund())
	assert_bool(_gs.quests.state.is_done(QUEST)).is_true()
	assert_int(_gs.data.wallet.cores).is_equal(1)
