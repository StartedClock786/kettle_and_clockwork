extends GdUnitTestSuite
## Slice 5.5 chunk 2, the slow half (plan sections 4.3, 4.4 and 5): the Guide's
## ways in the Citadel and the Lab against the real walls (physics, not the
## Guide's own grid), what opens and shuts, *Collateral* and the Lab errand led
## from step to step, and a fight that is the same with and without it.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const RULES_TEST: GDScript = preload("res://test/unit/quest_rules_test.gd")
const O := QuestStageDef.Objective
const Mode := QuestStageDef.GuideMode
const TICK: float = 1.0 / 60.0

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	Tuning.load_all()
	_dir = create_temp_dir("guide_%d" % Time.get_ticks_usec())
	_host = auto_free(Node2D.new())
	add_child(_host)
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, _host)
	add_child(_router)


func after_test() -> void:
	Tuning.load_all()
	SaveStoreTestHelper.remove_tree(_dir)


func _region() -> Region:
	return _router.current_region()


func _p(index: int = 1) -> Player:
	return _region().player(index)


func _goal(scene: StringName, node: StringName, district: StringName = &"") -> GuideGoal:
	var g := GuideGoal.new()
	g.scene = scene
	g.node = node
	g.district = district
	return g


## A started, followed errand whose one step wants [param goals].
func _errand(goals: Array[GuideGoal], mode: Mode = Mode.SPOT, players: int = 1) -> QuestStageDef:
	var s: QuestStageDef = RULES_TEST.stage(O.TALK, &"errand_end", "Do the errand.")
	s.guide_goals = goals
	s.guide_mode = mode
	var defs: Array[QuestDef] = [RULES_TEST.quest(&"errand", [s] as Array[QuestStageDef])]
	_gs.player_count = players
	_gs.new_game()
	_gs.set_quest_defs(defs)
	_gs.quests.state.start(&"errand")
	_gs.follow_quest(&"errand")
	_router.start_game()
	return s


func _end_of(p: Player) -> Vector2:
	return p.guide_trail.end_point()


const LANDINGS: Array[Vector2] = [Vector2(5760, 7600), Vector2(5760, 5850), Vector2(5760, 4700),
	Vector2(5760, 3600), Vector2(5760, 2500), Vector2(5760, 1550)]
## Shut in a new game: behind the falls, and behind the Tax Office gate.
const SHUT: Array[StringName] = [&"water_gaol", &"great_tally_works"]


func _citadel(spawn: StringName = WorldMap.CITADEL_ENTRY_SPAWN) -> Region:
	_router.go_to(WorldMap.CITADEL, spawn)
	return _region()


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _route_to(node: String) -> PackedVector2Array:
	return _region().guide_grid().route(LANDINGS[0], (_region().get_node(node) as Node2D).global_position)


## The first place on [param way] where a hero would touch something solid, as
## physics says; INF when there is none. The last steps are left out: a goal
## may stand against a wall.
func _touches(way: PackedVector2Array) -> Vector2:
	var hero := CircleShape2D.new()
	hero.radius = 10.0
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = hero
	query.collision_mask = CollisionLayers.WORLD
	var space: PhysicsDirectSpaceState2D = _region().get_world_2d().direct_space_state
	var end: Vector2 = way[way.size() - 1]
	for i: int in range(1, way.size()):
		var steps: int = maxi(ceili(way[i - 1].distance_to(way[i]) / 8.0), 1)
		for k: int in steps:
			var at: Vector2 = way[i - 1].lerp(way[i], float(k) / steps)
			if at.distance_to(end) < 40.0:
				continue
			query.transform = Transform2D(0.0, at)
			if not space.intersect_shape(query, 1).is_empty():
				return at
	return Vector2.INF


# --- no wrong lines ---

func test_every_open_door_has_a_way_from_every_landing_that_touches_no_wall() -> void:
	_errand([])
	var r: Region = _citadel()
	await _frames(3)
	var grid: GuideGrid = r.guide_grid()
	for y: int in r.rows:
		for x: int in r.cols:
			if grid.is_open(Vector2i(x, y)) and not r.is_floor(Vector2i(x, y)):
				fail("open but no floor: %d, %d" % [x, y])
				return
	var missing: Array[String] = []
	var wrong: Array[String] = []
	for gate: RegionGate in r.gates():
		if SHUT.has(gate.target_scene) or (gate is CampDoor and (gate as CampDoor).door_id == &"citadel_keep"):
			continue
		for from: Vector2 in LANDINGS:
			var way: PackedVector2Array = grid.route(from, gate.global_position)
			if way.is_empty():
				missing.append("%s from %s" % [gate.name, from])
				continue
			# What the ribbon draws, over its whole length.
			var hit: Vector2 = _touches(grid.straighten(way))
			if hit != Vector2.INF:
				wrong.append("%s from %s at %s" % [gate.name, from, hit])
	assert_array(missing).is_empty()
	assert_array(wrong).is_empty()


