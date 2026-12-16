extends GdUnitTestSuite
## Slice 4 chunk 6 (plan section 4.8 quest 1, section 4.1): *Collateral*'s
## people in place, in the real Citadel, Collateral Ward and camp with a real
## GameState and router. Edmund stands outside his bakery by day only (no
## reload when the phase changes); the Ward holds Ivy at her window, the
## Matron and the ledger; Ivy is at camp once the quest is done. The whole
## quest through real talks, with a quit and continue at every stage, is in
## test/slow/collateral_slow_test.gd.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const QUEST: StringName = Collateral.QUEST
const EDMUND_SPOT := Vector2(4550, 5850)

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


# --- placement ---

func test_edmund_stands_outside_his_bakery_by_day_only() -> void:
	_citadel()
	var e: Edmund = _edmund()
	assert_object(e).is_not_null()
	assert_vector(e.global_position).is_equal(EDMUND_SPOT)
	assert_str(String(e.npc_id)).is_equal("edmund")
	assert_str(e.speaker_name).is_equal("Edmund")
	var district: District = null
	for d: Node in _region().get_node("Districts").get_children():
		if (d as District).rect.has_point(e.global_position):
			district = d as District
	assert_str(String(district.district_id)).is_equal("bakers_row")
	# His bakery's door is just behind him; Crumb has stepped aside.
	var door: Node2D = _region().get_node("Doors/EdmundsBakeryDoor") as Node2D
	assert_float(door.global_position.distance_to(e.global_position)).is_less(200.0)
	var crumb: Node2D = _region().get_node("NotaryBakersRow") as Node2D
	assert_float(crumb.global_position.distance_to(e.global_position)).is_greater_equal(100.0)
	# Day: there. Night: gone, without a reload. Day again: back.
	var po: PhaseOnly = PhaseOnly.of(e)
	assert_object(po).is_not_null()
	assert_int(po.when).is_equal(DayPhase.Show.DAY)
	assert_bool(e.visible).is_true()
	_gs.set_phase(DayPhase.NIGHT)
	assert_bool(po.shown).is_false()
	assert_bool(e.visible).is_false()
	assert_int(e.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
	_gs.set_phase(DayPhase.DAY)
	assert_bool(e.visible).is_true()
	assert_int(e.process_mode).is_equal(Node.PROCESS_MODE_INHERIT)


func test_edmund_is_not_there_when_the_city_loads_at_night() -> void:
	_gs.set_phase(DayPhase.NIGHT)
	_citadel()
	assert_bool(_edmund().visible).is_false()
	assert_bool(PhaseOnly.of(_edmund()).shown).is_false()


func test_the_ward_holds_ivy_at_her_window_the_matron_and_the_ledger() -> void:
	_ward()
	assert_object(_ivy()).is_not_null()
	assert_object(_matron()).is_not_null()
	assert_object(_ledger()).is_not_null()
	assert_bool(_ivy().at_window()).is_true()
	assert_bool(_ivy().is_in_group(&"interactables")).is_true()
	assert_str(_ledger().prompt_text()).is_equal("Read")
	assert_str(_matron().prompt_text()).is_equal("Talk")
	for t: Talkable in [_ivy(), _matron(), _ledger()]:
		assert_str(t.dialogue_file).is_equal(Collateral.DIALOGUE)
	assert_str(String(_ivy().npc_id)).is_equal("ivy")
	assert_str(String(_matron().npc_id)).is_equal("ward_matron")
	assert_str(String(_ledger().npc_id)).is_equal("ward_ledger")
	# The Ward is an interior: no phase swaps anyone there.
	_gs.set_phase(DayPhase.NIGHT)
	assert_bool(_ivy().visible).is_true()
	assert_bool(_matron().visible).is_true()


# --- camp ---

func test_ivy_is_at_camp_after_and_not_before() -> void:
	_router.go_to(WorldMap.CAMP, &"camp_fire")
	var spawner: CampResidents = _region().get_node("CampResidents") as CampResidents
	spawner.refresh()
	assert_object(spawner.resident(&"ivy")).is_null()
	_gs.data.quests[QUEST] = {"stage": Collateral.RETURN_STAGE, "done": false}
	_gs.data.set_flag(Collateral.LEFT_FLAG, true)
	spawner.refresh()
	assert_object(spawner.resident(&"ivy")).is_null()
	_gs.quest_event(QuestStageDef.Objective.TALK, Collateral.EDMUND)
	assert_bool(_gs.quests.state.is_done(QUEST)).is_true()
	spawner.refresh()
	var ivy: CampResident = spawner.resident(&"ivy") as CampResident
	assert_object(ivy).is_not_null()
	assert_bool(ivy.present).is_true()
	# Day and night.
	_gs.set_phase(DayPhase.NIGHT)
	assert_bool(ivy.present).is_true()
