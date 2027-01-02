extends GdUnitTestSuite
## The Grand Funicular in its art (29 Dec 2026, [FunicularArt]): the track meets
## the ground at both stations and lies on its trestles between them; a car waits
## where one can get in; the rider is inside it and gets out unchanged; nothing
## and nobody is lost under the track; the pictures are looks only.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")

var _dir: String
var _region: Region
var _sc: TravelShortcut
var _art: FunicularArt


func before_test() -> void:
	_dir = create_temp_dir("funicular_%d" % Time.get_ticks_usec())
	var gs: Node = auto_free(GAME_STATE.new())
	gs.configure(SaveStore.new(_dir))
	add_child(gs)
	var host: Node2D = auto_free(Node2D.new())
	add_child(host)
	var router: Node = auto_free(SCENE_ROUTER.new())
	router.configure(gs, host)
	add_child(router)
	gs.player_count = 2
	gs.new_game()
	router.start_game()
	router.go_to(WorldMap.CITADEL, WorldMap.CITADEL_ENTRY_SPAWN)
	_region = router.current_region()
	_sc = _region.get_node(^"Shortcuts/GrandFunicular") as TravelShortcut
	_art = _sc.art


func after_test() -> void:
	ArtCatalog.reset()
	SaveStoreTestHelper.remove_tree(_dir)


func _p(index: int = 1) -> Player:
	return _region.player(index)


## Which enemies are awake depends on how many ticks have passed.
func _put_enemies_to_sleep() -> void:
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		node.set(&"sleeping", true)


func _faded() -> int:
	return _art.spans.filter(func(s: Node2D) -> bool: return s.modulate.a < 1.0).size()


func _camera(p: Player) -> Camera2D:
	return p.get_node(^"Camera2D") as Camera2D


func test_the_track_is_on_the_ground_at_both_ends_and_on_every_trestle() -> void:
	assert_bool(_art.is_painted()).is_true()
	assert_float(_art.lift_at(_sc.top_position().y)).is_equal(0.0)
	assert_float(_art.lift_at(_sc.bottom_position().y)).is_equal(0.0)
	assert_int(_art.trestles.size()).is_greater(10)
	for trestle: ArtProp in _art.trestles:
		var y: float = trestle.global_position.y
		assert_float(_art.lift_at(y)).override_failure_message("trestle at %s" % y).is_equal_approx(
			FunicularArt.HEIGHT, 1.0)
		assert_float(trestle.global_position.x).is_equal_approx(_art.x_at(y), 0.01)
		assert_object(trestle.body).is_null()


func test_the_track_never_runs_backwards_on_the_screen() -> void:
	var last: float = -INF
	var y: float = _sc.top_position().y
	while y < _sc.bottom_position().y:
		var at: float = y - _art.lift_at(y)
		assert_float(at).is_greater(last)
		last = at
		y += 5.0


func test_the_spans_join_without_a_gap() -> void:
	for i: int in range(1, _art.span_ground.size()):
		assert_float(_art.span_ground[i].x).is_equal(_art.span_ground[i - 1].y)


func test_closed_below_there_is_a_barrier_and_no_car() -> void:
	assert_bool(_art.barrier.visible).is_true()
	assert_bool(_art.bottom_car.visible).is_false()
	assert_bool(_art.top_car.visible).is_true()


func test_a_stop_block_stands_at_both_ends_of_the_track() -> void:
	var top: ArtProp = _art.top_stop
	var bottom: ArtProp = _art.bottom_stop
	for stop: ArtProp in [top, bottom]:
		assert_bool(stop.picture.is_shown()).is_true()
		assert_object(stop.body).is_null()
		assert_float(stop.position.x).is_equal_approx(_art.x_at(stop.position.y), 1.0)
	assert_str(String(top.state)).is_equal("front")
	# The lower one: before the car and the barrier, behind a hero at the end.
	assert_float(bottom.position.y).is_between(_art.bottom_car.position.y + 1.0, _sc.bottom_position().y - 1.0)
	assert_float(bottom.position.y).is_greater(_art.barrier.position.y)
	# The upper one shows over the roof of the waiting car.
	assert_float(top.picture_rect().position.y).is_less(_art.top_car.picture_rect().position.y - 10.0)