func test_every_buildings_way_out_can_be_reached() -> void:
	_errand([])
	var missing: Array[String] = []
	for id: StringName in WorldMap.SCENES:
		if not WorldMap.scene_path(id).contains("/interiors/"):
			continue
		_router.go_to(id, &"door")
		var ways: Array[Guide.Spot] = Guide._doors(_region(), [WorldMap.CITADEL], true)
		if Guide._nearest(_region(), _p().global_position, ways) == null:
			missing.append(String(id))
	assert_array(missing).is_empty()


# --- what opens and shuts ---

func test_the_shut_gate_ends_the_way_and_the_open_one_does_not() -> void:
	_errand([_goal(WorldMap.GREAT_TALLY_WORKS, &"someone")])
	_citadel()
	_p().global_position = LANDINGS[5]
	assert_float(_p().ask_guide().length).is_less(0.0)
	assert_object(_p().guide_trail).is_null()
	_gs.data.set_flag(StampBook.KEPT_FLAG, true)
	(_region().get_node("TaxOfficeGate") as TaxOfficeGate).refresh()
	assert_float(_p().ask_guide().length).is_greater(0.0)
	assert_object(_p().guide_trail).is_not_null()


func test_the_bridge_is_a_way_only_once_it_is_down() -> void:
	_errand([])
	_citadel()
	var bridge: Drawbridge = _region().get_node("Drawbridge") as Drawbridge
	var far := bridge.global_position + Vector2(bridge.size.x / 2.0 + 120.0, 0)
	var grid: GuideGrid = _region().guide_grid()
	assert_bool(grid.is_open(grid.cell_of(far))).is_true()
	assert_array(grid.route(LANDINGS[0], far)).is_empty()
	_gs.data.set_flag(Drawbridge.CITADEL_FLAG, true)
	bridge.step(1.0)
	assert_array(_region().guide_grid().route(LANDINGS[0], far)).is_empty()
	bridge.step(1.1)
	assert_array(_region().guide_grid().route(LANDINGS[0], far)).is_not_empty()


func test_the_gaol_is_led_to_only_while_the_falls_let_you_by() -> void:
	_errand([_goal(&"water_gaol", &"someone")])
	_citadel()
	var falls: FallsCurtain = _region().get_node("FallsCurtain") as FallsCurtain
	_p().global_position = Vector2(3200, 6700)
	assert_object(_p().ask_guide()).is_not_null()
	assert_object(_p().guide_trail).is_null()
	_gs.data.set_flag(FallsCurtain.STOPPED_FLAG, true)
	falls.step(3.1)
	await _frames(2)
	_p().ask_guide()
	assert_object(_p().guide_trail).is_not_null()
	assert_vector(_end_of(_p())).is_equal(falls.door.global_position)


func test_the_toll_house_is_gone_round_and_once_it_folds_its_ground_is_free() -> void:
	_errand([_goal(&"toll_house", &"someone")])
	_citadel()
	var site: TollHouseSite = _region().get_node("TollHouseSite") as TollHouseSite
	var middle: Vector2 = site.global_position + TollHouseSite.FRONT.get_center()
	var grid: GuideGrid = _region().guide_grid()
	assert_bool(grid.is_open(grid.cell_of(middle))).is_false()
	_p().global_position = site.global_position + Vector2(-500, 60)
	_p().ask_guide()
	assert_vector(_end_of(_p())).is_equal(site.global_position)
	_gs.data.quests[StructurallyUnsound.QUEST] = {"stage": StructurallyUnsound.RETURN_STAGE, "done": false}
	site.refresh()
	await _frames(2)
	assert_bool(_region().guide_grid().is_open(grid.cell_of(middle))).is_true()
	# No door any more, so no ribbon to it.
	_p().ask_guide()
	assert_object(_p().guide_trail).is_null()


# --- rules ---

