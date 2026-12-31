extends GdUnitTestSuite
## The gulls in the built Citadel: only by day, on dry ground or on top of what
## is painted there, in nobody's way, and up when somebody comes.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const DT: float = 1.0 / 30.0

var _dir: String
var _gs: Node
var _router: Node


func before_test() -> void:
	_dir = create_temp_dir("gulls_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	var host: Node2D = auto_free(Node2D.new())
	add_child(host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, host)
	add_child(_router)
	_gs.new_game()
	_router.start_game()
	_router.go_to(WorldMap.CITADEL, WorldMap.CITADEL_ENTRY_SPAWN)
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		node.process_mode = Node.PROCESS_MODE_DISABLED
	for node: Node in _region().find_children("*", "RunnerSpawner", true, false):
		node.process_mode = Node.PROCESS_MODE_DISABLED
	for gull: Gull in _gulls():
		gull.set_physics_process(false)
	_region().player(1).set_physics_process(false)
	await get_tree().physics_frame


func after_test() -> void:
	ArtCatalog.reset()
	Tuning.load_all()
	SaveStoreTestHelper.remove_tree(_dir)


func _region() -> Region:
	return _router.current_region()


func _gulls() -> Array[Gull]:
	var out: Array[Gull] = []
	for node: Node in _region().get_node(^"Gulls").get_children():
		if node is Gull:
			out.append(node as Gull)
	return out


func _hero_at(at: Vector2) -> void:
	_region().player(1).global_position = at


func test_they_are_there_by_day_and_nobody_can_touch_them() -> void:
	assert_int(_gulls().size()).is_equal(9)
	for gull: Gull in _gulls():
		assert_bool(gull.visible).is_true()
		assert_bool(gull.body_sprite.is_shown()).is_true()
		assert_array(gull.find_children("*", "CollisionObject2D", true, false)).is_empty()
		assert_bool(gull.is_in_group(&"citizens") or gull.is_in_group(&"enemies")).is_false()
		PhaseOnly.of(gull).apply(DayPhase.NIGHT)
		assert_bool(gull.visible).is_false()


func test_on_the_ground_they_stand_dry() -> void:
	for gull: Gull in _gulls():
		for p: GullBrain.Perch in gull.brain.perches:
			if p.height == 0.0:
				assert_bool(StreetCat.is_dry(p.at)).override_failure_message(
					"%s stands in the water at %s" % [gull.name, p.at]).is_true()


func test_on_a_boat_they_rise_and_fall_with_it() -> void:
	var gull: Gull = _region().get_node(^"Gulls/Gull8") as Gull
	var boat: MooredBoat = _region().get_node(^"Boats/MooredBarge") as MooredBoat
	_hero_at(gull.global_position + Vector2(-600, 0))
	for bob: float in [1.5, -1.5]:
		boat.picture.position.y = bob
		gull.process_tick(0.0)
		assert_float(gull.body_sprite.position.y).is_equal_approx(bob - gull.brain.height, 0.001)


func test_every_gull_flies_up_from_a_hero_and_sits_down_elsewhere() -> void:
	for gull: Gull in _gulls():
		var from: Vector2 = gull.global_position
		_hero_at(from + Vector2(40, 60))
		gull.process_tick(DT)
		assert_str(gull.brain.pose()).is_equal("fly")
		assert_str(String(gull.body_sprite.animation)).is_equal("fly")
		for i: int in roundi(15.0 / DT):
			gull.process_tick(DT)
			if gull.brain.state == GullBrain.State.SIT:
				break
		assert_int(gull.brain.state).is_equal(GullBrain.State.SIT)
		assert_float(gull.global_position.distance_to(from)).is_greater(60.0)


func test_a_blow_nearby_sends_a_gull_up() -> void:
	var gull: Gull = _gulls()[0]
	_hero_at(gull.global_position + Vector2(300, 100))
	gull.process_tick(DT)
	assert_int(gull.brain.state).is_equal(GullBrain.State.SIT)
	# The way a hit tells everybody.
	var enemy: Enemy = get_tree().get_first_node_in_group(&"enemies") as Enemy
	enemy.global_position = gull.global_position + Vector2(120, 0)
	enemy._alert_citizens()
	gull.process_tick(DT)
	assert_int(gull.brain.state).is_equal(GullBrain.State.FLY)
