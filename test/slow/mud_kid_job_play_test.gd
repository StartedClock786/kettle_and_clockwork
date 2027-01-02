extends GdUnitTestSuite
## Mud Kid Plan part 3 with Eel Lady Plan part 4, in play: the stall on Baker's Row by
## day and by night, the mud kid behind its counter and on his way there and back, her
## eels sold there, her customers in front of it, the house in the boat's place, hers at
## stage 5, and Minnow on the Wharf.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const DT: float = 1.0 / 30.0
const G := MudKid.Glint
const COUNTER := Vector2(6470, 5852)

var _dir: String
var _gs: Node
var _router: Node


func before_test() -> void:
	Tuning.load_all()
	_dir = create_temp_dir("mud_job_play_%d" % Time.get_ticks_usec())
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


func _region() -> Region:
	return _router.current_region()


func _p() -> Player:
	return _region().player(1)


## Into the Citadel with him at [param his] stage and her at [param hers], where only the
## test moves anybody.
func _enter(his: int, hers: int, phase: StringName = DayPhase.DAY) -> void:
	_gs.data.mud_kid.stage = his
	_gs.data.eel_lady.stage = hers
	_gs.data.time_phase = phase
	_router.go_to(WorldMap.CITADEL, WorldMap.CITADEL_ENTRY_SPAWN)
	for node: Node in _region().get_node(^"Citizens").get_children():
		node.set_physics_process(false)
		node.set_process(false)
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		node.process_mode = Node.PROCESS_MODE_DISABLED
		node.remove_from_group(&"enemies")
	for node: Node in _region().find_children("*", "RunnerSpawner", true, false):
		node.process_mode = Node.PROCESS_MODE_DISABLED
	_p().set_physics_process(false)
	_p().global_position = COUNTER + Vector2(-300, 200)
	await get_tree().physics_frame


func _citizen(id: StringName) -> Citizen:
	for node: Node in _region().get_node(^"Citizens").get_children():
		if (node as Citizen).citizen_id == id:
			return node as Citizen
	return null


func _kid() -> Citizen:
	return _citizen(MudlarkBoat.BROTHER)


func _stall() -> EelStall:
	return _region().get_node(^"EelStall") as EelStall


func _house() -> MudlarkBoat:
	return _region().get_node(^"MudlarkBoat") as MudlarkBoat


