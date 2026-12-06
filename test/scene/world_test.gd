extends GdUnitTestSuite
## Slice 2 chunk 3 (plan sections 3 and 4.1): SceneRouter, spawn markers,
## gates, the Camp Hub and Test Field shells, Campfires (discover, Rest,
## Travel, ledger), the kettle spot, wipe back to the last rested
## Campfire, party HP carried across scene changes, and the saves on rest and
## scene change.
##
## Every test uses its own GameState on a temporary save directory and its
## own SceneRouter, which loads scenes under a host node, so the real
## autoloads, user:// and the gdUnit runner's scene are never touched.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	_dir = create_temp_dir("world_%d" % Time.get_ticks_usec())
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


# --- helpers ---

func _store() -> SaveStore:
	return SaveStore.new(_dir)


func _on_disk() -> SaveData:
	return _store().read().data


func _start() -> Region:
	_gs.new_game()
	return _router.start_game()


func _region() -> Region:
	return _router.current_region()


func _p1() -> Player:
	return _region().player(1)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## Waits until the router shows a different scene than [param before] (or
## [param max_frames] pass).
func _wait_for_change(before: Node, max_frames: int = 20) -> void:
	for i: int in max_frames:
		if _router.current_scene() != before:
			return
		await get_tree().physics_frame


func _spawn_pos(spawn_id: StringName, index: int = 1) -> Vector2:
	return _region().spawn_marker(spawn_id).position_for(index)


func _open_menu(fire_id: StringName) -> CampfireMenu:
	var p: Player = _p1()
	var fire: Campfire = _region().campfire(fire_id)
	fire.interact(p)
	return p.modal as CampfireMenu


func _wipe(p: Player) -> void:
	p.take_damage(99999.0)
	p.party.tick(1.0)  # past the auto-tag invulnerability
	p.take_damage(99999.0)


# --- world map and scenes ---

func test_every_world_map_scene_loads_as_a_region_with_its_id() -> void:
	for id: StringName in WorldMap.SCENES:
		var packed: PackedScene = load(WorldMap.scene_path(id)) as PackedScene
		assert_object(packed).is_not_null()
		var node: Node = auto_free(packed.instantiate())
		assert_bool(node is Region).is_true()
		assert_str(String((node as Region).region_id)).is_equal(String(id))


func test_every_campfire_is_in_its_scene_with_its_spawn_marker() -> void:
	for fire_id: StringName in WorldMap.CAMPFIRES:
		_router.go_to(WorldMap.campfire_scene(fire_id), WorldMap.campfire_spawn(fire_id))
		assert_object(_region().campfire(fire_id)).is_not_null()
		assert_object(_region().spawn_marker(WorldMap.campfire_spawn(fire_id))).is_not_null()


func test_every_gate_leads_to_an_existing_spawn_outside_any_gate() -> void:
	for scene_id: StringName in WorldMap.SCENES:
		_router.go_to(scene_id, _first_spawn(scene_id))
		for gate: RegionGate in _region().gates():
			var target: StringName = gate.target_spawn
			_router.go_to(gate.target_scene, target)
			var at: Vector2 = _spawn_pos(target)
			for other: RegionGate in _region().gates():
				var half: Vector2 = other.size / 2.0 + Vector2(10, 10)
				var d: Vector2 = (at - other.global_position).abs()
				assert_bool(d.x > half.x or d.y > half.y) \
					.override_failure_message("spawn %s lies inside a gate" % target).is_true()
			_router.go_to(scene_id, _first_spawn(scene_id))


func _first_spawn(scene_id: StringName) -> StringName:
	for fire_id: StringName in WorldMap.CAMPFIRES:
		if WorldMap.campfire_scene(fire_id) == scene_id:
			return WorldMap.campfire_spawn(fire_id)
	return &""


func test_region_sizes_match_the_plan() -> void:
	_router.go_to(WorldMap.CAMP, &"camp_fire")
	assert_vector(Vector2(_region().cols, _region().rows)).is_equal(Vector2(40, 24))
	assert_bool(_region().is_combat_region).is_false()
	assert_array(_region().clusters()).is_empty()
	_router.go_to(WorldMap.TEST_FIELD, &"field_fire")
	assert_vector(Vector2(_region().cols, _region().rows)).is_equal(Vector2(120, 40))
	assert_bool(_region().is_combat_region).is_true()
	assert_int(_region().clusters().size()).is_equal(8)  # chunk 6


