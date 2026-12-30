extends GdUnitTestSuite
## The mud kid's day in the built Citadel (Mud Kid Plan, part 1): out of the
## boat, digging in three places, to the Ledger, home; and his sister's cough.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const DT: float = 1.0 / 30.0

var _dir: String
var _him: Citizen
var _hero: Player
var _boat: MudlarkBoat


func before_test() -> void:
	_dir = create_temp_dir("mud_%d" % Time.get_ticks_usec())
	var gs: Node = auto_free(GAME_STATE.new())
	gs.configure(SaveStore.new(_dir))
	add_child(gs)
	var host: Node2D = auto_free(Node2D.new())
	add_child(host)
	var router: Node = auto_free(SCENE_ROUTER.new())
	router.configure(gs, host)
	add_child(router)
	gs.new_game()
	router.start_game()
	router.go_to(WorldMap.CITADEL, WorldMap.CITADEL_ENTRY_SPAWN)
	var region: Region = router.current_region()
	for node: Node in region.get_node(^"Citizens").get_children():
		if (node as Citizen).citizen_id == MudlarkBoat.BROTHER:
			_him = node as Citizen
		node.set_physics_process(false)
		node.set_process(false)
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		(node as Enemy).process_mode = Node.PROCESS_MODE_DISABLED
	for node: Node in region.find_children("*", "RunnerSpawner", true, false):
		node.process_mode = Node.PROCESS_MODE_DISABLED
	_boat = region.get_node(^"MudlarkBoat") as MudlarkBoat
	_boat.set_physics_process(false)
	_boat.bubble.auto_step = false
	_him.bubble.auto_step = false
	_hero = region.player(1)
	_hero.set_physics_process(false)
	_hero.global_position = Vector2(2700, 6620)
	await get_tree().physics_frame


func after_test() -> void:
	ArtCatalog.reset()
	Tuning.load_all()
	SaveStoreTestHelper.remove_tree(_dir)


func _tick() -> void:
	_him.process_tick(DT)
	_him.update_sprite()
	# One sieve, always: at the boat, on his back or in his hands.
	var with_him: bool = _him.body_sprite.art_id != &"mudlark_bare"
	if _boat.sieve.visible == with_him:
		fail("%d sieves" % (2 if with_him else 0))


func _until(what: Callable, longest: float = 200.0) -> void:
	for i: int in roundi(longest / DT):
		if what.call():
			return
		_tick()
	fail("it never happened")


func _digs() -> bool:
	return _him.digging.is_working() and not _him.digging.rules.at_boat


func _fetches() -> bool:
	return _him.digging.is_working() and _him.digging.rules.at_boat


func test_his_whole_day_twice() -> void:
	Tuning.citizens.dig_nothing = 0.0
	assert_bool(_him.is_indoors()).is_true()
	assert_float(_him.global_position.distance_to(_boat.global_position)).is_less(20.0)
	for day: int in 2:
		var places: Array[Vector2] = []
		_until(func() -> bool: return not _him.is_indoors())
		_tick()
		assert_str(_him.body_sprite.art_id).is_equal("mudlark_bare")
		_until(_fetches)
		_until(func() -> bool: return not _fetches())
		while places.size() < 3:
			_until(_digs)
			places.append(_him.global_position)
			_tick()
			assert_str(_him.body_sprite.art_id).is_equal("mudlark_sieve")
			_until(func() -> bool: return _him.digging.rules.phase == MudDig.Phase.SCOOP)
			assert_str(_him.body_sprite.art_id).is_equal("mudlark_dig")
			_until(func() -> bool: return not _digs())
			_tick()
			assert_str(_him.body_sprite.art_id).is_equal("citizen_mudlark")
			assert_array(_him.digging.rules.found).has_size(places.size() * Tuning.citizens.dig_scoops)
		assert_bool(places[0] != places[1] and places[1] != places[2]).is_true()
		_until(_fetches)
		_until(func() -> bool: return not _fetches())
		_tick()
		assert_str(_him.body_sprite.art_id).is_equal("mudlark_bare")
		_until(_him.is_indoors)
		_tick()
		assert_float(_him.global_position.distance_to(_boat.global_position)).is_greater(300.0)
		assert_array(_him.digging.rules.found).is_empty()
		_until(func() -> bool: return not _him.is_indoors())
		_until(_him.is_indoors)
		assert_float(_him.global_position.distance_to(_boat.global_position)).is_less(20.0)


func test_a_fright_while_he_digs() -> void:
	_until(_digs)
	_him.notice_hit(_him.global_position + Vector2(40, 0))
	_him.update_sprite()
	assert_bool(_digs()).is_false()
	assert_str(_him.body_sprite.art_id).is_equal("citizen_mudlark")
	_until(func() -> bool: return not _him.is_scattering())
	_until(_digs)


func test_a_talk_stops_the_work() -> void:
	_until(_digs)
	var rules: MudDig = _him.digging.rules
	while rules.phase != MudDig.Phase.SCOOP:
		_tick()
	_hero.global_position = _him.global_position + Vector2(-40, 0)
	var box: DialogueBox = _him.talk.interact(_hero)
	assert_object(box).is_not_null()
	assert_bool(_him.is_talking()).is_true()
	var left: float = rules.left
	for i: int in 60:
		_tick()
	assert_float(rules.left).is_equal(left)
	assert_str(_him.body_sprite.facing).is_equal("left")
	assert_str(_him.digging.pose()).is_equal("ready")


func test_she_coughs_only_for_a_hero_close_by_and_he_answers_on_the_doorstep() -> void:
	_hero.global_position = Vector2(3000, 6620)
	for i: int in 900:
		_boat.process_tick(DT)
	assert_int(_boat.coughs).is_equal(0)
	_hero.global_position = Vector2(2450, 6760)
	while _boat.coughs == 0:
		_boat.process_tick(DT)
	assert_bool(_boat.bubble.is_showing()).is_true()
	for i: int in 90:
		_boat.process_tick(DT)
	assert_str(_him.bubble.text).is_not_equal(MudlarkBoat.ANSWER)  # he is inside
	_until(func() -> bool: return _him.brain.is_pausing() \
		and _him.global_position.distance_to(_boat.global_position + Vector2(0, 40)) < 1.0)
	_him.bubble.clear()
	var before: int = _boat.coughs
	while _boat.coughs == before:
		_boat.process_tick(DT)
	for i: int in 90:
		_boat.process_tick(DT)
	assert_str(_him.bubble.text).is_equal(MudlarkBoat.ANSWER)


func test_a_fright_at_the_boat_never_loses_the_sieve() -> void:
	for trip: int in 2:  # as he fetches it, and as he leaves it
		_until(_fetches)
		_tick()
		_him.notice_hit(_him.global_position + Vector2(-20, 40))
		_him.update_sprite()
		assert_str(_him.body_sprite.art_id).is_equal("citizen_mudlark")
		assert_bool(_boat.sieve.visible).is_false()
		if trip == 0:
			_until(_digs)
	_until(_fetches)
	_until(func() -> bool: return _boat.sieve.visible)
	assert_bool(_him.digging.rules.trip_done).is_true()


func test_frightened_before_he_has_it_he_fetches_it_first() -> void:
	_until(func() -> bool: return not _him.is_indoors())
	_him.notice_hit(_him.global_position + Vector2(-20, 0))
	_until(func() -> bool: return not _him.is_scattering())
	_until(_digs)
	assert_bool(_boat.sieve.visible).is_false()
