extends GdUnitTestSuite
## The street cats in the built Citadel: five cats in five coats, on dry ground,
## in nobody's way, and Bob's fish out of the eel lady's own basket.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const DT: float = 1.0 / 30.0

var _dir: String
var _gs: Node
var _router: Node


func before_test() -> void:
	_dir = create_temp_dir("cats_%d" % Time.get_ticks_usec())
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
	for cat: StreetCat in _cats():
		cat.set_physics_process(false)
	_region().player(1).set_physics_process(false)
	await get_tree().physics_frame


func after_test() -> void:
	ArtCatalog.reset()
	Tuning.load_all()
	SaveStoreTestHelper.remove_tree(_dir)


func _region() -> Region:
	return _router.current_region()


func _cats() -> Array[StreetCat]:
	var out: Array[StreetCat] = []
	for node: Node in _region().get_node(^"Cats").get_children():
		if node is StreetCat:
			out.append(node as StreetCat)
	return out


func _cat(cat_name: String) -> StreetCat:
	return _region().get_node("Cats/" + cat_name) as StreetCat


func _hero_near(at: Vector2) -> void:
	_region().player(1).global_position = at


func test_five_cats_each_in_a_coat_of_its_own() -> void:
	var coats: Array[StringName] = []
	for cat: StreetCat in _cats():
		assert_bool(cat.body_sprite.is_shown()).is_true()
		assert_bool(coats.has(cat.art_id)).is_false()
		coats.append(cat.art_id)
		# Nobody bumps into them, and nothing can hit or address them.
		assert_int(cat.collision_layer).is_equal(0)
		assert_array(cat.find_children("*", "Area2D", true, false)).is_empty()
		assert_bool(cat.is_in_group(&"citizens") or cat.is_in_group(&"enemies")).is_false()
	assert_int(coats.size()).is_equal(5)


func test_the_box_cat_sleeps_on_its_box_by_day_and_walks_at_night() -> void:
	var cat: StreetCat = _cat("BoxCat")
	var box: CacheSpot = null
	for node: Node in _region().get_node(^"Caches").get_children():
		if (node as CacheSpot).cache_id == &"screen_0_10":
			box = node as CacheSpot
	assert_float(cat.global_position.distance_to(box.global_position)).is_less(100.0)
	assert_bool(cat.visible).is_false()
	assert_str(box.picture_state()).is_equal("cat")
	PhaseOnly.of(cat).apply(DayPhase.NIGHT)
	box.apply_phase(DayPhase.NIGHT)
	assert_bool(cat.visible).is_true()
	assert_str(box.picture_state()).is_equal("idle")


func test_every_cat_walks_its_whole_round_with_dry_feet() -> void:
	for cat: StreetCat in _cats():
		cat.process_mode = Node.PROCESS_MODE_INHERIT
		var been: Dictionary = {}
		var at_stop: Dictionary = {}
		for i: int in roundi(600.0 / DT):
			_hero_near(cat.global_position + Vector2(0, 400))
			cat.process_tick(DT)
			assert_bool(StreetCat.is_dry(cat.global_position)).is_true()
			been[cat.brain.target] = true
			if cat.global_position.distance_to(cat.brain.goal()) < 2.0:
				at_stop[cat.brain.target] = true
			if at_stop.size() == cat.brain.stops.size():
				break
		assert_int(at_stop.size()).override_failure_message(
			"%s was at %s" % [cat.name, at_stop.keys()]).is_equal(cat.brain.stops.size())


func test_bob_takes_a_real_fish_and_she_catches_another() -> void:
	var bob: StreetCat = _cat("Bob")
	var her: Citizen = null
	for node: Node in _region().get_node(^"Citizens").get_children():
		(node as Citizen).set_physics_process(false)
		if (node as Citizen).art_id == &"citizen_eel_seller":
			her = node as Citizen
	Tuning.citizens.catch_eel = 0.0
	Tuning.citizens.catch_trout = 0.0
	_hero_near(Vector2(7300, 6520))
	bob.global_position = bob.brain.stops[2].at
	bob.brain.target = 2
	var rules: FishCatch = her.catching.rules
	var had: int = 0
	var sizes: Array[float] = []
	for i: int in roundi(120.0 / DT):
		her.process_tick(DT)
		if not rules.is_working():
			continue  # he comes when she is at the river
		had = rules.basket.size()
		sizes = rules.basket_sizes.duplicate()
		bob.process_tick(DT)
		if bob.brain.carrying != &"":
			break
	assert_str(bob.brain.carrying).is_equal("fish_roach")
	assert_int(rules.basket.size()).is_equal(had - 1)
	# It is the same fish, as big as it was, and the others keep their sizes.
	assert_float(bob.fish_size).is_equal(sizes.pop_back())
	assert_array(rules.basket_sizes).is_equal(sizes)
	assert_float(bob.global_position.distance_to(her.catching.basket_spot())).is_less(40.0)
	# She does not go home before the basket is full again.
	while rules.is_working():
		her.process_tick(DT)
	assert_int(rules.basket.size()).is_equal(Tuning.citizens.catch_count)
	# And he eats it.
	for i: int in roundi(60.0 / DT):
		bob.process_tick(DT)
		if bob.brain.carrying == &"":
			break
	assert_str(bob.brain.carrying).is_empty()


func test_a_blow_nearby_sends_a_cat_running() -> void:
	var cat: StreetCat = _cat("Tabby")
	_hero_near(cat.global_position + Vector2(300, 0))
	cat.process_tick(DT)
	var from: Vector2 = cat.global_position
	get_tree().call_group(StreetCat.GROUP, &"notice_hit", from + Vector2(60, 0))
	for i: int in 30:
		cat.process_tick(DT)
	assert_bool(cat.brain.is_fleeing()).is_true()
	assert_float(cat.global_position.x).is_less(from.x - 80.0)


func test_inkys_ball_rolls_and_its_thread_stays_where_it_belongs() -> void:
	var cat: StreetCat = _cat("Inky")
	var ball: WoolBall = cat.ball
	_hero_near(cat.global_position + Vector2(0, 300))
	cat.process_tick(DT)
	assert_bool(ball.picture.is_shown()).is_true()
	assert_vector(ball.global_position).is_equal(cat.brain.toy)
	var loose_end: Vector2 = ball.global_position + ball.thread()[0]
	var farthest: float = 0.0
	for i: int in roundi(60.0 / DT):
		cat.process_tick(DT)
		var rolled: float = ball.global_position.x - ball.home.x
		farthest = maxf(farthest, rolled)
		assert_float(ball.picture.rotation).is_equal_approx(rolled / WoolBall.RADIUS, 0.001)
		assert_float((ball.global_position + ball.thread()[0]).distance_to(loose_end)).is_less(3.0)
		if cat.brain.pose() == &"roll":
			break
	assert_float(farthest).is_equal_approx(CatBrain.TOY_ROLL, 1.0)
	assert_float(ball.picture.rotation).is_equal_approx(0.0, 0.01)