func test_camp_has_the_kettle_spot_a_campfire_and_an_east_gate() -> void:
	_router.go_to(WorldMap.CAMP, &"camp_fire")
	var kettle: Array[KettleSpot] = []
	_region()._collect(_region(), kettle, KettleSpot)
	assert_int(kettle.size()).is_equal(1)
	assert_int(_region().gates().size()).is_equal(1)
	var gate: RegionGate = _region().gates()[0]
	assert_str(String(gate.target_scene)).is_equal("test_field")
	assert_float(gate.global_position.x).is_greater(_region().world_size().x * 0.8)


func test_field_has_a_west_gate_back_to_camp_and_a_campfire_near_it() -> void:
	_router.go_to(WorldMap.TEST_FIELD, &"field_fire")
	var gate: RegionGate = _region().gates()[0]
	assert_str(String(gate.target_scene)).is_equal("camp")
	assert_float(gate.global_position.x).is_less(_region().world_size().x * 0.1)
	var fire: Campfire = _region().campfire(WorldMap.FIELD_CAMPFIRE)
	assert_float(fire.global_position.distance_to(gate.global_position)).is_less(400.0)


func test_regions_set_camera_limits_to_their_size() -> void:
	_router.go_to(WorldMap.TEST_FIELD, &"field_fire")
	var cam: Camera2D = _p1().get_node("Camera2D") as Camera2D
	assert_int(cam.limit_right).is_equal(120 * 32)
	assert_int(cam.limit_bottom).is_equal(40 * 32)


# --- routing ---

func test_new_game_starts_at_the_camp_campfire() -> void:
	var r: Region = _start()
	assert_str(String(r.region_id)).is_equal("camp")
	assert_vector(_p1().global_position).is_equal(_spawn_pos(&"camp_fire"))


func test_go_to_places_the_rig_at_the_named_spawn_and_records_the_scene() -> void:
	_start()
	var r: Region = _router.go_to(WorldMap.TEST_FIELD, &"west_entry") as Region
	assert_object(_router.current_scene()).is_same(r)
	assert_str(String(_router.current_scene_id)).is_equal("test_field")
	assert_vector(_p1().global_position).is_equal(_spawn_pos(&"west_entry"))
	assert_vector(_p1().spawn_position).is_equal(_spawn_pos(&"west_entry"))


func test_go_to_frees_the_old_scene_and_keeps_one_scene() -> void:
	var camp: Region = _start()
	_router.go_to(WorldMap.TEST_FIELD, &"west_entry")
	assert_int(_host.get_child_count()).is_equal(1)
	await _frames(1)
	assert_bool(is_instance_valid(camp)).is_false()


func test_go_to_an_unknown_scene_changes_nothing() -> void:
	var camp: Region = _start()
	assert_object(_router.go_to(&"nowhere", &"x")).is_null()
	assert_object(_router.current_scene()).is_same(camp)


func test_entering_a_combat_region_creates_its_saved_region_state() -> void:
	_start()
	assert_bool(_gs.data.has_region(&"test_field")).is_false()
	assert_bool(_gs.data.has_region(&"camp")).is_false()
	_router.go_to(WorldMap.TEST_FIELD, &"west_entry")
	assert_bool(_gs.data.has_region(&"test_field")).is_true()
	assert_bool(_on_disk().has_region(&"test_field")).is_true()
	_router.go_to(WorldMap.CAMP, &"east_entry")
	assert_bool(_gs.data.has_region(&"camp")).is_false()


func test_a_scene_change_saves() -> void:
	_start()
	_gs.add_cores(2)
	assert_int(_on_disk().wallet.cores).is_equal(0)
	_router.go_to(WorldMap.TEST_FIELD, &"west_entry")
	assert_int(_on_disk().wallet.cores).is_equal(2)


func test_walking_into_the_camp_gate_goes_to_the_field_west_entry() -> void:
	var camp: Region = _start()
	var gate: RegionGate = camp.gates()[0]
	_p1().global_position = gate.global_position
	await _wait_for_change(camp)
	assert_str(String(_router.current_scene_id)).is_equal("test_field")
	assert_vector(_p1().global_position).is_equal(_spawn_pos(&"west_entry"))


