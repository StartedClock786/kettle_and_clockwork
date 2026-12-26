extends GdUnitTestSuite
## Slice 4 chunk 19 (plan section 6, chunk 19), the fast half of the
## acceptance (the main path, persistence and 100% runs are in
## slice4_acceptance_test.gd):
## - Migration: the Slice 3 end-of-slice save continues into Slice 4: its
##   notary stamps are the quests' now, everything else is kept, the third
##   stamp quest fills the slip, a quest whose stamp is already on the slip
##   still runs and pays, and Horace comes at the next Citadel rest.
## - 2P-readiness: two rigs share the phase, the caches, the quests and
##   their choices; the Stamp Card and the Applause Meter show on the rigs
##   inside the Hall and the Tax Arena, only there and only while they run;
##   the prototype flares arm whichever rig plays the Gunslinger.
## - The single-player source scans, extended to the Slice 4 folders.
## - Every combat region has its cap beats (the Citadel had none, so no poop
##   there was ever counted and Horace never came).

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const SLICE3_V2_SAVE: String = "res://test/fixtures/slice3_save_v2.json"

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	_dir = create_temp_dir("slice4_2p_%d" % Time.get_ticks_usec())
	_host = auto_free(Node2D.new())
	add_child(_host)
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, _host)
	add_child(_router)


func after_test() -> void:
	SaveStoreTestHelper.remove_tree(_dir)


func _region() -> Region:
	return _router.current_region()


func _p(index: int = 1) -> Player:
	return _region().player(index)


func _node(path: String) -> Node:
	return _region().get_node_or_null(path)


func _on_disk() -> SaveData:
	return SaveStore.new(_dir).read().data


