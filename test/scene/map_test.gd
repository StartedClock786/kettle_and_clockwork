extends GdUnitTestSuite
## Slice 3 chunk 11 (plan section 4.10): the map and signposts in play, in
## the Lab and camp with a real GameState and router. Entering a district
## marks it visited (saved); unvisited districts read "UNSURVEYED"; Campfires,
## stops and shortcuts show only when discovered or unlocked; the Tax Office
## always; you-are-here follows the player; the map opens at a Campfire and a
## carriage post but not from the HUD; a signpost's label shows within 80 px.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const K := MapModel.Kind

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	_dir = create_temp_dir("map_%d" % Time.get_ticks_usec())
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


func _p(index: int = 1) -> Player:
	return _region().player(index)


func _lab() -> Region:
	_gs.new_game()
	_router.start_game()
	_router.go_to(WorldMap.LAB, WorldMap.LAB_START_SPAWN)
	return _region()


func _camp() -> Region:
	_gs.new_game()
	_router.start_game()
	return _region()


func _on_disk() -> SaveData:
	return SaveStore.new(_dir).read().data


func _physics(n: int = 2) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _district(id: StringName) -> District:
	for d: District in _region().districts():
		if d.district_id == id:
			return d
	return null


func _marker_ids(m: MapModel, kind: int) -> Array[StringName]:
	var out: Array[StringName] = []
	for mk: MapModel.Marker in m.markers_of(kind):
		out.append(mk.id)
	return out


func _campfire_menu(player: Player = null) -> CampfireMenu:
	var who: Player = player if player != null else _p()
	_region().campfire(WorldMap.LAB_CAMPFIRE).interact(who)
	return who.modal as CampfireMenu


# --- districts placed ---

func test_every_world_map_district_is_in_its_scene_and_every_lab_district_is_listed() -> void:
	for id: StringName in WorldMap.DISTRICTS:
		var scene_id: StringName = WorldMap.DISTRICTS[id] as StringName
		var scene: Node = auto_free(
			(load(WorldMap.scene_path(scene_id)) as PackedScene).instantiate())
		var found: bool = false
		for node: Node in scene.find_children("*", "Node2D", true, false):
			if node is District and (node as District).district_id == id:
				found = true
		assert_bool(found).override_failure_message(String(id)).is_true()
	for d: District in _lab().districts():
		assert_bool(WorldMap.DISTRICTS.has(d.district_id)) \
			.override_failure_message(String(d.district_id)).is_true()
		assert_str(String(WorldMap.DISTRICTS[d.district_id])).is_equal("lab")


func test_the_lab_has_three_named_districts_and_a_map_and_camp_has_none() -> void:
	var lab: Region = _lab()
	assert_int(lab.districts().size()).is_equal(3)
	assert_bool(lab.has_map()).is_true()
	for d: District in lab.districts():
		assert_str(d.display_name).is_not_empty()
	_router.go_to(WorldMap.CAMP, &"camp_fire")
	assert_bool(_region().has_map()).is_false()


# --- visiting ---

func test_arriving_marks_the_district_you_stand_in_and_no_other() -> void:
	_lab()
	await _physics()
	assert_array(_gs.data.districts_visited).is_equal([&"lab_yard"])
	assert_array(_on_disk().districts_visited).is_equal([&"lab_yard"])


func test_entering_a_district_marks_it_visited_and_saves() -> void:
	_lab()
	await _physics()
	assert_bool(_gs.is_district_visited(&"lab_street")).is_false()
	_p().global_position = _district(&"lab_street").world_rect().get_center()
	await _physics()
	assert_bool(_gs.is_district_visited(&"lab_street")).is_true()
	assert_array(_on_disk().districts_visited).contains([&"lab_street"])


func test_standing_outside_every_district_visits_nothing() -> void:
	_lab()
	_p().global_position = Vector2(960, 400)  # between the yard and the heights
	await _physics()
	assert_array(_gs.data.districts_visited).is_empty()


func test_a_district_is_visited_only_once() -> void:
	_lab()
	await _physics()
	assert_bool(_gs.visit_district(&"lab_yard")).is_false()
	assert_array(_gs.data.districts_visited).has_size(1)


func test_any_player_visits_for_everyone() -> void:
	_gs.player_count = 2
	_lab()
	await _physics()
	_p(2).global_position = _district(&"lab_heights").world_rect().get_center()
	await _physics()
	assert_bool(_gs.is_district_visited(&"lab_heights")).is_true()


func test_visited_districts_survive_continue() -> void:
	_lab()
	await _physics()
	_p().global_position = _district(&"lab_street").world_rect().get_center()
	await _physics()
	assert_bool(_gs.continue_game()).is_true()
	assert_array(_gs.data.districts_visited).contains([&"lab_yard", &"lab_street"])


