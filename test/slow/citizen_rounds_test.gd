extends GdUnitTestSuite
## The citizens' daily rounds in the built Citadel (user, 28 Dec 2026). Each
## one gets all the way round on foot, along and across the street and never
## diagonally, and the Eel-Monger's round is at her own shop.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const DT: float = 1.0 / 30.0
## The longest a round may take, seconds.
const LONGEST: float = 120.0

var _dir: String
var _router: Node


func before_test() -> void:
	_dir = create_temp_dir("rounds_%d" % Time.get_ticks_usec())
	var gs: Node = auto_free(GAME_STATE.new())
	gs.configure(SaveStore.new(_dir))
	add_child(gs)
	var host: Node2D = auto_free(Node2D.new())
	add_child(host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(gs, host)
	add_child(_router)
	gs.new_game()
	_router.start_game()
	_router.go_to(WorldMap.CITADEL, WorldMap.CITADEL_ENTRY_SPAWN)


func after_test() -> void:
	SaveStoreTestHelper.remove_tree(_dir)


func _citizens() -> Array[Citizen]:
	var out: Array[Citizen] = []
	for node: Node in _router.current_region().get_node(^"Citizens").get_children():
		out.append(node as Citizen)
	return out


func test_everyone_walks_all_the_way_round_and_can_be_talked_to() -> void:
	await get_tree().physics_frame
	var titles: Dictionary = (load(CitizenTalk.DIALOGUE) as DialogueResource).titles
	assert_int(_citizens().size()).is_equal(46)
	for c: Citizen in _citizens():
		var who: String = String(c.citizen_id)
		if PhaseOnly.of(c) is MinnowOut:
			continue  # not out yet: mud_kid_job_play_test walks with her
		assert_object(c.talk).override_failure_message(who).is_not_null()
		assert_bool(titles.has(who)).override_failure_message(who).is_true()
		assert_int(c.lines.size()).override_failure_message(who).is_equal(3)
		var stops: Array[int] = []
		for i: int in c.brain.pauses.size():
			if c.brain.pauses[i] != 0.0:
				stops.append(i)
		assert_int(stops.size()).override_failure_message(who).is_greater_equal(4)
		# The brain and the body alone: no players, no sleep.
		c.set_physics_process(false)
		var only: PhaseOnly = PhaseOnly.of(c)
		if only != null:
			only.apply(DayPhase.NIGHT if only.when == DayPhase.Show.NIGHT else DayPhase.DAY)
			await get_tree().physics_frame
		var visited: Array[int] = []
		var diagonal: int = 0
		var time: float = 0.0
		while time < LONGEST and not (visited.size() > stops.size()):
			var target: int = c.brain.target_index
			var motion: Vector2 = c.brain.step(c.global_position, DT)
			BodyMotion.move(c, motion)
			time += DT
			if c.brain.is_pausing():
				if visited.is_empty() or visited[-1] != c.brain.target_index:
					visited.append(c.brain.target_index)
			elif c.brain.target_index == target and minf(absf(motion.x), absf(motion.y)) > 0.01:
				diagonal += 1  # not the tick that rounds a corner
		assert_int(diagonal).override_failure_message(who).is_equal(0)
		assert_array(visited).override_failure_message(who).is_equal(stops + [stops[0]] as Array[int])


func test_the_eel_monger_lives_at_her_shop() -> void:
	var door: Vector2 = Vector2.ZERO
	for gate: RegionGate in _router.current_region().gates():
		if gate.front_art == &"eel_mongers_shack_front":
			door = gate.global_position
	var seller: Citizen = null
	for c: Citizen in _citizens():
		if c.art_id == &"citizen_eel_seller":
			seller = c
	assert_bool(seller.brain.shelters[0]).is_true()
	assert_float(seller.brain.waypoints[0].distance_to(door)).is_less(16.0)
	for at: Vector2 in seller.brain.waypoints:
		assert_float(at.distance_to(door)).is_less(420.0)
	# Go in, and she is the one behind the counter.
	_router.go_to(&"eel_mongers_shack", &"door")
	var keeper: ShopKeeper = _router.current_region().get_node(^"ShopKeeper") as ShopKeeper
	assert_str(keeper.art_id).is_equal("eel_seller_bare")
	assert_bool(keeper.body_sprite.is_shown()).is_true()
	assert_str(keeper.speaker_name).is_equal(seller.speaker_name)


## Out of her shop again: she is not standing half see-through in the doorway,
## and neither is anybody else whose round starts behind a door.
func test_nobody_is_see_through_in_a_doorway_after_leaving_a_shop() -> void:
	_router.go_to(&"eel_mongers_shack", &"door")
	_router.go_to(WorldMap.CITADEL, &"eel_mongers_shack_door")
	var inside: int = 0
	for frame: int in 30:
		await get_tree().physics_frame
		for c: Citizen in _citizens():
			var who: String = "%s, frame %d" % [c.citizen_id, frame]
			assert_float(c.modulate.a).override_failure_message(who) \
				.is_equal(0.0 if c.is_indoors() else 1.0)
			if frame == 0 and c.is_indoors():
				inside += 1
	assert_int(inside).is_greater(0)
