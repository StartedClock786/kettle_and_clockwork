extends GdUnitTestSuite
## Slice 3 chunk 12 (plan section 4.10): the Appointment Slip in play, in the
## Lab with a real GameState. Three stand-in notaries (one per Lab district,
## tagged) each stamp once; the gate clerk issues the slip and his line
## changes with the stamp count; with three stamps he takes the slip and the
## Lab Keep's gate opens for good (saved, open again after Continue); a
## notary stamps no fourth time; F1's +1 Stamp and the F2 stamps line.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const NOTARY_NODES: Array[String] = ["NotaryBakersRow", "NotaryBureauTerrace", "NotaryGildedHeights"]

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


func _notary(node_name: String) -> StandInNotary:
	return _region().get_node(node_name) as StandInNotary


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

func test_the_lab_has_three_notaries_in_three_different_districts() -> void:
	var lab: Region = _lab()
	var districts: Dictionary = {}
	for node_name: String in NOTARY_NODES:
		var n: StandInNotary = _notary(node_name)
		assert_object(n).override_failure_message(node_name).is_not_null()
		assert_bool(n.is_in_group(StandInNotary.TAG)).is_true()
		assert_bool(n.is_in_group(&"poi")).is_true()
		assert_str(String(n.npc_id)).is_equal(String(n.stamp_source))
		for d: District in lab.districts():
			if d.rect.has_point(n.global_position):
				districts[d.district_id] = true
				break
	assert_int(districts.size()).is_equal(3)


func test_the_clerk_stands_outside_the_closed_gate() -> void:
	_lab()
	var clerk: Talkable = _clerk()
	assert_str(String(clerk.npc_id)).is_equal("tax_clerk")
	assert_float(clerk.global_position.y).is_greater(_gate().global_position.y)
	assert_bool(_gate().is_open()).is_false()
	assert_bool(_gate().is_blocking()).is_true()
	assert_bool(_gate().is_in_group(&"poi")).is_true()


func test_the_closed_gate_blocks_the_only_way_into_the_lab_keep() -> void:
	var lab: Region = _lab()
	await get_tree().physics_frame
	var gate: TaxOfficeGate = _gate()
	assert_bool(_wall_at(gate.global_position)).is_true()
	# The walls around it close the keep: the cells either side of the gap
	# and the keep's sides are wall tiles.
	assert_bool(lab.pillars.has(Vector2i(28, 7))).is_true()
	assert_bool(lab.pillars.has(Vector2i(31, 7))).is_true()
	assert_bool(lab.pillars.has(Vector2i(29, 7))).is_false()
	assert_bool(lab.pillars.has(Vector2i(30, 7))).is_false()
	for y: int in range(1, 7):
		assert_bool(lab.pillars.has(Vector2i(24, y)) and lab.pillars.has(Vector2i(36, y))).is_true()
	# The Tax Office sits inside.
	var office: MapLandmark = lab.get_node("LabTaxOffice") as MapLandmark
	assert_bool(Rect2(800, 32, 352, 192).has_point(office.global_position)).is_true()


# --- the slip ---

func test_the_clerks_first_talk_issues_the_slip() -> void:
	_lab()
	var lines: Array[String] = await _talk(_clerk())
	assert_str(lines[0]).is_equal("Appointment only.")
	assert_array(_gs.data.key_items).is_equal([StampBook.SLIP])
	assert_array(_on_disk().key_items).is_equal([StampBook.SLIP])
	assert_array(_menu_errands()).is_equal([
		"The Appointment: Have the Appointment Slip stamped by three notaries.",
		"Key items: Appointment Slip"])
	assert_bool(_gate().is_open()).is_false()


func test_each_notary_stamps_once_and_the_clerks_line_follows_the_count() -> void:
	_lab()
	var firsts: Array[String] = []
	firsts.append((await _talk(_clerk()))[0])
	for node_name: String in NOTARY_NODES:
		var n: StandInNotary = _notary(node_name)
		await _talk(n)
		assert_bool(_gs.data.stamps.has(n.stamp_source)).is_true()
		await _talk(n)  # a second talk stamps nothing
		assert_int(_gs.data.stamps.count(n.stamp_source)).is_equal(1)
		firsts.append((await _talk(_clerk()))[0])
	assert_str(firsts[0]).is_equal("Appointment only.")
	assert_str(firsts[1]).starts_with("Appointment only. One stamp.")
	assert_str(firsts[2]).starts_with("Appointment only. Two stamps.")
	assert_str(firsts[3]).starts_with("Three stamps.")


