extends GdUnitTestSuite
## Slice 3 chunk 0, plan section 5: the Lab, the systems test bed for chunks
## 1 to 15, reachable from the F1 panel. A flat region with a Campfire, spawn
## markers for the party and for enemies, and a gate back to camp. Chunk 9
## adds a street district with citizens; chunk 10 carriage stops and a lift;
## chunk 11 two more districts, a Tax Office landmark and signposts.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	_dir = create_temp_dir("lab_%d" % Time.get_ticks_usec())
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


func _camp() -> Region:
	_gs.new_game()
	_router.start_game()
	return _region()


func _lab() -> Region:
	_camp()
	_router.go_to(WorldMap.LAB, WorldMap.LAB_START_SPAWN)
	return _region()


func _p1() -> Player:
	return _region().player(1)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func test_the_lab_is_a_flat_non_combat_region() -> void:
	var lab: Region = _lab()
	assert_str(String(lab.region_id)).is_equal("lab")
	assert_str(lab.display_name()).is_equal("Lab")
	# 60 x 40, plus (chunk 14) 23 columns east for the moat and the bridge's
	# stub, walled off but for the bridge's gap and the stub itself.
	assert_vector(Vector2(lab.cols, lab.rows)).is_equal(Vector2(83, 40))
	assert_array(lab.wall_rects).is_equal([Rect2i(59, 1, 23, 27), Rect2i(59, 32, 23, 7),
		Rect2i(59, 28, 3, 1), Rect2i(59, 31, 3, 1)])
	for x: int in range(1, 59):
		for y: int in range(1, 39):
			var keep: bool = lab.pillars.has(Vector2i(x, y))
			assert_bool(lab.is_interior_wall(Vector2i(x, y))).is_equal(keep)
	assert_bool(lab.is_combat_region).is_false()
	assert_array(lab.clusters()).is_empty()
	assert_object(lab.loot_director()).is_null()
	assert_object(lab.runner_spawner()).is_null()
	# Flat but for the Lab Keep (chunk 12): its walls are the only pillars,
	# a box at tiles x 24 to 36, y 0 to 7, with a 2-tile gap for the gate.
	for cell: Vector2i in lab.pillars:
		var on_side: bool = (cell.x == 24 or cell.x == 36) and cell.y >= 1 and cell.y <= 6
		var on_front: bool = cell.y == 7 and cell.x >= 24 and cell.x <= 36
		assert_bool(on_side or on_front).override_failure_message(str(cell)).is_true()
	assert_int(lab.pillars.size()).is_equal(23)


func test_the_lab_has_a_campfire_spawns_and_enemy_spawn_points() -> void:
	var lab: Region = _lab()
	assert_object(lab.campfire(WorldMap.LAB_CAMPFIRE)).is_not_null()
	assert_object(lab.spawn_marker(&"lab_fire")).is_not_null()
	assert_object(lab.spawn_marker(WorldMap.LAB_START_SPAWN)).is_not_null()
	var points: Node = lab.get_node("EnemySpawns")
	assert_int(points.get_child_count()).is_greater_equal(4)
	var size: Vector2 = lab.world_size()
	for m: Node in points.get_children():
		var at: Vector2 = (m as Node2D).position
		assert_bool(Rect2(Vector2.ZERO, size).has_point(at)).is_true()
		# Out of a cluster's aggro range of where the party arrives.
		assert_float(at.distance_to(lab.spawn_marker(WorldMap.LAB_START_SPAWN).position)) \
				.is_greater(Tuning.globals.cluster_aggro_radius)


func test_the_lab_has_the_debug_tools() -> void:
	var lab: Region = _lab()
	assert_object(lab.get_node_or_null("TuningPanel") as TuningPanel).is_not_null()
	assert_object(lab.get_node_or_null("DebugOverlay") as DebugOverlay).is_not_null()


func test_visiting_the_lab_adds_no_region_to_the_save() -> void:
	_lab()
	assert_bool(_gs.data.has_region(WorldMap.LAB)).is_false()


func test_go_to_lab_from_the_f1_panel_lands_at_the_lab_start() -> void:
	var camp: Region = _camp()
	_p1().take_damage(30.0)
	var hp: float = _p1().party.slots[0].health.current
	var panel: TuningPanel = camp.get_node("TuningPanel") as TuningPanel
	assert_str(panel.go_to_lab_button.text).is_equal("Go to Lab")
	panel.open()
	panel.go_to_lab_button.pressed.emit()
	assert_bool(panel.is_open()).is_false()
	await _frames(2)
	assert_str(String(_router.current_scene_id)).is_equal("lab")
	var start: SpawnMarker = _region().spawn_marker(WorldMap.LAB_START_SPAWN)
	assert_vector(_p1().global_position).is_equal(start.position_for(1))
	# Like a gate: HP carries, nothing rests, the respawn point stays.
	assert_float(_p1().party.slots[0].health.current).is_equal(hp)
	assert_str(String(_gs.data.respawn_campfire)).is_equal("camp")
	assert_str(String(_store_data().respawn_campfire)).is_equal("camp")