func test_walking_into_the_field_gate_goes_to_the_camp_east_entry() -> void:
	_start()
	var field: Region = _router.go_to(WorldMap.TEST_FIELD, &"field_fire") as Region
	_p1().global_position = field.gates()[0].global_position
	await _wait_for_change(field)
	assert_str(String(_router.current_scene_id)).is_equal("camp")
	assert_vector(_p1().global_position).is_equal(_spawn_pos(&"east_entry"))


func test_arriving_next_to_a_gate_does_not_bounce_back() -> void:
	_start()
	_router.go_to(WorldMap.TEST_FIELD, &"west_entry")
	var field: Node = _router.current_scene()
	await _frames(10)
	assert_object(_router.current_scene()).is_same(field)


# --- party HP across scene changes ---

func test_hp_carries_across_a_scene_change() -> void:
	_start()
	var p: Player = _p1()
	p.take_damage(40.0)
	var brute_hp: float = p.party.slots[0].health.current
	_router.go_to(WorldMap.TEST_FIELD, &"west_entry")
	var q: Player = _p1()
	assert_object(q).is_not_same(p)
	assert_float(q.party.slots[0].health.current).is_equal(brute_hp)
	assert_float(q.party.slots[1].health.current).is_equal(q.party.slots[1].health.max_hp)


func test_hp_and_active_hero_carry_through_a_gate_and_back() -> void:
	var camp: Region = _start()
	var p: Player = _p1()
	p.party.request_swap()
	p.take_damage(25.0)
	var gs_hp: float = p.party.slots[1].health.current
	p.global_position = camp.gates()[0].global_position
	await _wait_for_change(camp)
	var field: Node = _router.current_scene()
	assert_int(_p1().party.active).is_equal(1)
	assert_float(_p1().party.slots[1].health.current).is_equal(gs_hp)
	_router.go_to(WorldMap.CAMP, &"east_entry")
	assert_object(_router.current_scene()).is_not_same(field)
	assert_float(_p1().party.slots[1].health.current).is_equal(gs_hp)


func test_a_downed_hero_stays_down_across_a_scene_change() -> void:
	_start()
	var p: Player = _p1()
	p.take_damage(99999.0)  # Brute falls, Gunslinger auto-tags in
	_router.go_to(WorldMap.TEST_FIELD, &"west_entry")
	assert_bool(_p1().party.slots[0].is_dead()).is_true()
	assert_int(_p1().party.active).is_equal(1)


func test_continue_starts_with_full_hp_at_the_respawn_campfire() -> void:
	_start()
	_p1().take_damage(40.0)
	_router.go_to(WorldMap.TEST_FIELD, &"west_entry")
	_gs.continue_game()
	_router.start_game()
	assert_str(String(_router.current_scene_id)).is_equal("camp")
	assert_float(_p1().party.slots[0].health.fraction()).is_equal(1.0)


# --- Campfires ---

func test_interacting_with_a_campfire_discovers_it_and_saves() -> void:
	_start()
	_router.go_to(WorldMap.TEST_FIELD, &"field_fire")
	assert_bool(_gs.data.campfires_discovered.has(&"field")).is_false()
	_open_menu(&"field")
	assert_bool(_gs.data.campfires_discovered.has(&"field")).is_true()
	assert_bool(_on_disk().campfires_discovered.has(&"field")).is_true()


func test_interact_through_the_sensor_opens_the_menu_in_the_players_hud() -> void:
	_start()
	await _frames(2)
	assert_bool(_p1().try_interact()).is_true()
	var menu: CampfireMenu = _p1().modal as CampfireMenu
	assert_object(menu).is_not_null()
	assert_object(menu.get_parent()).is_same(_p1().get_node("HUD"))
	assert_array(menu.items()).is_equal(["Rest", "Audit Ledger", "Travel"])


func test_the_menu_holds_the_player_still() -> void:
	_start()
	var menu: CampfireMenu = _open_menu(&"camp")
	var before: Vector2 = _p1().global_position
	Input.action_press(&"p1_move_right")
	await _frames(10)
	Input.action_release(&"p1_move_right")
	assert_vector(_p1().global_position).is_equal(before)
	menu.back()
	Input.action_press(&"p1_move_right")
	await _frames(10)
	Input.action_release(&"p1_move_right")
	assert_float(_p1().global_position.x).is_greater(before.x)