func test_at_the_wrong_time_it_leads_to_the_nearest_kettle_not_the_camp_gate() -> void:
	var s: QuestStageDef = _errand([_goal(WorldMap.CITADEL, &"edmund", &"bakers_row")])
	s.guide_phase = DayPhase.Show.NIGHT
	_citadel()
	for i: int in LANDINGS.size():
		_p().global_position = LANDINGS[i]
		assert_str(_p().ask_guide().text).is_equal("Do the errand.\nRest until night.")
		var district: StringName = _region().district_at(LANDINGS[i]).district_id
		assert_str(String(_region().district_at(_end_of(_p())).district_id)).is_equal(String(district))
	# At the camp gate itself: still a kettle.
	_p().global_position = _region().spawn_marker(WorldMap.CITADEL_ENTRY_SPAWN).global_position
	Tuning.guide.trail_length = 5000.0
	_p().ask_guide()
	var ends_at_a_kettle: bool = _region().camp_doors().any(func(d: CampDoor) -> bool:
		return d.global_position.is_equal_approx(_end_of(_p())))
	assert_bool(ends_at_a_kettle).is_true()


func test_an_area_stops_at_the_edge_of_its_district() -> void:
	_errand([_goal(WorldMap.CITADEL, &"", &"garrison_steps"),
		_goal(WorldMap.CITADEL, &"", &"bureau_terrace")], Mode.AREA)
	_citadel()
	Tuning.guide.trail_length = 9000.0
	_p().global_position = LANDINGS[1]
	_p().ask_guide()
	var d: District = _region().district_at(LANDINGS[2])
	var end: Vector2 = _end_of(_p())
	assert_bool(d.contains(end)).is_true()
	assert_float(d.world_rect().end.y - end.y).is_less(33.0)
	_p().global_position = LANDINGS[2]
	assert_str(_p().ask_guide().text).is_equal("Do the errand.\nSomewhere around here.")
	assert_object(_p().guide_trail).is_null()


func test_every_district_can_be_an_area() -> void:
	for lab: bool in [false, true]:
		_errand([])
		if lab:
			_router.go_to(WorldMap.LAB, WorldMap.LAB_START_SPAWN)
		else:
			_citadel()
			_gs.data.set_flag(StampBook.KEPT_FLAG, true)
			(_region().get_node("TaxOfficeGate") as TaxOfficeGate).refresh()
		for d: District in _region().districts():
			var spots: Array[Guide.Spot] = [Guide.Spot.new(Guide._middle_of(_region(), d), null, d)]
			assert_object(Guide._nearest(_region(), _p().global_position, spots)) \
				.override_failure_message(String(d.district_id)).is_not_null()


func test_a_long_walk_names_the_goals_carriage_stop_once_it_is_unlocked() -> void:
	_errand([_goal(&"hall_of_windows", &"someone", &"bureau_terrace")])
	_citadel()
	_p().global_position = LANDINGS[0]
	assert_str(_p().ask_guide().text).is_equal("Do the errand.")
	_gs.data.carriage_stops_unlocked.append(&"citadel_bureau")
	assert_str(_p().ask_guide().text).is_equal("Do the errand.\nCarriage: Bureau Terrace")
	_p().global_position = LANDINGS[3]
	assert_str(_p().ask_guide().text).is_equal("Do the errand.")


# --- the two quests that have goals ---

## Presses G and walks the whole way at once: the ribbon's own end must lie on
## it. Returns where it leads.
func _walk() -> Vector2:
	Tuning.guide.trail_length = 100000.0
	Tuning.guide.near_distance = 0.0
	_p().ask_guide()
	assert_object(_p().guide_trail).is_not_null()
	return _end_of(_p())


func test_collateral_is_led_from_step_to_step_through_the_doors() -> void:
	_gs.new_game()
	_router.start_game()
	_gs.quests.state.start(Collateral.QUEST)
	_gs.follow_quest(Collateral.QUEST)
	assert_vector(_walk()).is_equal(_region().get_node("KettleDoor").global_position)
	_citadel()
	assert_vector(_walk()).is_equal(_region().get_node("Edmund").global_position)
	await _frames(1)
	assert_vector(_touches(_p().guide_trail.points)).is_equal(Vector2.INF)
	_gs.quest_event(O.TALK, Collateral.EDMUND)
	assert_vector(_walk()).is_equal(_region().get_node("Doors/CollateralWardDoor").global_position)
	_router.go_to(Collateral.WARD, &"door")
	assert_vector(_walk()).is_equal(_region().get_node("WardMatron").global_position)
	_gs.quest_event(O.TALK, Collateral.MATRON)
	assert_vector(_walk()).is_equal(_region().get_node("WardIvy").global_position)
	_gs.quest_event(O.TALK, Collateral.IVY)
	assert_vector(_walk()).is_equal(_region().get_node("ExitGate").global_position)
	_citadel(&"collateral_ward_door")
	assert_vector(_walk()).is_equal(_region().get_node("Edmund").global_position)
	# He is only there by day.
	_region().set_phase(DayPhase.NIGHT)
	var kettle: Vector2 = _walk()
	assert_str(_p().last_lead.text).ends_with("\nRest until day.")
	assert_vector(kettle).is_equal(_region().get_node("CampDoors/CitadelBakersRow").global_position)