func _physics(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _go(scene: StringName, spawn: StringName = &"door") -> void:
	_router.go_to(scene, spawn)
	await get_tree().process_frame
	await _physics(2)
	assert_str(String(_router.current_scene_id)).is_equal(String(scene))


func _start_2p() -> void:
	_gs.player_count = 2
	_gs.new_game()
	_router.start_game()


## Talks to [param npc] as [param p] to the end, taking response [param pick].
func _talk(npc: Talkable, p: Player, pick: int = 0) -> void:
	p.global_position = npc.global_position + Vector2(0, 30)
	var box: DialogueBox = npc.interact(p)
	assert_object(box).override_failure_message("no box from %s" % npc.name).is_not_null()
	if box == null:
		return
	assert_object(box.get_parent()).is_same(p.get_node("HUD"))
	box.auto_step = false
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
	assert_array(ended).override_failure_message(String(npc.name)).has_size(1)
	await _physics(1)


## Pendleworth's quest from his bench to Window 1, by [param ps] in turn.
func _pending_deceased(ps: Array[int]) -> void:
	await _talk(_node("Pendleworth") as Talkable, _p(ps[0]))
	var i: int = 0
	for w: int in [3, 4, 6, 2, 5, 1]:
		(_node("Window%d" % w) as HallWindow).interact(_p(ps[i % ps.size()]))
		i += 1
	assert_bool(PendingDeceased.at_window_one(_gs.data)).is_true()
	var pend: Pendleworth = _node("Pendleworth") as Pendleworth
	for t: int in 60 * 10:
		if pend.state == Pendleworth.State.AT_WINDOW:
			break
		await _physics(1)
	await _talk(pend, _p(ps[-1]))
	assert_bool(_gs.quests.state.is_done(PendingDeceased.QUEST)).is_true()


# --- migration ---

func test_the_slice3_end_of_slice_save_continues_into_slice4() -> void:
	SaveStoreTestHelper.write_raw(_dir.path_join("save_slot_1.json"),
		FileAccess.get_file_as_string(SLICE3_V2_SAVE))
	var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SLICE3_V2_SAVE))
	assert_int(int(old["version"])).is_equal(2)
	assert_bool(_gs.continue_game()).is_true()
	_router.start_game()
	# Its Citadel Campfire is gone (user, 26 Dec 2026): it wakes in camp, with
	# its party, its notaries' stamps swapped.
	assert_str(String(_router.current_scene_id)).is_equal(String(WorldMap.CAMP))
	assert_array(_p().party_ids()).is_equal([&"vampire", &"gunslinger"] as Array[StringName])
	assert_str(String(_gs.phase())).is_equal(String(DayPhase.DAY))
	assert_array(_gs.data.stamps).is_equal(
		[StampBook.COLLATERAL, StampBook.OFF_WITH_HIS_HEAD] as Array[StringName])
	assert_array(_gs.data.caches_opened).is_empty()
	# A quest whose stamp is on the slip runs in full, pays, and stamps nothing.
	var cores: int = _gs.wallet().cores
	await _go(WorldMap.CITADEL, &"edmunds_bakery_door")
	await _talk(_node("Edmund") as Talkable, _p())
	await _go(Collateral.WARD)
	await _talk(_node("WardMatron") as Talkable, _p())
	await _talk(_node("WardIvy") as Talkable, _p())
	assert_int(_gs.data.stamps.size()).is_equal(2)
	await _go(WorldMap.CITADEL, &"edmunds_bakery_door")
	await _talk(_node("Edmund") as Talkable, _p())
	assert_bool(_gs.quests.state.is_done(Collateral.QUEST)).is_true()
	assert_int(_gs.wallet().cores).is_equal(cores + 1)
	# The third stamp fills the slip and the clerk takes it.
	await _go(PendingDeceased.HALL)
	await _pending_deceased([1])
	assert_int(_gs.data.stamps.size()).is_equal(3)
	await _go(WorldMap.CITADEL, &"citadel_outer_ward_fire")
	await _talk(_node("GateClerk") as Talkable, _p())
	assert_bool(_gs.data.flag(&"appointment_kept")).is_true()
	# Its first poop was seen in Slice 3: Horace waits at the next rest.
	await _go(WorldMap.CAMP, &"camp_fire")
	_region().rest_at(_region().campfire(&"camp"))
	assert_bool(OverQuota.horace_at(_gs.data, &"camp")).is_true()
	# Everything else of the old save is still in the new file.
	assert_int(_gs.save()).is_equal(OK)
	var file: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string(_dir.path_join("save_slot_1.json")))
	assert_int(int(file["version"])).is_equal(SaveData.VERSION)
	assert_object(file["wallet"]["materials"]).is_equal(old["wallet"]["materials"])
	assert_int(int(file["wallet"]["shards"])).is_equal(int(old["wallet"]["shards"]))
	assert_int(int(file["wallet"]["cores"])).is_equal(int(old["wallet"]["cores"]) + 2)
	for key: String in ["upgrades_owned", "roster", "party"]:
		assert_array(file[key]).override_failure_message(key).is_equal(old[key])
	for key: String in ["campfires_discovered", "carriage_stops_unlocked", "districts_visited"]:
		assert_array(file[key]).override_failure_message(key).contains(old[key])
	for region_id: String in old["regions"]:
		for key: String in old["regions"][region_id]:
			assert_that(file["regions"][region_id][key]).override_failure_message(
				"%s.%s" % [region_id, key]).is_equal(old["regions"][region_id][key])
	for flag: String in old["flags"]:
		assert_bool(bool(file["flags"][flag])).override_failure_message(flag) \
			.is_equal(bool(old["flags"][flag]))
	assert_bool(bool(file["quests"]["quest_vampire_rescue"]["done"])).is_true()
	for q: Variant in file["quests"]:
		assert_bool(String(q).begins_with("quest_notary")).is_false()


# --- 2P-readiness ---