func test_menu_selection_wraps_and_back_closes() -> void:
	_start()
	var menu: CampfireMenu = _open_menu(&"camp")
	menu.move(-1)
	assert_int(menu.selected).is_equal(2)
	menu.move(1)
	assert_int(menu.selected).is_equal(0)
	menu.back()
	assert_bool(_p1().has_modal()).is_false()


func test_travel_lists_only_discovered_campfires() -> void:
	_start()
	var menu: CampfireMenu = _open_menu(&"camp")
	menu.select_item("Travel")
	menu.choose()
	assert_array(menu.items()).is_equal(["Camp Campfire (here)", "Back"])
	menu.close()
	_router.go_to(WorldMap.TEST_FIELD, &"field_fire")
	menu = _open_menu(&"field")
	menu.select_item("Travel")
	menu.choose()
	assert_array(menu.items()).is_equal(["Camp Campfire", "Field Campfire (here)", "Back"])


func test_travel_lands_at_the_chosen_campfire_in_another_scene() -> void:
	_start()
	_gs.discover_campfire(&"field")
	var camp: Node = _router.current_scene()
	var menu: CampfireMenu = _open_menu(&"camp")
	menu.select_item("Travel")
	menu.choose()
	assert_bool(menu.select_item("Field Campfire")).is_true()
	menu.choose()
	assert_bool(_p1().has_modal()).is_false()
	await _wait_for_change(camp)
	assert_str(String(_router.current_scene_id)).is_equal("test_field")
	assert_vector(_p1().global_position).is_equal(_spawn_pos(&"field_fire"))


func test_travel_does_not_rest_or_move_the_respawn_point() -> void:
	_start()
	_gs.discover_campfire(&"field")
	_p1().take_damage(30.0)
	var hp: float = _p1().party.slots[0].health.current
	_router.travel_to_campfire(&"field")
	assert_float(_p1().party.slots[0].health.current).is_equal(hp)
	assert_str(String(_gs.data.respawn_campfire)).is_equal("camp")


func test_travel_to_the_campfire_you_are_at_does_nothing() -> void:
	var camp: Region = _start()
	var menu: CampfireMenu = _open_menu(&"camp")
	menu.select_item("Travel")
	menu.choose()
	menu.select_item("Camp Campfire (here)")
	menu.choose()
	await _frames(3)
	assert_object(_router.current_scene()).is_same(camp)
	assert_bool(_p1().has_modal()).is_true()


func test_travel_within_the_same_scene_moves_the_party() -> void:
	var camp: Region = _start()
	_p1().global_position = Vector2(900, 300)
	assert_object(_router.travel_to_campfire(&"camp")).is_same(camp)
	assert_vector(_p1().global_position).is_equal(_spawn_pos(&"camp_fire"))


func test_rest_heals_saves_and_sets_the_respawn_point() -> void:
	_start()
	_router.go_to(WorldMap.TEST_FIELD, &"field_fire")
	var p: Player = _p1()
	p.take_damage(99999.0)
	p.party.tick(1.0)
	p.take_damage(20.0)
	var menu: CampfireMenu = _open_menu(&"field")
	menu.select_item("Rest")
	menu.choose()
	assert_bool(p.has_modal()).is_false()
	assert_float(p.party.slots[0].health.fraction()).is_equal(1.0)
	assert_float(p.party.slots[1].health.fraction()).is_equal(1.0)
	assert_str(String(_gs.data.respawn_campfire)).is_equal("field")
	assert_str(String(_on_disk().respawn_campfire)).is_equal("field")


func test_rest_emits_rested_and_clears_the_regions_session_state() -> void:
	_start()
	_router.go_to(WorldMap.TEST_FIELD, &"field_fire")
	_gs.clusters_cleared[&"test_field"] = [&"1"]
	_gs.clusters_cleared[&"elsewhere"] = [&"2"]
	_gs.runner_escaped[&"test_field"] = true
	_gs.challenges_failed.append(&"test_field_c4")
	_gs.store_party(1, {"hp": {&"brute": 1.0}, "active": 0})
	var got: Array[Player] = []
	var fire: Campfire = _region().campfire(&"field")
	fire.rested.connect(func(pl: Player) -> void: got.append(pl))
	fire.rest(_p1())
	assert_array(got).has_size(1)
	assert_bool(_gs.clusters_cleared.has(&"test_field")).is_false()
	assert_bool(_gs.clusters_cleared.has(&"elsewhere")).is_true()
	assert_bool(_gs.runner_escaped.has(&"test_field")).is_false()
	assert_array(_gs.challenges_failed).is_empty()
	assert_dict(_gs.party_snapshot(1)).is_empty()