func test_f1_visits_every_district_and_saves() -> void:
	var lab: Region = _lab()
	(lab.get_node("TuningPanel") as TuningPanel).visit_all_districts()
	for id: StringName in WorldMap.DISTRICTS:
		assert_bool(_gs.is_district_visited(id)).override_failure_message(String(id)).is_true()
		assert_array(_on_disk().districts_visited).contains([id])


# --- what the map shows ---

func test_unvisited_districts_read_unsurveyed_and_visited_ones_their_names() -> void:
	var lab: Region = _lab()
	await _physics()
	var m: MapModel = lab.map_model()
	assert_str(m.district_label(&"lab_yard")).is_equal("Lab Yard")
	assert_str(m.district_label(&"lab_street")).is_equal(MapModel.UNSURVEYED)
	assert_str(m.district_label(&"lab_heights")).is_equal(MapModel.UNSURVEYED)
	assert_str(m.title).is_equal("Lab")


func test_the_map_frames_the_whole_region() -> void:
	var lab: Region = _lab()
	assert_object(lab.map_model().bounds).is_equal(Rect2(Vector2.ZERO, lab.world_size()))
	var d: District = _district(&"lab_street")
	assert_object(lab.map_model().district(&"lab_street").rect).is_equal(d.world_rect())


func test_a_campfire_shows_only_once_discovered() -> void:
	var lab: Region = _lab()
	assert_array(_marker_ids(lab.map_model(), K.CAMPFIRE)).is_empty()
	lab.discover(lab.campfire(WorldMap.LAB_CAMPFIRE))
	assert_array(_marker_ids(lab.map_model(), K.CAMPFIRE)).is_equal([WorldMap.LAB_CAMPFIRE])


func test_a_carriage_stop_shows_only_once_unlocked() -> void:
	var lab: Region = _lab()
	assert_array(_marker_ids(lab.map_model(), K.STOP)).is_empty()
	_gs.unlock_carriage_stop(WorldMap.LAB_EAST_STOP)
	assert_array(_marker_ids(lab.map_model(), K.STOP)).is_equal([WorldMap.LAB_EAST_STOP])


func test_a_shortcut_shows_only_once_unlocked() -> void:
	var lab: Region = _lab()
	assert_array(_marker_ids(lab.map_model(), K.SHORTCUT)).is_empty()
	var lift: TravelShortcut = lab.shortcuts()[0]
	lift.unlock()
	var shown: Array[MapModel.Marker] = lab.map_model().markers_of(K.SHORTCUT)
	assert_int(shown.size()).is_equal(1)
	assert_vector(shown[0].position).is_equal(lift.top_position())
	assert_vector(shown[0].end).is_equal(lift.bottom_position())


func test_the_tax_office_always_shows() -> void:
	var lab: Region = _lab()
	var tax: Array[MapModel.Marker] = lab.map_model().markers_of(K.TAX_OFFICE)
	assert_int(tax.size()).is_equal(1)
	assert_str(tax[0].text).is_equal("Lab Tax Office")


# --- opening the map ---

func test_the_campfire_menu_has_a_map_row_in_the_lab_but_not_in_camp() -> void:
	_lab()
	assert_array(_campfire_menu().items()).is_equal(["Rest", "Party", "Map", "Ledger"])
	_p().modal.call(&"close")
	_router.go_to(WorldMap.CAMP, &"camp_fire")
	_region().campfire(WorldMap.CAMP_CAMPFIRE).interact(_p())
	assert_array((_p().modal as CampfireMenu).items()).is_equal(["Rest", "Party", "Ledger"])


func test_map_at_the_campfire_opens_in_the_players_hud_and_holds_him() -> void:
	_lab()
	var menu: CampfireMenu = _campfire_menu()
	menu.select_item("Map")
	menu.choose()
	var view: MapView = _p().modal as MapView
	assert_object(view).is_not_null()
	assert_object(view.get_parent()).is_same(_p().get_node("HUD"))
	assert_bool(menu.is_open()).is_false()
	assert_bool(_p().has_modal()).is_true()


func test_closing_a_map_from_the_campfire_goes_back_to_its_menu() -> void:
	_lab()
	var menu: CampfireMenu = _campfire_menu()
	var view: MapView = menu.open_map()
	view.back()
	var again: CampfireMenu = _p().modal as CampfireMenu
	assert_object(again).is_not_null()
	assert_int(again.page).is_equal(CampfireMenu.Page.MAIN)
	assert_bool(view.is_open()).is_false()


func test_every_lab_stop_has_a_map_post_and_camps_has_none() -> void:
	var lab: Region = _lab()
	for s: CarriageStop in lab.carriage_stops():
		var post: MapPost = s.map_post()
		assert_object(post).override_failure_message(String(s.stop_id)).is_not_null()
		assert_bool(post.is_in_group(&"interactables")).is_true()
		assert_bool(post.is_in_group(&"poi")).is_true()
		assert_int(post.collision_layer).is_equal(CollisionLayers.TRIGGERS)
	_router.go_to(WorldMap.CAMP, &"camp_fire")
	assert_object(_region().carriage_stop(WorldMap.CAMP_STOP).map_post()).is_null()


