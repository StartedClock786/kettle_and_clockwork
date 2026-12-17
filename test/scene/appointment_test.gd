extends GdUnitTestSuite
## Slice 3 chunk 12 (plan section 4.10): the Appointment Slip in play, in the
## Lab with a real GameState. The gate clerk issues the slip and his line
## changes with the stamp count; with three stamps he takes the slip and the
## Lab Keep's gate opens for good (saved, open again after Continue); no
## fourth stamp; F1's +1 Stamp and the F2 stamps line.
##
## Slice 4 chunk 8: the Lab's three stand-in notaries are gone (the Citadel's
## stamp quests stamp the slip; plan section 2); the Lab's stamps come from
## F1's +1 Stamp, through the quests.
##
## Tests of 0.2 s or more (16 Dec 2026 timing) are in test/slow/appointment_slow_test.gd;
## tools/test.sh dev leaves that folder out.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	_dir = create_temp_dir("appointment_%d" % Time.get_ticks_usec())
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


func _lab() -> Region:
	_gs.new_game()
	_router.start_game()
	_router.go_to(WorldMap.LAB, WorldMap.LAB_START_SPAWN)
	return _region()


func _on_disk() -> SaveData:
	return SaveStore.new(_dir).read().data


func _gate() -> TaxOfficeGate:
	return _region().get_node("LabKeepGate") as TaxOfficeGate


func _clerk() -> Talkable:
	return _region().get_node("LabGateClerk") as Talkable


func _panel() -> TuningPanel:
	return _region().get_node("TuningPanel") as TuningPanel


## Talks to [param npc] as player 1 to the end. Returns the lines shown.
func _talk(npc: Talkable) -> Array[String]:
	_p1().global_position = npc.global_position + Vector2(0, 24)
	var box: DialogueBox = npc.interact(_p1())
	assert_object(box).is_not_null()
	box.auto_step = false
	var lines: Array[String] = []
	if box.line != null:
		lines.append(box.full_text())
	box.line_shown.connect(func(_c: String, text: String) -> void: lines.append(text))
	var ended: Array[bool] = []
	box.finished.connect(func() -> void: ended.append(true))
	for i: int in 80:
		if not ended.is_empty():
			break
		box.press_dash()
		box.press_interact()
		await get_tree().process_frame
	assert_array(ended).has_size(1)
	return lines


## True when a world body covers [param at].
func _wall_at(at: Vector2) -> bool:
	var q := PhysicsPointQueryParameters2D.new()
	q.position = at
	q.collision_mask = CollisionLayers.WORLD
	q.collide_with_bodies = true
	q.collide_with_areas = false
	return not _region().get_world_2d().direct_space_state.intersect_point(q).is_empty()


func _menu_errands() -> Array[String]:
	_region().campfire(WorldMap.LAB_CAMPFIRE).interact(_p1())
	var menu: CampfireMenu = _p1().modal as CampfireMenu
	menu.select_item("Ledger")
	menu.choose()
	menu.select_item(CampfireMenu.ERRANDS_PAGE)
	menu.choose()
	var lines: Array[String] = menu.info_lines()
	menu.close()
	return lines


# --- the Lab's pieces ---

func test_the_lab_has_no_notary_any_more() -> void:
	var lab: Region = _lab()
	for node_name: String in ["NotaryBakersRow", "NotaryBureauTerrace", "NotaryGildedHeights"]:
		assert_object(lab.get_node_or_null(node_name)).override_failure_message(node_name).is_null()
	assert_array(get_tree().get_nodes_in_group(&"temporary_stand_in")).is_empty()


func test_the_clerk_stands_outside_the_closed_gate() -> void:
	_lab()
	var clerk: Talkable = _clerk()
	assert_str(String(clerk.npc_id)).is_equal("tax_clerk")
	assert_float(clerk.global_position.y).is_greater(_gate().global_position.y)
	assert_bool(_gate().is_open()).is_false()
	assert_bool(_gate().is_blocking()).is_true()
	assert_bool(_gate().is_in_group(&"poi")).is_true()


func test_a_stamp_before_the_clerk_hands_over_the_slip() -> void:
	_lab()
	assert_str(String(_panel().add_stamp())).is_equal("debug_1")
	assert_array(_gs.data.stamps).is_equal([&"debug_1"])
	assert_array(_gs.data.key_items).is_equal([StampBook.SLIP])


func test_there_is_no_fourth_stamp() -> void:
	_lab()
	var panel: TuningPanel = _panel()
	panel.add_stamp()
	panel.add_stamp()
	panel.add_stamp()
	assert_str(String(panel.add_stamp())).is_equal("")
	assert_array(_gs.data.stamps).is_equal([&"debug_1", &"debug_2", &"debug_3"])
	var lines: Array[String] = await _talk(_clerk())
	assert_str(lines[0]).contains("Three stamps")


func test_the_slip_goes_only_to_the_save_never_to_a_rig() -> void:
	# 2P-readiness: the slip and its stamps are shared (one save). Player 2
	# asks the clerk for it.
	_gs.player_count = 2
	_lab()
	var p2: Player = _region().player(2)
	assert_object(p2).is_not_null()
	_p1().global_position = _clerk().global_position
	var box: DialogueBox = _clerk().interact(p2)
	assert_object(box.player).is_same(p2)
	assert_bool(_p1().has_modal()).is_false()
	box.auto_step = false
	var ended: Array[bool] = []
	box.finished.connect(func() -> void: ended.append(true))
	for i: int in 80:
		if not ended.is_empty():
			break
		box.press_dash()
		box.press_interact()
		await get_tree().process_frame
	assert_array(ended).has_size(1)
	assert_array(_gs.data.key_items).is_equal([StampBook.SLIP])
	assert_bool(_gs.data.flag(StampBook.ISSUED_FLAG)).is_true()
	_panel().add_stamp()
	assert_array(_gs.data.stamps).is_equal([&"debug_1"])