func test_rest_resets_the_cooldowns() -> void:
	_start()
	var p: Player = _p1()
	p.party.request_swap()
	assert_bool(p.party.swap_cd.is_ready()).is_false()
	_region().campfire(&"camp").rest(p)
	assert_bool(p.party.swap_cd.is_ready()).is_true()


func test_ledger_lists_visited_regions_without_numbers() -> void:
	_start()
	var menu: CampfireMenu = _open_menu(&"camp")
	menu.select_item("Audit Ledger")
	menu.choose()
	assert_array(menu.info_lines()).contains([CampfireMenu.LEDGER_EMPTY])
	menu.back()
	menu.close()
	_router.go_to(WorldMap.TEST_FIELD, &"field_fire")
	_gs.region(&"test_field").kill_count = 37
	menu = _open_menu(&"field")
	menu.select_item("Audit Ledger")
	menu.choose()
	assert_array(menu.info_lines()).contains(["Test Field"])
	for line: String in menu.info_lines():
		assert_bool(line.contains("37")).is_false()
	menu.back()
	assert_int(menu.page).is_equal(CampfireMenu.Page.MAIN)


func test_the_test_arena_campfire_is_still_the_slice1_stub() -> void:
	var arena: TestArena = scene_runner("res://scenes/test_arena.tscn").scene() as TestArena
	var fire: Campfire = arena.get_node("Campfire") as Campfire
	assert_bool(fire.has_menu()).is_false()


# --- wipe ---

func test_wipe_in_the_field_after_resting_at_camp_respawns_at_camp() -> void:
	_start()
	_region().campfire(&"camp").rest(_p1())
	var field: Region = _router.go_to(WorldMap.TEST_FIELD, &"west_entry") as Region
	_gs.discover_campfire(&"field")  # discovered but not rested at
	_wipe(_p1())
	await _wait_for_change(field)
	assert_str(String(_router.current_scene_id)).is_equal("camp")
	assert_vector(_p1().global_position).is_equal(_spawn_pos(&"camp_fire"))
	assert_float(_p1().party.slots[0].health.fraction()).is_equal(1.0)
	assert_float(_p1().party.slots[1].health.fraction()).is_equal(1.0)
	assert_bool(_p1().wipe_fade.is_playing()).is_true()
	assert_str(String(_on_disk().respawn_campfire)).is_equal("camp")


func test_wipe_after_resting_in_the_field_respawns_at_the_field_campfire() -> void:
	_start()
	var field: Region = _router.go_to(WorldMap.TEST_FIELD, &"field_fire") as Region
	field.campfire(&"field").rest(_p1())
	_p1().global_position = Vector2(2000, 640)
	_wipe(_p1())
	await _frames(3)
	assert_object(_router.current_scene()).is_same(field)
	assert_vector(_p1().global_position).is_equal(_spawn_pos(&"field_fire"))
	assert_float(_p1().party.slots[1].health.fraction()).is_equal(1.0)
	# The region takes gates and wipes again afterwards: the second wipe
	# rests again (a plain respawn would leave the session flag set).
	_gs.runner_escaped[&"test_field"] = true
	_wipe(_p1())
	await _frames(3)
	assert_vector(_p1().global_position).is_equal(_spawn_pos(&"field_fire"))
	assert_bool(_gs.runner_escaped.has(&"test_field")).is_false()


func test_a_wipe_rests_at_the_campfire_clearing_session_state_and_healing_everyone() -> void:
	_gs.player_count = 2
	_start()
	var field: Region = _router.go_to(WorldMap.TEST_FIELD, &"field_fire") as Region
	field.campfire(&"field").rest(_p1())
	_gs.runner_escaped[&"test_field"] = true
	_gs.clusters_cleared[&"test_field"] = [&"3"]
	field.player(2).take_damage(30.0)
	_wipe(field.player(1))
	await _frames(3)
	assert_bool(_gs.runner_escaped.has(&"test_field")).is_false()
	assert_bool(_gs.clusters_cleared.has(&"test_field")).is_false()
	assert_float(field.player(2).party.slots[0].health.fraction()).is_equal(1.0)
	assert_vector(field.player(2).global_position).is_equal(_spawn_pos(&"field_fire", 2))