func test_the_rider_sits_in_the_car_and_gets_out_as_before() -> void:
	var p: Player = _p()
	var ride: ShortcutRide = _sc.use(_sc.top_end, p)
	assert_bool(p.visible).is_false()
	ride.advance(ride.duration / 2.0)
	var car: ArtProp = _art.ride_cars[ride]
	assert_vector(p.global_position).is_equal_approx(_sc.point_at(0.5), Vector2(0.1, 0.1))
	assert_float(car.global_position.y).is_equal(p.global_position.y - FunicularArt.CAR_BEHIND)
	assert_float(car.picture.position.y).is_equal(-FunicularArt.HEIGHT)
	assert_float(_camera(p).offset.y).is_equal(-FunicularArt.HEIGHT)
	assert_bool(_art.top_car.visible or _art.bottom_car.visible).is_false()
	assert_bool(_p(2).visible).is_true()
	assert_float(_camera(_p(2)).offset.y).is_equal(0.0)
	ride.advance(ride.duration)
	assert_vector(p.global_position).is_equal(_sc.bottom_position())
	assert_bool(p.visible).is_true()
	assert_float(_camera(p).offset.y).is_equal(0.0)
	assert_int(_art.ride_cars.size()).is_equal(0)
	assert_bool(_art.top_car.visible and _art.bottom_car.visible).is_true()
	assert_bool(_art.barrier.visible).is_false()


func test_a_ride_cut_short_never_leaves_the_hero_hidden() -> void:
	var ride: ShortcutRide = _sc.use(_sc.top_end, _p())
	ride.advance(2.0)
	ride.close()
	assert_bool(_p().visible).is_true()
	ride = _sc.start_ride(_p(), false)
	ride.advance(2.0)
	ride.free()
	assert_bool(_p().visible).is_true()
	assert_float(_camera(_p()).offset.y).is_equal(0.0)


func test_two_riders_have_a_car_each() -> void:
	_sc.unlock()
	var down: ShortcutRide = _sc.start_ride(_p(1), true)
	var up: ShortcutRide = _sc.start_ride(_p(2), false)
	down.advance(1.0)
	up.advance(1.0)
	assert_int(_art.ride_cars.size()).is_equal(2)
	down.advance(100.0)
	assert_bool(_p(1).visible).is_true()
	assert_bool(_p(2).visible).is_false()
	assert_bool(_art.bottom_car.visible).is_false()
	up.advance(100.0)
	assert_bool(_art.bottom_car.visible).is_true()


func test_only_the_track_over_a_hero_goes_see_through() -> void:
	_put_enemies_to_sleep()
	for y: float in [2300.0, 4300.0, 5700.0]:
		_p().global_position = Vector2(_art.x_at(y), y)
		_art.update_fade()
		assert_int(_faded()).override_failure_message("%d at %s" % [_faded(), y]).is_between(1, 2)
		for span: Node2D in _art.spans:
			assert_bool(span.modulate.a == 1.0 or is_equal_approx(span.modulate.a, Tuning.art.behind_alpha)).is_true()


func test_an_awake_enemy_is_seen_under_the_track_and_a_sleeping_one_changes_nothing() -> void:
	_put_enemies_to_sleep()
	var enemy: Node2D = get_tree().get_nodes_in_group(&"enemies")[0] as Node2D
	enemy.global_position = Vector2(_art.x_at(4300.0), 4300.0)
	_art.update_fade()
	assert_int(_faded()).is_equal(0)
	enemy.set(&"sleeping", false)
	_art.update_fade()
	assert_int(_faded()).is_between(1, 2)


func test_no_trestle_stands_before_a_person_a_door_or_a_marker() -> void:
	var near: Array[Node2D] = [_region.get_node(^"Edmund") as Node2D]
	for node: Node in _region.get_node(^"Doors").get_children():
		near.append(node as Node2D)
	for trestle: ArtProp in _art.trestles:
		var picture: Rect2 = trestle.picture_rect()
		for thing: Node2D in near:
			if thing.global_position.y <= trestle.global_position.y:
				assert_bool(picture.has_point(thing.global_position - Vector2(0, 20))).override_failure_message(
					"%s behind %s" % [thing.name, trestle.position]).is_false()


func test_a_hero_can_walk_to_both_ends_past_the_stations() -> void:
	var space: PhysicsDirectSpaceState2D = _region.get_world_2d().direct_space_state
	await get_tree().physics_frame
	for end: Vector2 in [_sc.top_position(), _sc.bottom_position()]:
		for off: Vector2 in [Vector2.ZERO, Vector2(60, 0), Vector2(120, 0), Vector2(0, 40)]:
			var query := PhysicsPointQueryParameters2D.new()
			query.position = end + off
			query.collision_mask = CollisionLayers.WORLD
			assert_array(space.intersect_point(query)).is_empty()


func test_without_the_pictures_everything_is_as_before() -> void:
	ArtCatalog.set_placeholders(true)
	_art.refresh()
	assert_bool(_sc.is_painted()).is_false()
	assert_bool(_art.visible).is_false()
	var ride: ShortcutRide = _sc.use(_sc.top_end, _p())
	ride.advance(4.0)
	assert_bool(_p().visible).is_true()
	assert_float(_camera(_p()).offset.y).is_equal(0.0)
	ride.advance(4.1)
	assert_vector(_p().global_position).is_equal(_sc.bottom_position())