func test_go_to_lab_works_from_the_lab_itself_and_the_test_field() -> void:
	_lab()
	(_region().get_node("TuningPanel") as TuningPanel).go_to_lab()
	await _frames(2)
	assert_str(String(_router.current_scene_id)).is_equal("lab")
	_router.go_to(WorldMap.TEST_FIELD, &"field_fire")
	(_region().get_node("TuningPanel") as TuningPanel).go_to_lab()
	await _frames(2)
	assert_str(String(_router.current_scene_id)).is_equal("lab")


func test_the_west_gate_leads_back_to_camp() -> void:
	var lab: Region = _lab()
	# The west gate, and (chunk 13) the Great Tally Works door in the Lab Keep.
	assert_int(lab.gates().size()).is_equal(2)
	var gate: RegionGate = lab.get_node("WestGate") as RegionGate
	assert_bool(lab.gates().has(gate)).is_true()
	assert_bool(lab.gates().has(lab.get_node("TallyWorksDoor") as RegionGate)).is_true()
	assert_str(String(gate.target_scene)).is_equal("camp")
	assert_object(lab.spawn_marker(gate.target_spawn)).is_null()
	_router.go_to(gate.target_scene, gate.target_spawn)
	assert_str(String(_router.current_scene_id)).is_equal("camp")


func test_resting_at_the_lab_campfire_makes_it_the_respawn_point() -> void:
	var lab: Region = _lab()
	lab.rest_at(lab.campfire(WorldMap.LAB_CAMPFIRE))
	assert_str(String(_gs.data.respawn_campfire)).is_equal("lab")
	assert_bool(_store_data().campfires_discovered.has(&"lab")).is_true()


func test_two_rigs_both_arrive_at_the_lab_start() -> void:
	_gs.player_count = 2
	_lab()
	var start: SpawnMarker = _region().spawn_marker(WorldMap.LAB_START_SPAWN)
	assert_int(_region().players().size()).is_equal(2)
	assert_vector(_region().player(1).global_position).is_equal(start.position_for(1))
	assert_vector(_region().player(2).global_position).is_equal(start.position_for(2))


func _store_data() -> SaveData:
	return SaveStore.new(_dir).read().data


func test_spawn_shooter_drops_an_awake_shooter_next_to_player_1() -> void:
	var lab: Region = _lab()
	var panel: TuningPanel = lab.get_node("TuningPanel") as TuningPanel
	assert_str(panel.spawn_shooter_button.text).is_equal("Spawn Shooter")
	var s: Shooter = panel.spawn_shooter()
	assert_object(s).is_not_null()
	assert_bool(s.get_parent() == lab).is_true()
	assert_vector(s.global_position).is_equal(_p1().global_position + TuningPanel.SPAWN_OFFSET)
	assert_bool(s.dormant).is_false()
	assert_bool(s.counts_for_loot).is_false()


func test_spawn_heavy_drops_an_awake_heavy_next_to_player_1() -> void:
	var lab: Region = _lab()
	var panel: TuningPanel = lab.get_node("TuningPanel") as TuningPanel
	assert_str(panel.spawn_heavy_button.text).is_equal("Spawn Heavy")
	var h: Heavy = panel.spawn_heavy()
	assert_object(h).is_not_null()
	assert_bool(h.get_parent() == lab).is_true()
	assert_vector(h.global_position).is_equal(_p1().global_position + TuningPanel.SPAWN_OFFSET)
	assert_bool(h.dormant).is_false()
	assert_bool(h.counts_for_loot).is_false()


func test_spawn_garlic_group_drops_a_ring_walker_a_garlic_shooter_and_a_monk() -> void:
	var lab: Region = _lab()
	var panel: TuningPanel = lab.get_node("TuningPanel") as TuningPanel
	assert_str(panel.spawn_garlic_group_button.text).is_equal("Spawn Garlic Group")
	var group: Array[Enemy] = panel.spawn_garlic_group()
	assert_int(group.size()).is_equal(3)
	assert_bool(group[0] is Walker and not group[0] is GarlicCenserMonk).is_true()
	assert_int(group[0].garlic).is_equal(GarlicRules.Kind.RING)
	assert_bool(group[1] is Shooter).is_true()
	assert_int(group[1].garlic).is_equal(GarlicRules.Kind.BULLETS)
	assert_bool(group[2] is GarlicCenserMonk).is_true()
	assert_int(group[2].garlic).is_equal(GarlicRules.Kind.CENSER)
	for e: Enemy in group:
		assert_bool(e.get_parent() == lab).is_true()
		assert_bool(e.dormant).is_false()
		assert_bool(e.counts_for_loot).is_false()
		assert_object(e.garlic_source).is_not_null()


