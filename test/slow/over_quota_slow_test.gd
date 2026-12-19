extends GdUnitTestSuite
## Slice 4 chunk 16 (plan section 4.8 quest 12, section 4.12, chunk 16
## tests): *Over Quota* through the real router, real regions and real
## talks. The Citadel has its three audition pens at their spots, in their
## districts. A migrated Slice 3 save (its first poop seen) has Horace
## waiting at the next Citadel rest; the whole quest by real talks: the
## invoice shows the real count, each audition fight once (the guards
## killed), each candidate's talk, the piglets and a sign, 1 Core; Horace
## waddles off and is at camp; quitting and continuing at each stage
## restores the identical state. In the Test Field, real poops are counted
## and the first brings Horace to the Field Campfire's next rest.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const QUEST: StringName = OverQuota.QUEST
const SLICE3_V2_SAVE: String = "res://test/fixtures/slice3_save_v2.json"
const PEN_NODES: Array[String] = ["SheepPen", "MuleYard", "MoleLawn"]
const PEN_DISTRICTS: Array[StringName] = [&"wharf", &"garrison_steps", &"gilded_heights"]

var _dirs: Array[String] = []
var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	_dir = create_temp_dir("over_quota_slow_%d" % Time.get_ticks_usec())
	_dirs.append(_dir)
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	_host = auto_free(Node2D.new())
	add_child(_host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, _host)
	add_child(_router)


func after() -> void:
	for dir: String in _dirs:
		SaveStoreTestHelper.remove_tree(dir)


func _new_game() -> void:
	_gs.new_game()
	_router.start_game()


func _region() -> Region:
	return _router.current_region() as Region


func _p() -> Player:
	return _region().player(1)


func _on_disk() -> SaveData:
	return SaveStore.new(_dir).read().data


func _node(path: String) -> Node:
	return _region().get_node_or_null(path)


func _pen(kind: int) -> AuditionPen:
	return _node(PEN_NODES[kind]) as AuditionPen


func _horace(fire_id: StringName) -> HoraceGiver:
	var fire: Campfire = _region().campfire(fire_id)
	return fire.get_node_or_null(HoraceGiver.NODE_NAME) as HoraceGiver if fire != null else null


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
	_router.start_game()


static func _has(lines: Array[String], part: String) -> bool:
	return lines.any(func(l: String) -> bool: return l.contains(part))


func _district_of(at: Vector2) -> StringName:
	for d: District in _region().districts():
		if d.contains(at):
			return d.district_id
	return &""


## Kills every guard of pen [param kind] and lets the pen free its
## candidate.
func _beat_guards(kind: int) -> void:
	var pen: AuditionPen = _pen(kind)
	await get_tree().physics_frame
	for s: QuestEnemySpawner in pen.spawners():
		s.refresh()
	var guards: Array[Enemy] = pen.guards_standing()
	assert_int(guards.size()).is_equal(AuditionPen.guards(kind).size())
	for e: Enemy in guards:
		assert_bool(e.quest_enemy).is_true()
		e.call(&"_die")
	for i: int in 5:
		await get_tree().physics_frame
	assert_bool(OverQuota.is_freed(_gs.data, kind)).is_true()


func test_the_city_has_the_three_pens_in_their_districts() -> void:
	_new_game()
	_router.go_to(WorldMap.CITADEL, &"citadel_garrison_fire")
	for kind: int in 3:
		var pen: AuditionPen = _pen(kind)
		assert_object(pen).is_not_null()
		assert_int(pen.kind).is_equal(kind)
		assert_vector(pen.global_position).is_equal(OverQuota.PEN_SPOTS[kind])
		assert_str(String(_district_of(pen.global_position))).is_equal(String(PEN_DISTRICTS[kind]))
		assert_array(pen.spawners()).is_empty()
		assert_bool(pen.candidate.visible).is_false()