func test_two_rigs_share_the_phase_the_caches_the_quests_and_the_choices() -> void:
	_start_2p()
	await _go(WorldMap.CAMP, &"camp_fire")
	assert_int(_region().players().size()).is_equal(2)
	# Player 2's rest wakes both at night.
	var fire: Campfire = _region().campfire(&"camp")
	_p(2).global_position = fire.global_position + Vector2(0, 24)
	fire.interact(_p(2))
	var menu: CampfireMenu = _p(2).modal as CampfireMenu
	menu.select_item("Rest")
	menu.choose()
	assert_bool(menu.select_item(DayPhase.label(DayPhase.NIGHT))).is_true()
	menu.choose()
	if _p(2).has_modal():
		_p(2).modal.call(&"close")
	await _physics(2)
	assert_str(String(_gs.phase())).is_equal(String(DayPhase.NIGHT))
	for i: int in [1, 2]:
		assert_bool(_p(i).has_modal()).is_false()
	await _go(WorldMap.CITADEL, &"citadel_garrison_fire")
	assert_int(_region().players().size()).is_equal(2)
	assert_bool((_node("Nell") as Node2D).visible).is_true()
	# A night cache opened by player 2 is spent for player 1 too.
	var spot: CacheSpot = _node("Caches/DrainageDitch") as CacheSpot
	assert_int(spot.open_by(_p(2))).is_equal(CacheRules.Outcome.RECEIPT)
	assert_int(spot.open_by(_p(1))).is_equal(CacheRules.Outcome.REFUSED)
	assert_int(_gs.receipts().found()).is_equal(1)
	# One quest, both players: player 1 starts it, player 2 goes on with it,
	# player 1 chooses; player 2 is told what was chosen.
	_region().set_phase(DayPhase.DAY)
	await _physics(2)
	var cores: int = _gs.wallet().cores
	await _talk(_node("Edmund") as Talkable, _p(1))
	await _go(Collateral.WARD)
	await _talk(_node("WardMatron") as Talkable, _p(2))
	await _talk(_node("WardIvy") as Talkable, _p(2))
	await _go(WorldMap.CITADEL, &"edmunds_bakery_door")
	await _talk(_node("Edmund") as Talkable, _p(1), 1)
	assert_bool(_gs.quests.state.is_done(Collateral.QUEST)).is_true()
	assert_int(_gs.wallet().cores).is_equal(cores + 1)
	await _talk(_node("Edmund") as Talkable, _p(2), 0)
	assert_int(_gs.wallet().cores).is_equal(cores + 1)
	assert_bool(_gs.data.flag(&"choice_collateral_dont_tell")).is_true()
	assert_bool(_gs.data.flag(&"choice_collateral_tell")).is_false()
	var disk: SaveData = _on_disk()
	assert_bool(disk.caches_opened.has(&"drainage_ditch")).is_true()
	assert_bool(disk.flag(&"choice_collateral_dont_tell")).is_true()


func _huds(node_name: String) -> Array[int]:
	var out: Array[int] = []
	for p: Player in _region().players():
		var n: Node = p.get_node("HUD").get_node_or_null(node_name)
		if n != null and not n.is_queued_for_deletion():
			out.append(p.player_index)
	return out


func test_the_stamp_card_shows_on_the_rigs_in_the_hall_only_while_it_runs() -> void:
	_start_2p()
	await _go(PendingDeceased.HALL)
	assert_array(_huds("StampCard")).is_empty()
	await _talk(_node("Pendleworth") as Talkable, _p(2))
	await _physics(3)
	assert_array(_huds("StampCard")).is_equal([1, 2])
	# Outside the Hall nobody has one; back inside both do.
	await _go(WorldMap.CITADEL, &"hall_of_windows_door")
	assert_array(_huds("StampCard")).is_empty()
	await _go(PendingDeceased.HALL)
	await _physics(3)
	assert_array(_huds("StampCard")).is_equal([1, 2])
	# Both hand it in; once the chain is done the cards go.
	await _pending_deceased_from_the_card()
	await _physics(3)
	assert_array(_huds("StampCard")).is_empty()


func _pending_deceased_from_the_card() -> void:
	var i: int = 0
	for w: int in [3, 4, 6, 2, 5, 1]:
		(_node("Window%d" % w) as HallWindow).interact(_p(1 + i % 2))
		i += 1
	assert_bool(PendingDeceased.at_window_one(_gs.data)).is_true()


func test_the_applause_meter_shows_on_the_rigs_in_the_arena_only_during_a_bout() -> void:
	_start_2p()
	_gs.set_standin(&"duelist")
	await _go(&"tax_arena")
	await _talk(_node("Florian") as Talkable, _p(1))
	assert_array(_huds("ApplauseHud")).is_empty()
	await _talk(_node("Herald") as Talkable, _p(2))
	var arena: EnGardeArena = _node("EnGardeArena") as EnGardeArena
	assert_bool(arena.is_fighting()).is_true()
	assert_array(_huds("ApplauseHud")).is_equal([1, 2])
	for p: Player in _region().players():
		assert_object((p.get_node("HUD/ApplauseHud") as ApplauseHud).meter).is_same(arena.meter)
	arena.reset_bout()
	await _physics(2)
	assert_array(_huds("ApplauseHud")).is_empty()
	await _go(WorldMap.CITADEL, &"tax_arena_door")
	assert_array(_huds("ApplauseHud")).is_empty()