func test_the_map_post_opens_the_map_through_the_sensor() -> void:
	var lab: Region = _lab()
	var post: MapPost = lab.carriage_stop(WorldMap.LAB_WEST_STOP).map_post()
	_p().global_position = post.global_position + Vector2(0, 10)
	await _physics(3)
	assert_bool(_p().try_interact()).is_true()
	var view: MapView = _p().modal as MapView
	assert_object(view).is_not_null()
	view.back()  # from a post: just closes
	assert_bool(_p().has_modal()).is_false()


func test_the_map_post_works_before_the_stop_is_unlocked() -> void:
	var lab: Region = _lab()
	assert_bool(_gs.is_stop_unlocked(WorldMap.LAB_WEST_STOP)).is_false()
	var view: MapView = lab.carriage_stop(WorldMap.LAB_WEST_STOP).map_post().interact(_p())
	assert_object(view).is_not_null()
	view.close()


func test_the_map_opens_on_the_interacting_rig_only() -> void:
	_gs.player_count = 2
	var lab: Region = _lab()
	var view: MapView = lab.carriage_stop(WorldMap.LAB_EAST_STOP).map_post().interact(_p(2))
	assert_object(view.get_parent()).is_same(_p(2).get_node("HUD"))
	assert_bool(_p(1).has_modal()).is_false()
	assert_vector(view.you_are_here()).is_equal(_p(2).global_position)
	view.close()


func test_the_map_is_not_opened_from_the_hud() -> void:
	for action: StringName in InputMap.get_actions():
		assert_bool(String(action).to_lower().contains("map")) \
			.override_failure_message(String(action)).is_false()
	_lab()
	await _physics(3)
	assert_object(_p().get_node("HUD").find_child("MapView", true, false)).is_null()


func test_you_are_here_follows_the_player() -> void:
	var lab: Region = _lab()
	var view: MapView = lab.carriage_stop(WorldMap.LAB_WEST_STOP).map_post().interact(_p())
	assert_vector(view.you_are_here()).is_equal(_p().global_position)
	_p().global_position = Vector2(1500, 300)
	await _frames(2)  # process_frame fires before _process
	assert_vector(view.you_are_here()).is_equal(Vector2(1500, 300))
	view.close()


func test_the_map_shows_what_was_found_when_it_opens() -> void:
	var lab: Region = _lab()
	await _physics()
	_gs.unlock_carriage_stop(WorldMap.LAB_WEST_STOP)
	var view: MapView = lab.carriage_stop(WorldMap.LAB_WEST_STOP).map_post().interact(_p())
	assert_array(view.model.district_labels()) \
		.contains_exactly_in_any_order(["Lab Yard", MapModel.UNSURVEYED, MapModel.UNSURVEYED])
	assert_array(_marker_ids(view.model, K.STOP)).is_equal([WorldMap.LAB_WEST_STOP])
	view.close()


# --- signposts ---

func test_the_lab_has_signposts_that_are_points_of_interest() -> void:
	var lab: Region = _lab()
	assert_int(lab.signposts().size()).is_greater_equal(2)
	for s: Signpost in lab.signposts():
		assert_bool(s.is_in_group(&"poi")).is_true()
		assert_str(s.text).is_not_empty()
	for l: MapLandmark in lab.map_landmarks():
		assert_bool(l.is_in_group(&"poi")).is_true()


func test_a_signposts_label_shows_within_80_px_and_hides_beyond() -> void:
	var lab: Region = _lab()
	var sign: Signpost = lab.signposts()[0]
	_p().global_position = sign.global_position + Vector2(81, 0)
	sign.refresh()
	assert_bool(sign.label_shown).is_false()
	_p().global_position = sign.global_position + Vector2(80, 0)
	sign.refresh()
	assert_bool(sign.label_shown).is_true()
	_p().global_position = sign.global_position + Vector2(0, -300)
	sign.refresh()
	assert_bool(sign.label_shown).is_false()


func test_a_signpost_shows_for_any_player_and_updates_by_itself() -> void:
	_gs.player_count = 2
	var lab: Region = _lab()
	var sign: Signpost = lab.signposts()[0]
	_p(1).global_position = sign.global_position + Vector2(400, 0)
	_p(2).global_position = sign.global_position + Vector2(0, 40)
	await _frames(2)  # process_frame fires before _process
	assert_bool(sign.label_shown).is_true()


func test_in_reach_is_inclusive() -> void:
	var at := Vector2(100, 100)
	assert_bool(Signpost.in_reach([Vector2(180, 100)] as Array[Vector2], at)).is_true()
	assert_bool(Signpost.in_reach([Vector2(180.5, 100)] as Array[Vector2], at)).is_false()
	assert_bool(Signpost.in_reach([] as Array[Vector2], at)).is_false()
