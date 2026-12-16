extends GdUnitTestSuite
## Slice 3 chunk 11 (plan section 4.10): the map and signposts in play, in
## the Lab and camp with a real GameState and router. Entering a district
## marks it visited (saved); unvisited districts read "UNSURVEYED"; Campfires,
## stops and shortcuts show only when discovered or unlocked; the Tax Office
## always; you-are-here follows the player; the map opens at a Campfire and a
## carriage post but not from the HUD; a signpost's label shows within 80 px.
##
## Tests of 0.2 s or more (16 Dec 2026 timing) are in test/slow/map_slow_test.gd;
## tools/test.sh dev leaves that folder out.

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


func test_f1_visits_every_district_and_saves() -> void:
	var lab: Region = _lab()
	(lab.get_node("TuningPanel") as TuningPanel).visit_all_districts()
	for id: StringName in WorldMap.DISTRICTS:
		assert_bool(_gs.is_district_visited(id)).override_failure_message(String(id)).is_true()
		assert_array(_on_disk().districts_visited).contains([id])


func test_you_are_here_follows_the_player() -> void:
	var lab: Region = _lab()
	var view: MapView = lab.carriage_stop(WorldMap.LAB_WEST_STOP).map_post().interact(_p())
	assert_vector(view.you_are_here()).is_equal(_p().global_position)
	_p().global_position = Vector2(1500, 300)
	await _frames(2)  # process_frame fires before _process
	assert_vector(view.you_are_here()).is_equal(Vector2(1500, 300))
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


func test_in_reach_is_inclusive() -> void:
	var at := Vector2(100, 100)
	assert_bool(Signpost.in_reach([Vector2(180, 100)] as Array[Vector2], at)).is_true()
	assert_bool(Signpost.in_reach([Vector2(180.5, 100)] as Array[Vector2], at)).is_false()
	assert_bool(Signpost.in_reach([] as Array[Vector2], at)).is_false()
