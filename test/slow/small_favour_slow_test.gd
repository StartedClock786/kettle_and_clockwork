extends GdUnitTestSuite
## Slice 4 chunk 16 (plan section 4.8 quest 11, chunk 16 tests): *Just One
## Small Favour*, Part 1, in the real Citadel through the real router and
## real talks. Ambrose stands in the Baker's Row market by day; the four
## pebbles lie at their spots (two in Baker's Row, two on the Wharf) only
## while the pebbles stage runs; the whole quest by real talks: three
## refusals, the fourth accepted (the first one shown), the keepsake, no
## Core; he walks off; quitting and continuing at each stage restores the
## identical state, and a city loaded after has no Ambrose.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const QUEST: StringName = SmallFavour.QUEST

var _dirs: Array[String] = []
var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	_dir = create_temp_dir("small_favour_slow_%d" % Time.get_ticks_usec())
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


func _p() -> Player:
	return _region().player(1)


func _on_disk() -> SaveData:
	return SaveStore.new(_dir).read().data


func _citadel() -> Region:
	_router.go_to(WorldMap.CITADEL, &"edmunds_bakery_door")
	return _region()


func _node(path: String) -> Node:
	return _region().get_node_or_null(path)


func _ambrose() -> Ambrose:
	return _node("Ambrose") as Ambrose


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


func _quit_and_continue() -> void:
	var before: Dictionary = SaveCodec.to_dict(_gs.data)
	assert_object(SaveCodec.to_dict(_on_disk())).is_equal(before)
	_gs.end_game()
	assert_bool(_gs.continue_game()).is_true()
	assert_object(SaveCodec.to_dict(_gs.data)).is_equal(before)


static func _has(lines: Array[String], part: String) -> bool:
	return lines.any(func(l: String) -> bool: return l.contains(part))


func test_the_city_has_ambrose_by_day_and_the_four_pebbles() -> void:
	_citadel()
	var a: Ambrose = _ambrose()
	assert_object(a).is_not_null()
	assert_vector(a.global_position).is_equal(SmallFavour.AMBROSE_SPOT)
	assert_int(PhaseOnly.of(a).when).is_equal(DayPhase.Show.DAY)
	var districts: Array[StringName] = [&"bakers_row", &"bakers_row", &"wharf", &"wharf"]
	for i: int in 4:
		var p: QuestProp = _node("Pebble%d" % (i + 1)) as QuestProp
		assert_object(p).is_not_null()
		assert_vector(p.global_position).is_equal(SmallFavour.PEBBLE_SPOTS[i])
		assert_str(String(p.item_id)).is_equal(String(SmallFavour.PEBBLES[i]))
		assert_str(String(p.quest_id)).is_equal(String(QUEST))
		assert_int(p.stage).is_equal(SmallFavour.PEBBLES_STAGE)
		assert_str(String(_district_of(p.global_position))).is_equal(String(districts[i]))
		assert_bool(p.is_showing()).is_false()


func _district_of(at: Vector2) -> StringName:
	for d: District in _region().districts():
		if d.contains(at):
			return d.district_id
	return &""


func test_the_whole_favour_by_real_talks_and_saves_at_every_step() -> void:
	_citadel()
	var a: Ambrose = _ambrose()
	var lines: Array[String] = await _talk(a)
	assert_bool(_has(lines, "Just one small favour")).is_true()
	assert_int(_gs.quests.state.stage(QUEST)).is_equal(SmallFavour.PEBBLES_STAGE)
	_quit_and_continue()
	_citadel()
	a = _ambrose()
	var order: Array[int] = [2, 0, 3, 1]
	for i: int in 4:
		var pebble: QuestProp = _node("Pebble%d" % (order[i] + 1)) as QuestProp
		assert_bool(pebble.is_showing()).is_true()
		_p().global_position = pebble.global_position
		assert_int(pebble.interact(_p())).is_equal(PropRules.Pick.TAKEN)
		lines = await _talk(a)
		if i < 3:
			assert_bool(_has(lines, "Far too ambitious.")).is_true()
			assert_int(_gs.data.counter(SmallFavour.SHOWN)).is_equal(i + 1)
			_quit_and_continue()
			_citadel()
			a = _ambrose()
		else:
			assert_bool(_has(lines, "Perfect.")).is_true()
			assert_bool(_has(lines, "keepsake")).is_true()
	assert_bool(SmallFavour.is_done(_gs.data)).is_true()
	assert_int(SmallFavour.accepted(_gs.data)).is_equal(2)
	assert_bool(_gs.data.key_items.has(SmallFavour.KEEPSAKE)).is_true()
	assert_bool(_gs.data.flag(SmallFavour.DONE_FLAG)).is_true()
	assert_int(_gs.wallet().cores).is_equal(0)
	assert_bool(_on_disk().key_items.has(SmallFavour.KEEPSAKE)).is_true()
	# He walks off.
	await get_tree().process_frame
	assert_bool(a.leaving).is_true()
	_quit_and_continue()
	_citadel()
	var gone: Ambrose = _ambrose()
	assert_bool(gone == null or gone.is_queued_for_deletion()).is_true()