func test_a_migrated_save_has_horace_at_the_next_citadel_rest_and_the_whole_quest() -> void:
	SaveStoreTestHelper.write_raw(_dir.path_join("save_slot_1.json"),
		FileAccess.get_file_as_string(SLICE3_V2_SAVE))
	assert_bool(_gs.continue_game()).is_true()
	_router.start_game()
	assert_int(_gs.data.poops_dropped).is_equal(1)
	_router.go_to(WorldMap.CITADEL, &"citadel_garrison_fire")
	await get_tree().process_frame
	assert_object(_horace(&"citadel_garrison")).is_null()
	_region().rest_at(_region().campfire(&"citadel_garrison"))
	var h: HoraceGiver = _horace(&"citadel_garrison")
	assert_object(h).is_not_null()
	_quit_and_continue()
	_router.go_to(WorldMap.CITADEL, &"citadel_garrison_fire")
	await get_tree().process_frame
	await get_tree().process_frame
	h = _horace(&"citadel_garrison")
	assert_object(h).is_not_null()
	# The invoice.
	var lines: Array[String] = await _talk(h)
	assert_bool(_has(lines, "Total, 1.")).is_true()
	assert_int(OverQuota.stage(_gs.data)).is_equal(OverQuota.AUDITIONS_STAGE)
	_quit_and_continue()
	# The three auditions, each fight once.
	_router.go_to(WorldMap.CITADEL, &"citadel_garrison_fire")
	for kind: int in [OverQuota.MULE, OverQuota.SHEEP, OverQuota.MOLE]:
		await _beat_guards(kind)
		var c: AuditionCandidate = _pen(kind).candidate
		assert_bool(c.is_free()).is_true()
		lines = await _talk(c)
		assert_bool(OverQuota.is_auditioned(_gs.data, kind)).is_true()
		assert_str(c.last_stamp.text).is_equal(OverQuota.AUDITION_STAMPS[kind])
		_quit_and_continue()
		_router.go_to(WorldMap.CITADEL, &"citadel_garrison_fire")
		await get_tree().physics_frame
		assert_array(_pen(kind).spawners()).is_empty()
	assert_int(OverQuota.stage(_gs.data)).is_equal(OverQuota.RETURN_STAGE)
	# The piglets and the sign.
	await get_tree().process_frame
	h = _horace(&"citadel_garrison")
	var cores: int = _gs.wallet().cores
	lines = await _talk(h, 1)
	assert_bool(_has(lines, "TRAINEE")).is_true()
	assert_bool(_has(lines, "It's clean. Mostly.")).is_true()
	assert_bool(OverQuota.is_done(_gs.data)).is_true()
	assert_str(String(OverQuota.sign_choice(_gs.data))).is_equal("daughters")
	assert_int(_gs.wallet().cores).is_equal(cores + 1)
	await get_tree().process_frame
	assert_bool(h.leaving).is_true()
	_quit_and_continue()
	# At camp, in his wallow.
	_router.go_to(WorldMap.CAMP, &"camp_fire")
	for i: int in 3:
		await get_tree().physics_frame
	var spawner: CampResidents = _region().find_child("CampResidents", true, false) as CampResidents
	assert_object(spawner).is_not_null()
	assert_object(spawner.resident(&"horace")).is_not_null()


func test_real_poops_in_the_test_field_bring_horace_to_its_campfire() -> void:
	_new_game()
	_router.go_to(WorldMap.TEST_FIELD, &"field_fire")
	var director: LootDirector = _region().loot_director()
	director.auto_step = false
	var at: Vector2 = _p().global_position + Vector2(200, 0)
	director.spawn(PickupRules.Kind.POOP, at)
	director.spawn(PickupRules.Kind.POOP, at + Vector2(40, 0))
	assert_int(_gs.data.poops_dropped).is_equal(2)
	assert_int(_on_disk().poops_dropped).is_equal(2)
	assert_bool(_gs.data.flag(OverQuota.due_flag(&"test_field"))).is_true()
	assert_object(_horace(WorldMap.FIELD_CAMPFIRE)).is_null()
	_region().rest_at(_region().campfire(WorldMap.FIELD_CAMPFIRE))
	assert_object(_horace(WorldMap.FIELD_CAMPFIRE)).is_not_null()
	assert_bool(_on_disk().flag(OverQuota.at_flag(WorldMap.FIELD_CAMPFIRE))).is_true()
