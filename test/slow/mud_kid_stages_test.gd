extends GdUnitTestSuite
## Mud Kid Plan part 2 in play: the shining spots, the rests that move him up, the
## IOU over the Barber-Dentist's counter, Minnow in front of the boat, and his way
## home with the tonic.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const DT: float = 1.0 / 30.0
const G := MudKid.Glint

var _dir: String
var _gs: Node
var _router: Node
var _kid: Citizen
var _boat: MudlarkBoat


func before_test() -> void:
	Tuning.load_all()
	_dir = create_temp_dir("mud_stages_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	var host: Node2D = auto_free(Node2D.new())
	add_child(host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, host)
	add_child(_router)
	_gs.new_game()
	_gs.add_coins(20)
	_router.start_game()


func after_test() -> void:
	ArtCatalog.reset()
	Tuning.load_all()
	SaveStoreTestHelper.remove_tree(_dir)


func _p() -> Player:
	return _router.current_region().player(1)


func _him() -> MudKid:
	return _gs.data.mud_kid


## Into the Citadel, where only the test moves him and nothing frightens him.
func _to_the_wharf() -> void:
	_router.go_to(WorldMap.CITADEL, WorldMap.CITADEL_ENTRY_SPAWN)
	var region: Region = _router.current_region()
	for node: Node in region.get_node(^"Citizens").get_children():
		if (node as Citizen).citizen_id == MudlarkBoat.BROTHER:
			_kid = node as Citizen
		node.set_physics_process(false)
		node.set_process(false)
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		node.process_mode = Node.PROCESS_MODE_DISABLED
	for node: Node in region.find_children("*", "RunnerSpawner", true, false):
		node.process_mode = Node.PROCESS_MODE_DISABLED
	_boat = region.get_node(^"MudlarkBoat") as MudlarkBoat
	_boat.set_physics_process(false)
	_boat.bubble.auto_step = false
	_kid.bubble.auto_step = false
	_p().set_physics_process(false)
	_p().global_position = Vector2(2700, 6620)
	await get_tree().physics_frame


func _rest() -> void:
	_router.go_to(WorldMap.CAMP, &"camp_fire")
	_router.current_region().campfire(WorldMap.CAMP_CAMPFIRE).rest(_p(), DayPhase.DAY)


func _quit_and_continue() -> void:
	_gs.save()
	assert_bool(_gs.continue_game()).is_true()
	_router.start_game()


func _glint() -> MudGlint:
	return _router.current_region().get_node(^"MudGlint") as MudGlint


func _until(what: Callable, longest: float = 200.0) -> void:
	for i: int in roundi(longest / DT):
		if what.call():
			return
		_kid.process_tick(DT)
		_kid.update_sprite()
	fail("it never happened")


## Presses Interact beside the spot, then talks to him.
func _dig_and_give() -> void:
	await _to_the_wharf()
	_p().global_position = _glint().global_position + Vector2(14, 0)
	for i: int in 3:
		await get_tree().physics_frame
	assert_bool(_p().try_interact()).is_true()
	assert_int(_him().glint).is_equal(G.CARRIED)
	assert_bool(_glint().is_in_group(&"interactables")).is_false()
	assert_bool(_p().speech_bubble.is_showing()).is_true()
	_quit_and_continue()
	assert_int(_him().glint).is_equal(G.CARRIED)
	await _to_the_wharf()
	assert_bool(_glint().is_shining()).is_false()
	_until(func() -> bool: return not _kid.is_indoors())
	assert_str(_kid.talk.prompt_text()).is_equal(CitizenTalk.GIVE_PROMPT)
	_p().global_position = _kid.global_position + Vector2(20, 10)
	var box: DialogueBox = _kid.talk.interact(_p())
	assert_object(box).is_not_null()
	assert_int(_him().glint).is_equal(G.GIVEN)
	box.close()
	assert_str(_kid.talk.prompt_text()).is_equal(Talkable.PROMPT)


func test_two_rests_a_stage_with_glints_and_all_of_it_kept() -> void:
	var places: Array[Vector2] = []
	for n: int in range(1, 5):
		await _dig_and_give()
		places.append(_glint().spots[_him().glint_spot % _glint().spots.size()])
		_quit_and_continue()
		_rest()
		_quit_and_continue()
		assert_int(_him().stage).is_equal([1, 2, 2, 3][n - 1])
		assert_int(_him().glint).is_equal(G.SHINES)
	for i: int in 3:
		assert_vector(places[i]).is_not_equal(places[i + 1])


func test_a_wipe_gives_nothing_and_the_glint_still_counts_afterwards() -> void:
	_him().dig_up()
	_him().give_glint()
	_gs.rest_at(WorldMap.CAMP_CAMPFIRE, WorldMap.CAMP, true)
	assert_array([_him().points, _him().rests, _him().glint]).is_equal([0, 0, G.GIVEN])
	_gs.rest_at(WorldMap.CAMP_CAMPFIRE, WorldMap.CAMP)
	assert_array([_him().points, _him().rests, _him().glint]).is_equal([3, 1, G.SHINES])


func test_the_iou_over_the_counter() -> void:
	for stage: int in [1, 2, 3]:
		_him().stage = stage
		_router.go_to(&"teeth_pulled", &"door")
		var keeper: ShopKeeper = _router.current_region().get_node(^"ShopKeeper") as ShopKeeper
		var shop: BrassShop = keeper.open_shop(_p())
		assert_bool(shop != null).is_equal(stage == 3)
		if shop == null:
			continue
		var coins: int = _gs.wallet().coins
		assert_bool(shop.select_id(BrassGoods.MUD_IOU)).is_true()
		assert_bool(shop.choose()).is_true()
		assert_int(_gs.wallet().coins).is_equal(coins - 3)
		assert_str(shop.row_text(BrassGoods.MUD_IOU)).contains("paid")
		assert_bool(shop.choose()).is_false()
		shop.close()
		_quit_and_continue()
		assert_bool(_him().iou_paid).is_true()
		assert_int(_him().points).is_equal(2)
		_router.go_to(&"teeth_pulled", &"door")
		keeper = _router.current_region().get_node(^"ShopKeeper") as ShopKeeper
		assert_object(keeper.open_shop(_p())).is_null()


func test_what_is_seen_at_the_boat_at_each_stage() -> void:
	await _to_the_wharf()
	assert_object(_boat.minnow).is_null()
	assert_object(_boat.paper).is_null()
	assert_str(_boat.answer()).is_equal(MudlarkBoat.ANSWER)

	_him().stage = 2
	assert_object(_boat.minnow).is_null()  # never in front of anybody
	await _to_the_wharf()
	assert_str(_boat.minnow.pose()).is_equal("look")
	assert_str(_boat.answer()).is_equal(MudlarkBoat.ANSWER_TONIC)
	_p().global_position = Vector2(2450, 6760)
	while _boat.coughs == 0:
		_boat.process_tick(DT)
	assert_str(_boat.minnow.pose()).is_equal("cough")
	assert_str(_boat.minnow.sprite.animation).is_equal("cough")
	assert_bool(_boat.bubble.is_showing()).is_true()

	_him().stage = 3
	await _to_the_wharf()
	_p().global_position = Vector2(2450, 6760)
	assert_str(_boat.minnow.pose()).is_equal("calm")
	assert_object(_boat.paper).is_not_null()
	assert_object(_boat.rolled).is_null()
	var poses: Dictionary = {}
	for i: int in 120:
		_boat.process_tick(DT)
		poses[_boat.minnow.pose()] = true
	assert_array(poses.keys()).contains_exactly_in_any_order([&"calm", &"wave_1", &"wave_2"])
	assert_int(_boat.coughs).is_equal(0)
	assert_str(_boat.answer()).is_equal(MudlarkBoat.ANSWER_IOU)

	_gs.data.mud_kid.pay_iou(EconomyTuning.new())
	await _to_the_wharf()
	assert_object(_boat.paper).is_null()
	assert_object(_boat.rolled).is_not_null()
	assert_str(_boat.answer()).is_empty()


## He never walks through his sister, and at stage 2 he brings the tonic home: the
## empty bottle stands beside her while he is out selling.
func test_his_way_home_with_the_tonic() -> void:
	for stage: int in [1, 2, 3]:
		_him().stage = stage
		await _to_the_wharf()
		_until(func() -> bool: return not _kid.is_indoors())
		assert_bool(_kid.digging.has_tonic).is_false()
		assert_bool(_boat.tonic_left).is_true()
		var nearest: float = INF
		var carried: bool = false
		for i: int in roundi(300.0 / DT):
			_kid.process_tick(DT)
			_kid.update_sprite()
			if _boat.minnow != null:
				nearest = minf(nearest, _kid.global_position.distance_to(_boat.minnow.global_position))
			if _kid.digging.has_tonic:
				carried = true
				assert_bool(_boat.tonic_left).is_false()
				assert_str(_kid.body_sprite.art_id).is_equal("mudlark_bare")
			if _kid.is_indoors() and _kid.brain.target_index == 0:
				break
		assert_bool(_kid.is_indoors()).is_true()
		assert_bool(carried).is_equal(stage == 2)
		assert_bool(_kid.digging.has_tonic).is_false()
		assert_bool(_boat.tonic_left).is_true()
		assert_float(nearest).is_greater(20.0)


func test_a_hero_walks_round_her() -> void:
	_him().stage = 3
	await _to_the_wharf()
	var her: Vector2 = _boat.minnow.global_position
	_p().global_position = her + Vector2(-60, 4)
	for i: int in 40:
		await get_tree().physics_frame
		_p().move_and_collide(Vector2(4, 0))
	assert_float(_p().global_position.distance_to(her)).is_greater(15.0)