func test_a_notary_met_before_the_clerk_hands_over_the_slip() -> void:
	_lab()
	await _talk(_notary("NotaryGildedHeights"))
	assert_array(_gs.data.stamps).is_equal([&"notary_gilded_heights"])
	assert_array(_gs.data.key_items).is_equal([StampBook.SLIP])


func test_with_three_stamps_the_clerk_takes_the_slip_and_the_gate_opens() -> void:
	_lab()
	for node_name: String in NOTARY_NODES:
		await _talk(_notary(node_name))
	# A full slip is not an appointment: the gate stays shut until the clerk.
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_bool(_gate().is_open()).is_false()
	assert_str(String(_gate().open_flag)).is_equal("appointment_kept")
	var lines: Array[String] = await _talk(_clerk())
	assert_str(lines[0]).starts_with("Three stamps.")
	assert_bool(_gs.data.flag(StampBook.KEPT_FLAG)).is_true()
	assert_array(_gs.data.key_items).is_empty()
	var disk: SaveData = _on_disk()
	assert_bool(disk.flag(StampBook.KEPT_FLAG)).is_true()
	assert_array(disk.key_items).is_empty()
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_bool(_gate().is_open()).is_true()
	assert_bool(_gate().is_blocking()).is_false()
	assert_bool(_wall_at(_gate().global_position)).is_false()
	# For good: the clerk now only waves you through, and the gate stays open.
	var after: Array[String] = await _talk(_clerk())
	assert_str(after[0]).contains("Your appointment is kept")
	await get_tree().physics_frame
	assert_bool(_gate().is_open()).is_true()


func test_the_gate_is_open_after_continue() -> void:
	_lab()
	for node_name: String in NOTARY_NODES:
		await _talk(_notary(node_name))
	await _talk(_clerk())
	assert_bool(_gs.continue_game()).is_true()
	_router.start_game()
	_router.go_to(WorldMap.LAB, WorldMap.LAB_START_SPAWN)
	var gate: TaxOfficeGate = _gate()
	assert_bool(gate.is_open()).is_true()
	assert_bool(gate.is_blocking()).is_false()
	await get_tree().physics_frame
	assert_bool(_wall_at(gate.global_position)).is_false()


func test_a_notary_gives_no_fourth_stamp() -> void:
	_lab()
	var panel: TuningPanel = _region().get_node("TuningPanel") as TuningPanel
	panel.add_stamp()
	panel.add_stamp()
	panel.add_stamp()
	var lines: Array[String] = await _talk(_notary("NotaryBakersRow"))
	assert_str(lines[0]).contains("Three stamps already")
	assert_array(_gs.data.stamps).is_equal([&"debug_1", &"debug_2", &"debug_3"])


func test_the_slip_goes_only_to_the_save_never_to_a_rig() -> void:
	# 2P-readiness: the slip and its stamps are shared (one save).
	_gs.player_count = 2
	_lab()
	var p2: Player = _region().player(2)
	assert_object(p2).is_not_null()
	_p1().global_position = _notary("NotaryBakersRow").global_position
	var box: DialogueBox = _notary("NotaryBakersRow").interact(p2)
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
	assert_array(_gs.data.stamps).is_equal([&"notary_bakers_row"])


# --- F1 and F2 ---

func test_f1_plus_one_stamp_stamps_from_debug_sources_until_full() -> void:
	_lab()
	var panel: TuningPanel = _region().get_node("TuningPanel") as TuningPanel
	assert_str(panel.add_stamp_button.text).is_equal("+1 Stamp")
	assert_str(String(panel.add_stamp())).is_equal("debug_1")
	assert_array(_gs.data.key_items).is_equal([StampBook.SLIP])
	assert_str(String(panel.add_stamp())).is_equal("debug_2")
	assert_str(String(panel.add_stamp())).is_equal("debug_3")
	assert_str(String(panel.add_stamp())).is_equal("")
	assert_array(_on_disk().stamps).is_equal([&"debug_1", &"debug_2", &"debug_3"])
	assert_int(_gs.quests.state.stage(StampBook.QUEST)).is_equal(2)
	# A full slip from F1 is shown to the clerk like any other.
	await _talk(_clerk())
	assert_bool(_gs.data.flag(StampBook.KEPT_FLAG)).is_true()


func test_f2_shows_the_stamps_once_there_is_one() -> void:
	var lab: Region = _lab()
	var overlay: Node = lab.get_node("DebugOverlay")
	var has_line := func() -> bool:
		return (overlay.call(&"lines") as Array).any(func(l: String) -> bool: return l.begins_with("Stamps:"))
	assert_bool(has_line.call()).is_false()
	await _talk(_notary("NotaryBakersRow"))
	assert_array(overlay.call(&"lines")).contains(["Stamps: 1/3 (notary_bakers_row)"])
