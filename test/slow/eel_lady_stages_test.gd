extends GdUnitTestSuite
## Eel Lady Plan part 2 in play: the rests that move her up, her two shop
## rows, her news, and the day with the net in the built Citadel.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const DT: float = 1.0 / 30.0
const P := FishCatch.Phase
const SHOP: StringName = &"eel_mongers_shack"
const HER: StringName = &"citadel_citizen_03"
const HEROES: Array[StringName] = [&"brute", &"gunslinger", &"vampire"]
const NET_LINE: String = "Eel-Monger: That net? Half of it's yours. The half with the holes."
const ALONE_LINE: String = "Eel-Monger: Did it all myself. Eel by eel."
const LICENCE_LINE: String = "Eel-Monger: Three brass, just like that? The Citadel will think I'm somebody."

var _dir: String
var _gs: Node
var _router: Node
var _her: Citizen


func before_test() -> void:
	Tuning.load_all()
	_dir = create_temp_dir("eel_stages_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	var host: Node2D = auto_free(Node2D.new())
	add_child(host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, host)
	add_child(_router)


func after_test() -> void:
	ArtCatalog.reset()
	Tuning.load_all()
	SaveStoreTestHelper.remove_tree(_dir)


# --- helpers ---

func _start(coins: int = 50, players: int = 1) -> void:
	_gs.player_count = players
	_gs.new_game()
	_gs.recruit_hero(&"vampire")
	_gs.add_coins(coins)
	_router.start_game()


func _p(index: int = 1) -> Player:
	return _router.current_region().player(index)


func _lady() -> EelLady:
	return _gs.data.eel_lady


## A real rest, the way the Campfire's menu does it.
func _rest() -> void:
	_router.go_to(WorldMap.CAMP, &"camp_fire")
	var fire: Campfire = _router.current_region().campfire(WorldMap.CAMP_CAMPFIRE)
	fire.rest(_p(), DayPhase.DAY)


func _wipe() -> void:
	for i: int in 2:
		_p().party.tick(10.0)
		_p().take_damage(9999.0)
	for i: int in 3:
		await get_tree().process_frame


func _quit_and_continue() -> void:
	_gs.save()
	assert_bool(_gs.continue_game()).is_true()
	_router.start_game()


func _keeper() -> ShopKeeper:
	var keeper: ShopKeeper = _router.current_region().get_node(^"ShopKeeper") as ShopKeeper
	keeper.set_process(false)
	keeper.bell.set_process(false)
	return keeper


func _buy(id: StringName, index: int = 1) -> bool:
	_router.go_to(SHOP, &"door")
	var shop: BrassShop = _keeper().open_shop(_p(index))
	assert_bool(shop.select_id(id)).is_true()
	var bought: bool = shop.choose()
	shop.close()
	return bought


## Talks to [param npc] to the end; returns its lines.
func _talk(npc: Talkable) -> Array[String]:
	var lines: Array[String] = []
	var ended: Array[bool] = []
	var box: DialogueBox = npc.interact(_p())
	assert_object(box).is_not_null()
	box.auto_step = false
	if box.line != null:  # the first one can be there already
		lines.append("%s: %s" % [box.speaker(), box.full_text()])
	box.line_shown.connect(func(who: String, text: String) -> void: lines.append("%s: %s" % [who, text]))
	box.finished.connect(func() -> void: ended.append(true))
	for i: int in 200:
		if not ended.is_empty():
			break
		box.press_dash()
		box.press_interact()
		await get_tree().process_frame
	assert_array(ended).has_size(1)
	if _p().has_modal():
		_p().modal.call(&"close")
	return lines


## Into the Citadel, where only the test moves her and nothing frightens her.
func _to_the_wharf() -> void:
	_router.go_to(WorldMap.CITADEL, WorldMap.CITADEL_ENTRY_SPAWN)
	var region: Region = _router.current_region()
	for node: Node in region.get_node(^"Citizens").get_children():
		if (node as Citizen).citizen_id == HER:
			_her = node as Citizen
		node.set_physics_process(false)
		node.set_process(false)
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		node.process_mode = Node.PROCESS_MODE_DISABLED
	for node: Node in region.find_children("*", "RunnerSpawner", true, false):
		node.process_mode = Node.PROCESS_MODE_DISABLED
	for p: Player in region.players():
		p.set_physics_process(false)
		p.global_position = Vector2(7300 + 60 * p.player_index, 6520)
	await get_tree().physics_frame


func _tick() -> void:
	_her.process_tick(DT)
	_her.update_sprite()
	var c: CitizenCatch = _her.catching
	if c.baskets_shown() != 1 or c.ground.visible != (c.rules.on_ground and not c.is_basket_in_hands()):
		fail("%d baskets in phase %d" % [c.baskets_shown(), c.rules.phase])
	if c.nets_shown() != int(c.has_rack()):
		fail("%d nets in phase %d" % [c.nets_shown(), c.rules.phase])


## Every step of her day with the net: at the rack on the way out, at the river,
## and at the rack on the way home.
func _moments() -> Array:
	var out: Array = []
	for phase: P in P.values():
		if phase != P.NONE:
			out.append(["river", phase])
		if phase in [P.PUT_DOWN, P.TAKE_NET, P.PUT_NET, P.PICK_UP]:
			out.append(["rack out", phase])
			out.append(["rack home", phase])
	return out


func _is_at(moment: Array) -> bool:
	var r: FishCatch = _her.catching.rules
	var place: String = "river" if not r.at_rack else "rack home" if r.done else "rack out"
	return r.phase == moment[1] and place == moment[0]


## The same fish in the same places, every time.
func _same_river() -> void:
	var river: RiverArt = _router.current_region().get_node(^"Rivers") as RiverArt
	river.fish.dice.seed = 11
	river.fish.restock()


func _until(what: Callable, longest: float = 150.0) -> void:
	for i: int in roundi(longest / DT):
		if what.call():
			return
		_tick()
	fail("it never happened")


func _out_again() -> void:
	_until(func() -> bool: return _her.is_indoors())
	_until(func() -> bool: return not _her.is_indoors())


# --- rests ---

func test_three_rests_alone_two_with_eels_and_it_is_kept() -> void:
	for buys: bool in [false, true]:
		_start()
		for n: int in 2 if buys else 3:
			assert_int(_lady().stage).is_equal(1)
			if buys:
				assert_bool(_buy(BrassGoods.EELS)).is_true()
			_quit_and_continue()
			_rest()
			_quit_and_continue()
		assert_int(_lady().stage).is_equal(2)
		assert_int(_lady().points).is_equal(0)


## After a wipe the game rests the party. She gets nothing for it, and loses
## nothing: the eels bought before it count at the next real rest, and are
## still sold out until then.
func test_a_wipe_gives_nothing_and_takes_nothing() -> void:
	_start()
	assert_bool(_buy(BrassGoods.EELS)).is_true()
	for i: int in 4:
		await _wipe()
		assert_str(String(_router.current_region().region_id)).is_equal(String(WorldMap.CAMP))
		assert_float(_p().party.active_slot().health.current).is_greater(0.0)
	assert_array([_lady().stage, _lady().points, _lady().rests, _lady().bought]).is_equal([1, 0, 0, true])
	assert_bool(_buy(BrassGoods.EELS)).is_false()
	_rest()
	assert_int(_lady().points).is_equal(3)


# --- the shop ---

func test_eels_cost_2_heal_the_active_hero_a_tenth_and_sell_once_per_rest_for_both() -> void:
	_start(50, 2)
	for index: int in [1, 2]:
		_router.go_to(SHOP, &"door")
		var hp: Health = _p(index).party.active_slot().health
		var partner: Health = _p(index).party.slots[1].health
		hp.current = 20.0
		partner.current = 20.0
		var coins: int = _gs.wallet().coins
		var shop: BrassShop = _keeper().open_shop(_p(index))
		shop.select_id(BrassGoods.EELS)
		assert_bool(shop.choose()).is_true()
		assert_float(hp.current).is_equal_approx(20.0 + hp.max_hp * 0.1, 0.001)
		assert_float(partner.current).is_equal(20.0)
		assert_int(_gs.wallet().coins).is_equal(coins - 2)
		assert_bool(shop.choose()).is_false()
		assert_str(shop.row_text(BrassGoods.EELS)).contains("sold out until you rest")
		shop.close()
		assert_bool(_buy(BrassGoods.EELS, 3 - index)).is_false()
		assert_int(_gs.wallet().coins).is_equal(coins - 2)
		assert_bool(SaveStore.new(_dir).read().data.eel_lady.bought).is_true()
		_rest()


func test_eels_at_full_health_and_too_little_brass() -> void:
	_start(3)
	var before: float = _p().party.active_slot().health.current
	assert_bool(_buy(BrassGoods.EELS)).is_true()
	assert_float(_p().party.active_slot().health.current).is_equal(before)
	_rest()
	assert_bool(_buy(BrassGoods.EELS)).is_false()
	assert_int(_gs.wallet().coins).is_equal(1)
	assert_bool(_lady().bought).is_false()


func test_the_licence_is_paid_once_per_game_and_the_shop_fits_the_screen() -> void:
	_start()
	_router.go_to(SHOP, &"door")
	var shop: BrassShop = _keeper().open_shop(_p())
	await get_tree().process_frame
	await get_tree().process_frame
	assert_bool(Rect2(0, 0, 960, 540).encloses(shop.get_global_rect())).is_true()
	shop.close()
	assert_bool(_buy(BrassGoods.EEL_LICENCE)).is_true()
	assert_int(_gs.wallet().coins).is_equal(47)
	assert_int(_lady().points).is_equal(2)
	_rest()
	_quit_and_continue()
	assert_bool(_buy(BrassGoods.EEL_LICENCE)).is_false()
	assert_int(_gs.wallet().coins).is_equal(47)
	assert_int(_lady().points).is_equal(4)
	# The gag beside it is still for sale.
	assert_bool(_buy(GagItems.EEL)).is_true()


# --- her news ---

func test_she_tells_each_piece_of_news_once_at_the_counter() -> void:
	for hero: StringName in HEROES:
		for helped: bool in [false, true]:
			_start()
			_p().change_party([hero])
			if helped:
				_buy(BrassGoods.EELS)
			_router.go_to(SHOP, &"door")
			var told: Array[String] = await _talk(_keeper())
			for line: String in [NET_LINE, ALONE_LINE, LICENCE_LINE]:
				assert_array(told).not_contains([line])
			_lady().raise_stage()
			told = await _talk(_keeper())
			assert_bool(told.has(NET_LINE)).is_equal(helped)
			assert_bool(told.has(ALONE_LINE)).is_equal(not helped)
			assert_array(told).not_contains([LICENCE_LINE])
			assert_int(told.size()).is_greater(3)
			_quit_and_continue()
			_buy(BrassGoods.EEL_LICENCE)
			told = await _talk(_keeper())
			assert_str(told[0]).is_equal(LICENCE_LINE)
			_quit_and_continue()
			_router.go_to(SHOP, &"door")
			told = await _talk(_keeper())
			for line: String in [NET_LINE, ALONE_LINE, LICENCE_LINE]:
				assert_array(told).not_contains([line])


func test_told_outside_she_does_not_tell_it_again_inside() -> void:
	_start()
	_lady().raise_stage()
	await _to_the_wharf()
	_until(func() -> bool: return _her.catching.rules.phase == P.HOLD)
	_p().global_position = _her.global_position + Vector2(30, 4)
	assert_array(await _talk(_her.talk)).contains([ALONE_LINE])
	assert_array(await _talk(_her.talk)).not_contains([ALONE_LINE])
	_router.go_to(SHOP, &"door")
	var keeper: ShopKeeper = _keeper()
	keeper.interact(_p())
	for i: int in roundi(5.0 / DT):
		keeper.bell.tick(DT)
	assert_array(await _talk(keeper)).not_contains([ALONE_LINE])


# --- the day with the net ---

func test_out_throwing_home_inside_and_out_again_with_exactly_her_fish() -> void:
	_start()
	_lady().raise_stage()
	await _to_the_wharf()
	var rules: FishCatch = _her.catching.rules
	for day: int in 2:
		_out_again()
		while not rules.is_working() or rules.at_rack:
			assert_array(rules.basket).is_empty()
			if not rules.is_working():
				assert_str(_her.body_sprite.art_id).is_equal("eel_seller_empty")
			_tick()
		assert_int(rules.net_at).is_equal(FishCatch.Net.BASKET)
		var caught: Array[StringName] = []
		var poses: Dictionary = {}
		while rules.is_working():
			var held: Array[StringName] = rules.in_net.duplicate()
			var had: int = rules.basket.size()
			if rules.phase in [P.PUT_DOWN, P.PICK_UP]:
				assert_str(_her.body_sprite.art_id).is_equal("eel_seller_basket")
			elif rules.phase in [P.TAKE_NET, P.PUT_NET]:
				assert_str(_her.body_sprite.art_id).is_equal("eel_seller_bare")
			else:
				assert_str(_her.body_sprite.art_id).is_equal("eel_seller_net")
				poses[_her.body_sprite.animation] = true
			assert_bool(_her.body_sprite.flip_h).is_equal(CitizenCatch.AT_BASKET.has(rules.phase))
			_tick()
			if rules.basket.size() > had:
				assert_int(rules.basket.size() - had).is_between(2, 3)
				caught.append_array(held)
		assert_array(poses.keys()).contains_exactly_in_any_order(
			[&"idle", &"swing", &"throw", &"pull", &"haul", &"full"])
		assert_int(caught.size()).is_between(5, 7)
		while not _her.is_indoors():
			assert_array(rules.basket).is_equal(caught)
			if not rules.is_working():
				assert_str(_her.body_sprite.art_id).is_equal("eel_seller_empty")
			_tick()
		_tick()
		assert_int(rules.net_at).is_equal(FishCatch.Net.RACK)
		assert_array(rules.basket).is_empty()


## The net lands in the water.
func test_the_net_lands_in_the_river() -> void:
	_start()
	await _to_the_wharf()
	var at: Vector2 = _her.brain.waypoints[_her.catching.stop_index] + CitizenCatch.LANDS
	assert_float(RiverCourse.inside(at)).is_greater(RiverArt.WET)


## She moves up while the party is there: she goes on catching by hand, and rack
## and net are there when the region is loaded again.
func test_nothing_changes_while_she_is_out() -> void:
	_start()
	await _to_the_wharf()
	_until(func() -> bool: return _her.catching.rules.phase == P.REACH)
	_lady().raise_stage()
	while _her.catching.is_working():
		assert_str(_her.body_sprite.art_id).is_not_equal("eel_seller_net")
		assert_array(_her.catching.rules.in_net).is_empty()
		_tick()
	_out_again()
	assert_int(_her.catching.rules.net_at).is_equal(FishCatch.Net.NOWHERE)
	# In between she is out by hand: that trip is over, her new day begins at home.
	_router.go_to(SHOP, &"door")
	await _to_the_wharf()
	assert_bool(_her.is_indoors()).is_true()
	assert_int(_her.catching.rules.net_at).is_equal(FishCatch.Net.RACK)
	assert_int(_her.catching.nets_shown()).is_equal(1)


## On the rack while she is at home, gone from it while she is out.
func test_the_rack_is_empty_while_she_is_out() -> void:
	_start()
	_lady().raise_stage()
	await _to_the_wharf()
	var rack: NetRack = _router.current_region().get_node(^"FrontThings/NetRack") as NetRack
	assert_bool(rack.net_hangs).is_true()
	_out_again()
	_until(func() -> bool: return _is_at(["river", P.HOLD]))
	assert_bool(rack.net_hangs).is_false()
	# Also when the party comes back out of the shop.
	_router.go_to(SHOP, &"door")
	await _to_the_wharf()
	rack = _router.current_region().get_node(^"FrontThings/NetRack") as NetRack
	assert_bool(rack.net_hangs).is_false()
	_until(func() -> bool: return _her.is_indoors())
	assert_bool(rack.net_hangs).is_true()
	# Rung in: she is home, and so is the net.
	_until(func() -> bool: return _is_at(["river", P.HOLD]))
	_router.go_to(SHOP, &"door")
	_keeper().bell.ring()
	for i: int in roundi(5.0 / DT):
		_keeper().bell.tick(DT)
	await _to_the_wharf()
	rack = _router.current_region().get_node(^"FrontThings/NetRack") as NetRack
	assert_bool(rack.net_hangs).is_true()


## The basket goes to the ground or the barrel exactly where the last picture
## has it, and never moves a bit while it stands.
func test_the_basket_never_jumps() -> void:
	_start()
	_lady().raise_stage()
	await _to_the_wharf()
	_out_again()
	var c: CitizenCatch = _her.catching
	var stood: Array[Vector2] = []
	while not _her.is_indoors():
		_tick()
		if not c.ground.visible:
			continue
		var at: Vector2 = c.ground.global_position + (c.ground.get_child(0) as Node2D).position - _her.global_position
		var side: float = 1.0 if c.rules.at_rack else -1.0
		assert_vector(at).is_equal_approx(Vector2(-CitizenCatch.BASKET_AT.x * side, CitizenCatch.BASKET_AT.y), Vector2(0.6, 0.6))
		if stood.is_empty() or stood[-1] != c.ground.global_position:
			stood.append(c.ground.global_position)
	assert_int(stood.size()).is_equal(3)
	assert_vector(stood[0]).is_equal(stood[2])
	var barrel: ArtProp = _router.current_region().get_node(^"FrontThings/GoodsBarrel") as ArtProp
	assert_float(stood[0].x).is_equal(barrel.global_position.x)
	assert_float(stood[0].y).is_greater(barrel.global_position.y)


func test_a_hero_at_the_rack_makes_her_wait() -> void:
	_start()
	_lady().raise_stage()
	await _to_the_wharf()
	_out_again()
	_p().global_position = _her.brain.waypoints[_her.catching.rack_stops[0]]
	await get_tree().physics_frame
	for i: int in roundi(15.0 / DT):
		_tick()
	assert_bool(_her.catching.is_working()).is_false()
	assert_int(_her.catching.rules.net_at).is_equal(FishCatch.Net.RACK)
	_p().global_position = Vector2(7360, 6520)
	await get_tree().physics_frame
	_until(func() -> bool: return _her.catching.rules.at_rack, 5.0)


func test_a_rest_that_moves_her_up_begins_her_day_anew() -> void:
	_start()
	await _to_the_wharf()
	_until(func() -> bool: return _her.catching.rules.phase == P.HOLD)
	_router.go_to(SHOP, &"door")
	assert_bool(_gs.trips.has(HER)).is_true()
	for i: int in 3:
		_gs.rest_at(&"field", &"test_field")
	assert_int(_lady().stage).is_equal(2)
	assert_bool(_gs.trips.has(HER)).is_false()


func test_a_fright_at_every_step_of_the_throw() -> void:
	_start()
	_lady().raise_stage()
	await _to_the_wharf()
	Tuning.citizens.catch_count = 3
	Tuning.citizens.net_max = 2
	Tuning.citizens.calm_time = 0.5
	var rules: FishCatch = _her.catching.rules
	for moment: Array in _moments():
		_out_again()
		_until(func() -> bool: return _is_at(moment))
		var had: Array[StringName] = rules.basket.duplicate()
		_her.notice_hit(_her.global_position + Vector2(60, 30))
		assert_bool(_her.is_scattering()).is_true()
		_her.update_sprite()
		assert_int(_her.catching.baskets_shown()).is_equal(1)
		assert_str(_her.body_sprite.art_id).is_equal("eel_seller_empty")
		assert_array(rules.basket).is_equal(had)
		var last: Array[StringName] = []
		while not _her.is_indoors():
			last = rules.basket.duplicate()
			_tick()
		assert_int(last.size()).override_failure_message(str(moment)).is_equal(4)
		assert_int(rules.net_at).override_failure_message(str(moment)).is_equal(FishCatch.Net.RACK)
		assert_array(last.slice(0, had.size())).is_equal(had)


## Unrung, she goes on in the very same moment of the throw; rung, she comes in
## with what is in the basket. A talk stops the work at every step.
func test_the_bell_and_a_talk_at_every_step_of_the_throw() -> void:
	_start()
	_lady().raise_stage()
	await _to_the_wharf()
	Tuning.citizens.catch_count = 3
	Tuning.citizens.net_max = 2
	for ring: bool in [false, true]:
		for moment: Array in _moments():
			var what: String = "ring %s at %s" % [ring, moment]
			_out_again()
			_until(func() -> bool: return _is_at(moment))
			_tick()
			var hero: Player = _p()
			for side: float in [-1.0, 1.0]:
				hero.global_position = _her.global_position + Vector2(30.0 * side, 4.0)
				var left: float = _her.catching.rules.left
				var box: DialogueBox = _her.talk.interact(hero)
				assert_object(box).override_failure_message(what).is_not_null()
				for i: int in 10:
					_tick()
				assert_float(_her.catching.rules.left).is_equal(left)
				if not _her.catching.is_basket_in_hands():
					assert_str(_her.body_sprite.facing).is_equal("right" if side > 0.0 else "left")
				box.close()
				await get_tree().process_frame
			var rules: FishCatch = _her.catching.rules
			var want: Array = [_her.global_position, rules.phase, rules.left, rules.in_net.duplicate(),
				rules.basket.duplicate(), rules.net_at, rules.at_rack]
			_router.go_to(SHOP, &"door")
			var keeper: ShopKeeper = _keeper()
			assert_bool(keeper.is_out()).override_failure_message(what).is_true()
			if ring:
				keeper.interact(_p())
				for i: int in roundi(5.0 / DT):
					keeper.bell.tick(DT)
				assert_bool(keeper.is_out()).override_failure_message(what).is_false()
				assert_array(keeper.bell.trip.rules.basket).is_equal(want[4])
				await _to_the_wharf()
				assert_bool(_her.is_indoors()).override_failure_message(what).is_true()
			else:
				await _to_the_wharf()
				var now: FishCatch = _her.catching.rules
				assert_array([_her.global_position, now.phase, now.left, now.in_net, now.basket, now.net_at, now.at_rack]) \
					.override_failure_message(what).is_equal(want)


## Tick for tick the same with the pictures and without.
func test_the_nets_pictures_change_nothing_and_missing_ones_are_safe() -> void:
	_start()
	_lady().raise_stage()
	await _to_the_wharf()
	var ways: Array = []
	for gone: Array in [[], [&"eel_seller_net"], [&"eel_net"], [&"eel_seller_catch"],
			[&"eel_seller_basket"], [&"eel_seller_bare"], [&"eel_net_parts"], [&"net_rack"], ArtCatalog.TABLE.keys()]:
		var table: Dictionary = ArtCatalog.TABLE.duplicate(true)
		for id: StringName in gone:
			table.erase(id)
		ArtCatalog.use(table)
		_her.catching.rules.net_at = FishCatch.Net.RACK
		_her.catching.rules.sell(true)
		_her.catching.rules.dice.seed = 7
		_same_river()
		_her.global_position = _her.brain.waypoints[0]
		_her.setup()
		var way: Array = []
		for i: int in roundi(60.0 / DT):
			_her.process_tick(DT)
			_her.update_sprite()
			if _her.body_sprite.is_shown():
				assert_int(_her.catching.baskets_shown()).is_equal(1)
			way.append([_her.global_position, _her.catching.rules.phase, _her.catching.rules.basket.size()])
		ways.append(way)
	for way: Array in ways:
		assert_bool(way == ways[0]).is_true()
	# She did fish in that minute.
	assert_int((ways[0] as Array).map(func(at: Array) -> int: return at[2]).max()).is_greater_equal(5)