func test_the_lab_errand_is_led_from_step_to_step() -> void:
	_gs.new_game()
	_router.start_game()
	_gs.quests.state.start(&"quest_lab_errand")
	_gs.follow_quest(&"quest_lab_errand")
	_router.go_to(WorldMap.LAB, WorldMap.LAB_START_SPAWN)
	for want: String in ["LabClerk", "LabShelf", "LabClerk"]:
		var at: Vector2 = _walk()
		assert_vector(at).is_equal(_region().get_node(want).global_position)
		await _frames(1)
		assert_vector(_touches(_p().guide_trail.points)).is_equal(Vector2.INF)
		if want == "LabShelf":
			_gs.quest_event(O.REACH, &"lab_shelf")
		else:
			_gs.quest_event(O.TALK, &"lab_clerk")
	assert_bool(_gs.quests.state.is_done(&"quest_lab_errand")).is_true()


func test_every_goal_there_is_stands_in_its_scene() -> void:
	_gs.new_game()
	_router.start_game()
	var checked: int = 0
	for quest: QuestDef in _gs.quests.defs.values():
		for s: QuestStageDef in quest.stages:
			for g: GuideGoal in s.guide_goals:
				if g.node == &"":
					continue
				_router.go_to(g.scene, WorldMap.CITADEL_ENTRY_SPAWN if g.scene == WorldMap.CITADEL \
					else (WorldMap.LAB_START_SPAWN if g.scene == WorldMap.LAB else &"door"))
				var node: Node2D = Guide.find_goal(_region(), g.node)
				assert_object(node).override_failure_message(
					"%s: %s in %s" % [quest.quest_id, g.node, g.scene]).is_not_null()
				var only: PhaseOnly = PhaseOnly.of(node)
				assert_int(s.guide_phase).override_failure_message("%s: %s" % [quest.quest_id, g.node]) \
					.is_equal(only.when if only != null else DayPhase.Show.BOTH)
				checked += 1
	assert_int(checked).is_greater_equal(7)


# --- nothing in play changes ---

## A scripted fight against a walker; the hero walks and punches. Returns every
## tick's positions, hits and HP.
func _fight(with_guide: bool) -> Array:
	_errand([_goal(WorldMap.CITADEL, &"edmund")])
	_router.go_to(WorldMap.TEST_FIELD, &"field_fire")
	var region: Region = _region()
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		node.free()
	region.loot_director().auto_step = false
	var p: Player = _p()
	p.set_physics_process(false)
	p.global_position = Vector2(1500, 640)
	var e: Enemy = (load("res://scenes/walker.tscn") as PackedScene).instantiate() as Enemy
	region.add_child(e)
	e.set_physics_process(false)
	e.global_position = p.global_position + Vector2(60, 10)
	e.health = Health.new(5000.0)
	var log: Array = []
	e.damaged.connect(func(r: DamageResult) -> void: log.append(["hit", r.final_damage]))
	p.hurt.connect(func(amount: float) -> void: log.append(["hurt", amount]))
	var ribbons: int = 0
	for i: int in 240:
		await get_tree().physics_frame
		if with_guide and i % 20 == 0:
			p.ask_guide()
			ribbons += int(p.guide_trail != null)
		var move := Vector2.from_angle(i * 0.05)
		p.step(TICK, move, (e.global_position - p.global_position).normalized(), i % 90 == 80,
			false, i % 30 < 15)
		e.process_tick(TICK)
		log.append([p.global_position, p.velocity, e.global_position, p.party.active_slot().health.current])
	assert_int(ribbons).is_equal(12 if with_guide else 0)
	return log


func test_a_fight_is_the_same_with_the_guide_and_without() -> void:
	var without: Array = await _fight(false)
	var with_it: Array = await _fight(true)
	assert_bool(without.any(func(l: Array) -> bool: return l[0] is String and l[0] == "hit")).is_true()
	assert_int(with_it.size()).is_equal(without.size())
	for i: int in mini(without.size(), with_it.size()):
		if without[i] != with_it[i]:
			fail("entry %d: %s without, %s with" % [i, str(without[i]), str(with_it[i])])
			return