func test_the_prototype_flares_arm_whichever_rig_plays_the_gunslinger() -> void:
	_start_2p()
	_gs.own_all_gunsmith_upgrades()
	_gs.data.quests[LightTax.QUEST] = {"stage": LightTax.LAMPS_STAGE, "done": false}
	_gs.set_phase(DayPhase.NIGHT)
	await _go(WorldMap.CITADEL, &"wick_and_wax_door")
	_p(2).change_party([&"gunslinger", &"brute"] as Array[StringName])
	_p(2).global_position = LightTax.LAMP_SPOTS[0] + Vector2(-150, 0)
	assert_bool(_p(1).active_kit() is GunslingerKit).is_false()
	assert_bool((_p(2).active_kit() as GunslingerKit).prototype_armed()).is_true()
	# Off the row it is not.
	_p(2).global_position = _region().spawn_marker(&"citadel_garrison_fire").global_position
	assert_bool((_p(2).active_kit() as GunslingerKit).prototype_armed()).is_false()


# --- the cap beats ---

func test_every_combat_region_has_its_cap_beats() -> void:
	for id: StringName in [WorldMap.TEST_FIELD, WorldMap.CITADEL]:
		var scene: Region = auto_free((load(WorldMap.scene_path(id)) as PackedScene).instantiate()) as Region
		assert_bool(scene.is_combat_region).override_failure_message(String(id)).is_true()
		assert_bool(scene.get_node_or_null("CapBeats") is CapBeats) \
			.override_failure_message(String(id)).is_true()


func test_a_poop_in_the_citadel_is_counted_and_brings_horace_to_the_next_rest() -> void:
	_gs.new_game()
	_router.start_game()
	await _go(WorldMap.CITADEL, &"citadel_garrison_fire")
	var beats: CapBeats = _node("CapBeats") as CapBeats
	var stamps: Array[WorldStamp] = []
	beats.stamped.connect(func(s: WorldStamp) -> void: stamps.append(s))
	_region().loot_director().spawn(PickupRules.Kind.POOP, _p().global_position + Vector2(200, 0))
	assert_int(_on_disk().poops_dropped).is_equal(1)
	assert_array(stamps).has_size(1)
	_region().loot_director().spawn(PickupRules.Kind.POOP, _p().global_position + Vector2(240, 0))
	assert_int(_gs.data.poops_dropped).is_equal(2)
	assert_array(stamps).has_size(1)
	await _go(WorldMap.CAMP, &"camp_fire")
	_region().rest_at(_region().campfire(&"camp"))
	assert_bool(OverQuota.horace_at(_gs.data, &"camp")).is_true()


# --- source scans: no single-player assumption in the Slice 4 folders ---

const SLICE4_FOLDERS: Array[String] = ["res://src/quests/citadel", "res://src/camp", "res://src/minibosses"]


func test_slice4_folders_make_no_single_player_assumption() -> void:
	var scan: GDScript = load("res://test/scene/slice3_two_player_test.gd")
	var offenders: Array[String] = []
	var patterns: Array = scan.get_script_constant_map()["SINGLE_PLAYER_PATTERNS"]
	for dir: String in SLICE4_FOLDERS:
		var files: PackedStringArray = scan.call(&"_scripts", dir)
		assert_int(files.size()).override_failure_message(dir).is_greater(1)
		for path: String in files:
			var code: String = scan.call(&"_code", FileAccess.get_file_as_string(path))
			for pattern: String in patterns:
				if RegEx.create_from_string(pattern).search(code) != null:
					offenders.append("%s: %s" % [path, pattern])
	assert_array(offenders).is_empty()


## Section 3 rule 8: the state of a cache, a quest or a choice belongs to the
## save, so no Slice 4 script asks for a player by number.
func test_no_slice4_script_names_player_one() -> void:
	var re := RegEx.create_from_string("\\.player\\(\\s*[12]\\s*\\)|player_index\\s*==\\s*[12]\\b")
	var scan: GDScript = load("res://test/scene/slice3_two_player_test.gd")
	var offenders: Array[String] = []
	for dir: String in SLICE4_FOLDERS:
		for path: String in scan.call(&"_scripts", dir):
			if re.search(scan.call(&"_code", FileAccess.get_file_as_string(path))) != null:
				offenders.append(path)
	assert_array(offenders).is_empty()