## Walks [param c] once round from where it is; the places where it stayed, in order.
func _walk_round(c: Citizen, longest: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var from: int = c.brain.target_index
	var left: bool = false
	for i: int in roundi(longest / DT):
		var at: int = c.brain.target_index
		if c.brain.is_pausing():
			c.brain.pause_left = minf(c.brain.pause_left, 1.0)
			if out.is_empty() or out[-1].distance_to(c.global_position) > 1.0:
				out.append(c.global_position)
			if left and at == from:
				return out
		elif at != from:
			left = true
		# A hero near him all the way, so he never sleeps.
		_p().global_position = c.global_position + Vector2(0, 220)
		c.process_tick(DT)
	fail("%s never came round" % c.citizen_id)
	return out


func test_no_stall_before_her_stage_4_and_shut_at_night() -> void:
	await _enter(5, 3)
	assert_bool(_stall().visible).is_false()
	assert_object(_stall().body).is_null()
	for his: int in [3, 4, 5]:
		await _enter(his, 4)
		assert_bool(_stall().visible).is_true()
		assert_object(_stall().body).is_not_null()
		assert_str(_stall().state).is_equal("rich" if his == 5 else "open")
		assert_bool(_stall().picture.is_shown()).is_true()
		assert_str(_stall().picture.animation).is_equal(_stall().state)
		await _enter(his, 4, DayPhase.NIGHT)
		assert_bool(_stall().visible).is_true()
		assert_bool(_stall().is_open()).is_false()
		assert_str(_stall().state).is_equal("shut")
		assert_float(_kid().global_position.distance_to(COUNTER)).is_greater(1000.0)


func test_he_sells_her_eels_there_by_day() -> void:
	for his: int in [3, 4]:
		await _enter(his, 4)
		_gs.data.eel_lady.bought = false
		assert_vector(_kid().global_position).is_equal_approx(COUNTER, Vector2.ONE)
		assert_str(_kid().body_sprite.art_id).is_equal("mudlark_bare")
		_p().global_position = COUNTER + Vector2(0, 42)
		_kid().process_tick(DT)
		assert_float(_p().global_position.distance_to(COUNTER)).is_less(56.0)
		var shop: BrassShop = _kid().talk.open_shop(_p())
		assert_object(shop).is_not_null()
		assert_str(shop.title_text()).is_equal(BrassGoods.STALL_NAME)
		assert_array(shop.row_ids()).is_equal([BrassGoods.EELS])
		var coins: int = _gs.wallet().coins
		assert_bool(shop.select_id(BrassGoods.EELS)).is_true()
		assert_bool(shop.choose()).is_true()
		assert_int(_gs.wallet().coins).is_equal(coins - 2)
		assert_bool(shop.choose()).is_false()  # the same three as in her shack
		shop.close()
		assert_bool(_gs.data.eel_lady.bought).is_true()


func test_a_talk_at_the_stall_ends_in_the_shop_and_a_glint_comes_first() -> void:
	await _enter(4, 4)
	_p().global_position = COUNTER + Vector2(0, 42)
	_gs.data.mud_kid.glint = G.CARRIED
	for i: int in 3:
		await get_tree().physics_frame
	assert_str(_kid().talk.prompt_text()).is_equal(CitizenTalk.GIVE_PROMPT)
	assert_bool(_p().try_interact()).is_true()
	assert_int(_gs.data.mud_kid.glint).is_equal(G.GIVEN)
	_kid().talk.box.close()
	assert_str(_kid().talk.title_for(null)).is_equal("citadel_citizen_01_visit")


func test_on_his_way_he_sells_nothing() -> void:
	await _enter(4, 4)
	_kid().brain.pause_left = 0.0
	for i: int in roundi(20.0 / DT):
		_kid().process_tick(DT)
	assert_float(_kid().global_position.distance_to(COUNTER)).is_greater(300.0)
	assert_object(_kid().talk.open_shop(_p())).is_null()
	assert_str(_kid().talk.title_for(null)).is_equal("citadel_citizen_01")


func test_he_walks_from_the_stall_home_and_back() -> void:
	for his: int in [3, 5]:  # the early job, too
		await _enter(his, 4)
		var stayed: Array[Vector2] = _walk_round(_kid(), 420.0)
		assert_int(stayed.size()).is_equal(3)
		assert_vector(stayed[0]).is_equal_approx(COUNTER, Vector2.ONE)
		assert_vector(stayed[1]).is_equal_approx(Vector2(2350, 6691), Vector2.ONE)
		assert_vector(stayed[2]).is_equal_approx(COUNTER, Vector2.ONE)


## A fright on the way sends him on, not round in circles, and never into a wall.
func test_after_a_fright_he_still_gets_there() -> void:
	await _enter(4, 4)
	var kid: Citizen = _kid()
	kid.brain.pause_left = 0.0
	var frights: int = 0
	var home: bool = false
	var back: bool = false
	for i: int in range(1, roundi(700.0 / DT)):
		_p().global_position = kid.global_position + Vector2(0, 220)
		if i % roundi(23.0 / DT) == 0 and not kid.brain.is_pausing():
			kid.notice_hit(kid.global_position + Vector2(60, 25))
			frights += 1
		kid.process_tick(DT)
		home = home or kid.is_indoors()
		back = home and kid.is_visiting()
		if back:
			break
	assert_int(frights).is_greater(5)
	assert_bool(home).is_true()
	assert_bool(back).is_true()


func test_frightened_at_the_counter_he_comes_back_to_it() -> void:
	await _enter(4, 4)
	_kid().notice_hit(_kid().global_position + Vector2(40, 30))
	assert_bool(_kid().is_scattering()).is_true()
	assert_object(_kid().talk.open_shop(_p())).is_null()
	for i: int in roundi(30.0 / DT):
		_kid().process_tick(DT)
	assert_vector(_kid().global_position).is_equal_approx(COUNTER, Vector2.ONE)
	assert_bool(_kid().talk.sells()).is_true()


func test_without_a_stall_he_helps_at_her_shack() -> void:
	await _enter(4, 3)
	assert_str(_kid().place()).is_equal(MudKid.SHACK)
	assert_vector(_kid().global_position).is_equal_approx(Vector2(7208, 6440), Vector2.ONE)
	assert_object(_kid().talk.open_shop(_p())).is_null()
	assert_int(_walk_round(_kid(), 420.0).size()).is_equal(3)


func test_at_night_he_digs_until_he_has_a_house() -> void:
	await _enter(3, 4, DayPhase.NIGHT)
	assert_object(_kid().digging).is_not_null()
	await _enter(4, 4, DayPhase.NIGHT)
	assert_object(_kid().digging).is_null()
	assert_vector(_kid().global_position).is_equal_approx(Vector2(2350, 6691), Vector2.ONE)
	assert_bool(_kid().is_indoors()).is_true()
	# Morning comes without a new scene: he is at the stall.
	_region().set_phase(DayPhase.DAY)
	assert_vector(_kid().global_position).is_equal_approx(COUNTER, Vector2.ONE)
	_gs.data.mud_kid.stage = 3
	_region().set_phase(DayPhase.NIGHT)
	assert_object(_kid().digging).is_not_null()
	_region().set_phase(DayPhase.DAY)
	assert_object(_kid().digging).is_null()
	assert_bool(_house().sieve_leans).is_true()


func test_her_customers_stop_at_the_stall_once_he_runs_it() -> void:
	for his: int in [4, 5]:
		await _enter(his, 4)
		for id: StringName in [&"citadel_citizen_10", &"citadel_citizen_11"]:
			var stayed: Array[Vector2] = _walk_round(_citizen(id), 400.0)
			var there: Array[Vector2] = stayed.filter(func(at: Vector2) -> bool: return at.distance_to(COUNTER) < 90.0)
			assert_int(there.size()).override_failure_message("%s %d" % [id, his]).is_equal(1 if his == 5 else 0)


func test_the_house_stands_in_the_boats_place() -> void:
	await _enter(3, 4)
	assert_str(_house().art_id).is_equal("mudlark_boat")
	assert_object(_house().minnow).is_not_null()  # the early job: still in her blanket
	assert_object(_house().paper).is_not_null()
	await _enter(4, 4)
	assert_str(_house().art_id).is_equal(MudlarkBoat.HOUSE)
	assert_bool(_house().picture.is_shown()).is_true()
	assert_object(_house().minnow).is_null()
	assert_object(_house().paper).is_null()
	_p().global_position = Vector2(2450, 6760)
	for i: int in roundi(40.0 / DT):
		_house().process_tick(DT)
	assert_int(_house().coughs + _house().waves).is_equal(0)
	assert_str(_house().answer()).is_empty()


func test_her_house_at_each_stage() -> void:
	for hers: int in range(1, 6):
		await _enter(1, hers)
		var front: ArtProp = _region().get_node(^"Fronts/EelMongersShackFront") as ArtProp
		assert_str(front.state).is_equal(["idle", "idle", "mended", "mended", "nice"][hers - 1])
		assert_str(front.picture.animation).is_equal(front.state)


func test_minnow_walks_the_wharf_by_day_once_she_is_well() -> void:
	for his: int in [1, 3, 4, 5]:
		for phase: StringName in [DayPhase.DAY, DayPhase.NIGHT]:
			await _enter(his, 4, phase)
			assert_bool(_citizen(&"citadel_minnow").visible).is_equal(his >= 4 and phase == DayPhase.DAY)
	await _enter(4, 3)
	var minnow: Citizen = _citizen(&"citadel_minnow")
	assert_int(_walk_round(minnow, 200.0).size()).is_greater(5)
	minnow.update_sprite()
	assert_bool(minnow.body_sprite.is_shown()).is_true()
	while minnow.is_indoors():
		minnow.process_tick(DT)
	_p().global_position = minnow.global_position + Vector2(20, 10)
	var box: DialogueBox = minnow.talk.interact(_p())
	await await_idle_frame()
	assert_str(box.speaker()).is_equal("Minnow")
	box.close()


func test_rests_open_the_stall_and_quitting_keeps_all_of_it() -> void:
	for n: int in 6:
		_gs.data.eel_lady.buy_eels()
		_router.go_to(WorldMap.CAMP, &"camp_fire")
		_region().campfire(WorldMap.CAMP_CAMPFIRE).rest(_p(), DayPhase.DAY)
		_gs.save()
		assert_bool(_gs.continue_game()).is_true()
		_router.start_game()
	assert_array([_gs.data.eel_lady.stage, _gs.data.mud_kid.stage]).is_equal([4, 3])
	await _enter(3, 4)
	assert_bool(_stall().is_open()).is_true()
	assert_bool(_kid().is_visiting()).is_true()
