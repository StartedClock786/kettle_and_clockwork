extends GdUnitTestSuite
## Slice 5 chunk 5: the painted city coach. It stands at all seven stops of the
## Citadel and nowhere else, on ground that is floor; the coachman and the map
## post hide neither the horse nor the cabin; it is solid and goes
## see-through for a hero of either player behind it.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")

var _dir: String
var _gs: Node
var _router: Node


func before_test() -> void:
	_dir = create_temp_dir("coach_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	var host: Node2D = auto_free(Node2D.new())
	add_child(host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, host)
	add_child(_router)
	_gs.new_game()
	_gs.player_count = 2
	_router.start_game()


func after_test() -> void:
	ArtCatalog.reset()
	SaveStoreTestHelper.remove_tree(_dir)


func _region() -> Region:
	return _router.current_region()


func _stops() -> Array[CarriageStop]:
	var out: Array[CarriageStop] = []
	for node: Node in get_tree().get_nodes_in_group(&"carriage_stops"):
		if _region().is_ancestor_of(node):
			out.append(node as CarriageStop)
	return out


func _citadel() -> Array[CarriageStop]:
	_router.go_to(WorldMap.CITADEL, WorldMap.CITADEL_ENTRY_SPAWN)
	return _stops()


func _floor(at: Vector2) -> bool:
	var ground: TileMapLayer = _region().ground
	return _region().is_floor(ground.local_to_map(ground.to_local(at)))


func test_it_is_at_all_seven_stops_and_the_camp_keeps_its_cart() -> void:
	assert_bool(_stops()[0].coach.picture.is_shown()).is_false()
	var stops: Array[CarriageStop] = _citadel()
	assert_int(stops.size()).is_equal(7)
	for s: CarriageStop in stops:
		assert_bool(s.coach.picture.is_shown()).override_failure_message(s.stop_id).is_true()
		assert_object(s.coach.body).is_not_null()


func test_wheels_hooves_and_map_post_are_on_floor() -> void:
	for s: CarriageStop in _citadel():
		for x: float in range(-148, 173, 16):
			assert_bool(_floor(s.global_position + Vector2(x, 0))).override_failure_message(
				"%s at %d" % [s.stop_id, x]).is_true()
		for dy: float in [0.0, 32.0]:
			assert_bool(_floor(s.map_post().global_position + Vector2(0, dy))) \
				.override_failure_message(s.stop_id).is_true()


func test_nobody_and_nothing_placed_is_covered_by_it() -> void:
	for s: CarriageStop in _citadel():
		var area: Rect2 = s.coach.picture_rect()
		area.end.y = s.global_position.y
		# The map post is past the rear wheel, the coachman beside the seat.
		assert_float(s.map_post().global_position.x - 18.0).is_greater(area.end.x - 16.0)
		for node: Node in get_tree().get_nodes_in_group(&"poi"):
			var thing: Node2D = node as Node2D
			if thing == null or thing == s or s.is_ancestor_of(thing) or not _region().is_ancestor_of(thing):
				continue
			assert_bool(area.has_point(thing.global_position)).override_failure_message(
				"%s covers %s" % [s.stop_id, thing.get_path()]).is_false()


func test_it_goes_see_through_for_either_player_behind_it_and_comes_back() -> void:
	var s: CarriageStop = _citadel()[0]
	for index: int in [1, 2]:
		var p: Player = _region().player(index)
		p.set_physics_process(false)
		p.global_position = s.global_position + Vector2(80, -30)
		s.coach.update_fade()
		assert_float(s.coach.picture.modulate.a).is_equal_approx(Tuning.art.behind_alpha, 0.001)
		p.global_position = s.global_position + Vector2(80, 40)
		s.coach.update_fade()
		assert_float(s.coach.picture.modulate.a).is_equal(1.0)


func test_the_placeholder_comes_back_without_art() -> void:
	ArtCatalog.set_placeholders(true)
	var s: CarriageStop = _citadel()[0]
	await get_tree().process_frame
	assert_bool(s.coach.picture.is_shown()).is_false()


func test_the_guide_leads_to_open_ground_beside_the_coach() -> void:
	for s: CarriageStop in _citadel():
		var at: Vector2 = Guide._middle_of(_region(), _region().district_at(s.global_position))
		var grid: GuideGrid = _region().guide_grid()
		grid.refresh()
		assert_bool(grid.is_open(grid.cell_of(at))).override_failure_message(s.stop_id).is_true()


func test_no_citizens_round_runs_into_a_coach() -> void:
	var solids: Array[Rect2] = []
	for s: CarriageStop in _citadel():
		solids.append(Rect2(s.coach.global_position + s.coach.footprint.position,
			s.coach.footprint.size).grow(Citizen.BODY_RADIUS))
	var checked: int = 0
	for node: Node in get_tree().get_nodes_in_group(&"citizens"):
		var c: Citizen = node as Citizen
		if not _region().is_ancestor_of(c):
			continue
		checked += 1
		var round: Array[Vector2] = c.brain.waypoints
		for i: int in round.size():
			var a: Vector2 = round[i]
			var b: Vector2 = round[(i + 1) % round.size()]
			for k: int in ceili(a.distance_to(b) / 4.0) + 1:
				var at: Vector2 = a.move_toward(b, k * 4.0)
				for r: Rect2 in solids:
					assert_bool(r.has_point(at)).override_failure_message(
						"%s at %s" % [c.name, at]).is_false()
	assert_int(checked).is_greater(30)