# --- in a building ---

func _ward() -> void:
	_router.go_to(Collateral.WARD, &"door")


## Something solid in the way, in the region.
func _wall(rect: Rect2) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.collision_layer = CollisionLayers.WORLD
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = rect.size
	shape.shape = box
	shape.position = rect.get_center()
	body.add_child(shape)
	_region().add_child(body)
	return body


func test_the_grid_is_the_floor_minus_what_stands_on_it() -> void:
	_errand([])
	for scene: StringName in [WorldMap.CAMP, Collateral.WARD, &"toll_house"]:
		if scene != WorldMap.CAMP:
			_router.go_to(scene, &"door")
		var r: Region = _region()
		var grid: GuideGrid = r.guide_grid()
		for y: int in r.rows:
			for x: int in r.cols:
				var cell := Vector2i(x, y)
				var tile := Rect2(Vector2(cell) * Region.TILE, Vector2.ONE * Region.TILE)
				var open: bool = r.is_floor(cell) and not grid.solids.any(
						func(s: Rect2) -> bool: return s.intersects(tile))
				if grid.is_open(cell) != open:
					fail("%s %s: open %s" % [scene, cell, grid.is_open(cell)])
					return


func test_in_a_building_it_leads_to_the_person_or_the_way_out() -> void:
	var s: QuestStageDef = _errand([_goal(Collateral.WARD, Collateral.MATRON)])
	Tuning.guide.near_distance = 0.0
	_ward()
	_p().ask_guide()
	assert_vector(_end_of(_p())).is_equal(_region().get_node("WardMatron").global_position)
	s.guide_goals = [_goal(&"barracks", &"someone")]
	_p().ask_guide()
	assert_vector(_end_of(_p())).is_equal(_region().get_node("ExitGate").global_position)


func test_a_shut_door_is_not_led_to() -> void:
	_errand([_goal(&"barracks", &"someone")])
	_ward()
	(_region().get_node("ExitGate") as RegionGate).monitoring = false
	assert_float(_p().ask_guide().length).is_less(0.0)
	assert_object(_p().guide_trail).is_null()


func test_of_several_goals_it_takes_the_nearest_on_foot() -> void:
	_errand([_goal(Collateral.WARD, Collateral.IVY), _goal(Collateral.WARD, Collateral.MATRON)])
	Tuning.guide.near_distance = 0.0
	_ward()
	_p().global_position = Vector2(300, 150)
	_p().ask_guide()
	assert_vector(_end_of(_p())).is_equal(_region().get_node("WardMatron").global_position)
	# Nearer in a straight line, but behind a wall with a way round at the
	# far end: now Ivy is nearer.
	_wall(Rect2(318, 32, 20, 190))
	_p().ask_guide()
	assert_vector(_end_of(_p())).is_equal(_region().get_node("WardIvy").global_position)


func test_someone_who_left_or_is_away_is_not_led_to() -> void:
	_errand([_goal(Collateral.WARD, Collateral.IVY)])
	_ward()
	assert_object(Guide.find_goal(_region(), Collateral.IVY)).is_not_null()
	_gs.data.set_flag(Collateral.LEFT_FLAG, true)
	_ward()
	var found: Guide.Lead = _p().ask_guide()
	assert_object(_p().guide_trail).is_null()
	assert_str(found.text).is_equal("Do the errand.")
	var matron: Node2D = _region().get_node("WardMatron")
	matron.visible = false
	assert_object(Guide.find_goal(_region(), Collateral.MATRON)).is_null()


func test_a_place_says_the_rest_is_up_to_you() -> void:
	# The room itself.
	var s: QuestStageDef = _errand([_goal(Collateral.WARD, &"")], Mode.PLACE)
	_ward()
	assert_str(_p().ask_guide().text).is_equal("Do the errand.\nThe rest is up to you.")
	assert_object(_p().guide_trail).is_null()
	# A place in the room: only once there.
	s.guide_goals = [_goal(Collateral.WARD, Collateral.MATRON)]
	Tuning.guide.near_distance = 60.0
	assert_str(_p().ask_guide().text).is_equal("Do the errand.")
	_p().global_position = _region().get_node("WardMatron").global_position + Vector2(0, 30)
	assert_str(_p().ask_guide().text).is_equal("Do the errand.\nThe rest is up to you.")