func test_spawn_patrol_drops_a_dormant_patrol_at_the_far_spawn() -> void:
	var lab: Region = _lab()
	var panel: TuningPanel = lab.get_node("TuningPanel") as TuningPanel
	assert_str(panel.spawn_patrol_button.text).is_equal("Spawn Patrol")
	var c: EncounterCluster = panel.spawn_patrol()
	assert_object(c).is_not_null()
	assert_bool(c.get_parent() == lab).is_true()
	assert_bool(c.is_patrol()).is_true()
	assert_bool(c.is_aggroed()).is_false()
	assert_vector(c.patrol.point_at(0.0)).is_equal(Vector2(1600, 400))
	assert_float(c.patrol.length()).is_equal_approx(480.0, 0.001)
	assert_int(c.members.size()).is_equal(2)
	for e: Enemy in c.members:
		assert_bool(e is Walker).is_true()
		assert_bool(e.dormant).is_true()
		assert_bool(e.counts_for_loot).is_false()
	# Far enough from the west of the Lab to drag it past the leash radius.
	assert_float(c.patrol.nearest_point(Vector2(480, 640)).distance_to(Vector2(480, 640))) \
		.is_greater(Tuning.globals.leash_radius)


func test_the_lab_tester_talks_through_the_interact_sensor_and_saves() -> void:
	var lab: Region = _lab()
	var npc: Talkable = lab.get_node("LabTester") as Talkable
	var p: Player = _p1()
	p.global_position = npc.global_position + Vector2(0, 16)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_bool(p.try_interact()).is_true()
	var box: DialogueBox = p.modal as DialogueBox
	assert_object(box).is_not_null()
	assert_object(box.get_parent()).is_same(p.get_node("HUD"))
	box.auto_step = false
	var ended: Array[bool] = []
	box.finished.connect(func() -> void: ended.append(true))
	for i: int in 60:
		if not ended.is_empty():
			break
		box.press_dash()
		box.press_interact()
		await get_tree().process_frame
	assert_array(ended).has_size(1)
	assert_bool(p.has_modal()).is_false()
	assert_bool(_gs.data.flag(&"lab_npc_met")).is_true()
	assert_bool(_store_data().flag(&"lab_npc_met")).is_true()


func test_the_lab_street_is_a_district_full_of_citizens() -> void:
	var lab: Region = _lab()
	var street: District = District.find(get_tree(), &"lab_street")
	assert_object(street).is_not_null()
	assert_bool(lab.is_ancestor_of(street)).is_true()
	var rect: Rect2 = street.world_rect()
	assert_bool(Rect2(Vector2.ZERO, lab.world_size()).encloses(rect)).is_true()
	var citizens: Array[Citizen] = []
	for node: Node in get_tree().get_nodes_in_group(&"citizens"):
		if lab.is_ancestor_of(node):
			citizens.append(node as Citizen)
	assert_int(citizens.size()).is_greater_equal(4)
	for c: Citizen in citizens:
		assert_object(c.district).is_same(street)
		assert_bool(rect.has_point(c.global_position)).is_true()
		assert_int(c.brain.waypoints.size()).is_greater_equal(2)
		for w: Vector2 in c.brain.waypoints:
			assert_bool(rect.grow(0.01).has_point(w)).is_true()
		assert_int(c.lines.size()).is_greater_equal(1)
	# Away from where the party arrives, so a citizen is not in your face.
	assert_bool(rect.has_point(lab.spawn_marker(WorldMap.LAB_START_SPAWN).global_position)) \
		.is_false()


func test_a_fight_in_the_lab_street_scatters_the_citizens_nearby() -> void:
	var lab: Region = _lab()
	var p: Player = _p1()
	p.global_position = Vector2(960, 900)
	var heavy: Heavy = (lab.get_node("TuningPanel") as TuningPanel).spawn_heavy()
	assert_object(heavy).is_not_null()
	for c: Node in get_tree().get_nodes_in_group(&"citizens"):
		(c as Citizen).process_tick(1.0 / 60.0)
	var running: int = 0
	for c: Node in get_tree().get_nodes_in_group(&"citizens"):
		var citizen: Citizen = c as Citizen
		var near: bool = citizen.global_position.distance_to(heavy.global_position) <= 200.0
		assert_bool(citizen.is_scattering()).is_equal(near)
		if near:
			running += 1
	assert_int(running).is_greater_equal(1)