func test_wipe_never_touches_kill_counts() -> void:
	_start()
	var field: Region = _router.go_to(WorldMap.TEST_FIELD, &"west_entry") as Region
	_gs.region(&"test_field").kill_count = 12
	_gs.region(&"test_field").shards_dropped = 8
	_wipe(_p1())
	await _wait_for_change(field)
	assert_int(_gs.region(&"test_field").kill_count).is_equal(12)
	assert_int(_on_disk().region(&"test_field").shards_dropped).is_equal(8)


# --- kettle spot ---

func test_kettle_spot_shows_its_line_and_sets_the_flag() -> void:
	_start()
	var spots: Array[KettleSpot] = []
	_region()._collect(_region(), spots, KettleSpot)
	var spot: KettleSpot = spots[0]
	spot.set_process(false)
	assert_bool(spot.is_showing_line()).is_false()
	spot.interact(_p1())
	assert_bool(spot.is_showing_line()).is_true()
	assert_str(spot.line_text()).contains("Repossessed")
	assert_bool(_gs.data.flag(SaveData.FLAG_KETTLE_SPOT_SEEN)).is_true()
	spot.step(2.9)
	assert_bool(spot.is_showing_line()).is_true()
	spot.step(0.2)
	assert_bool(spot.is_showing_line()).is_false()


# --- 2P-readiness ---

func test_two_rigs_both_arrive_at_the_spawn() -> void:
	_gs.player_count = 2
	_start()
	assert_int(_region().players().size()).is_equal(2)
	_router.go_to(WorldMap.TEST_FIELD, &"west_entry")
	var ps: Array[Player] = _region().players()
	assert_int(ps.size()).is_equal(2)
	assert_vector(ps[0].global_position).is_equal(_spawn_pos(&"west_entry", 1))
	assert_vector(ps[1].global_position).is_equal(_spawn_pos(&"west_entry", 2))
	assert_int(ps[1].player_index).is_equal(2)
	assert_float(ps[0].global_position.distance_to(ps[1].global_position)).is_greater(20.0)


func test_player_two_walking_into_a_gate_moves_both_and_keeps_each_hp() -> void:
	_gs.player_count = 2
	var camp: Region = _start()
	var p1: Player = camp.player(1)
	var p2: Player = camp.player(2)
	p1.take_damage(10.0)
	p2.take_damage(33.0)
	p2.global_position = camp.gates()[0].global_position
	await _wait_for_change(camp)
	var ps: Array[Player] = _region().players()
	assert_int(ps.size()).is_equal(2)
	assert_vector(ps[1].global_position).is_equal(_spawn_pos(&"west_entry", 2))
	assert_float(ps[0].party.slots[0].health.current).is_equal(ps[0].party.slots[0].health.max_hp - 10.0)
	assert_float(ps[1].party.slots[0].health.current).is_equal(ps[1].party.slots[0].health.max_hp - 33.0)


func test_rest_heals_every_player() -> void:
	_gs.player_count = 2
	var camp: Region = _start()
	camp.player(2).take_damage(30.0)
	camp.campfire(&"camp").rest(camp.player(1))
	assert_float(camp.player(2).party.slots[0].health.fraction()).is_equal(1.0)


# --- title screen ---

func test_title_new_game_goes_through_the_router_to_camp() -> void:
	var t: TitleScreen = auto_free(TitleScreen.new()) as TitleScreen
	t.game_state = _gs
	t.router = _router
	add_child(t)
	t.press_new_game()
	await _frames(2)
	assert_str(String(_router.current_scene_id)).is_equal("camp")
	assert_vector(_p1().global_position).is_equal(_spawn_pos(&"camp_fire"))


func test_title_continue_lands_at_the_saved_respawn_campfire() -> void:
	var save := SaveData.new()
	save.discover_campfire(&"field")
	save.respawn_campfire = &"field"
	_store().write(save)
	var t: TitleScreen = auto_free(TitleScreen.new()) as TitleScreen
	t.game_state = _gs
	t.router = _router
	add_child(t)
	t.press_continue()
	await _frames(2)
	assert_str(String(_router.current_scene_id)).is_equal("test_field")
	assert_vector(_p1().global_position).is_equal(_spawn_pos(&"field_fire"))
