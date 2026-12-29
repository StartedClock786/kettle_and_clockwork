extends GdUnitTestSuite
## The eel lady's day in the built Citadel (Eel Lady Plan, part 1): out with an
## empty basket, catching fish by hand, home with exactly those, inside, out
## again. There is always one basket, whatever frightens her.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const RIG: String = "res://scenes/player_rig.tscn"
const DT: float = 1.0 / 30.0
const P := FishCatch.Phase

var _dir: String
var _gs: Node
var _router: Node
var _her: Citizen
var _heroes: Array[Player] = []


func before_test() -> void:
	_dir = create_temp_dir("eels_%d" % Time.get_ticks_usec())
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
	var region: Region = _router.current_region()
	for node: Node in region.get_node(^"Citizens").get_children():
		if (node as Citizen).art_id == &"citizen_eel_seller":
			_her = node as Citizen
		node.set_physics_process(false)
		node.set_process(false)
	_quiet()
	var second: Player = (load(RIG) as PackedScene).instantiate() as Player
	second.player_index = 2
	_heroes = [region.player(1), second]
	second.position = Vector2(7360, 6520)
	region.add_child(second)
	for h: Player in _heroes:
		h.set_physics_process(false)
	_heroes[0].global_position = Vector2(7300, 6520)
	await get_tree().physics_frame


## Nothing but the test frightens her, and the hero only watches, from the quay.
func _quiet() -> void:
	var region: Region = _router.current_region()
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		(node as Enemy).process_mode = Node.PROCESS_MODE_DISABLED
	for node: Node in region.find_children("*", "RunnerSpawner", true, false):
		node.process_mode = Node.PROCESS_MODE_DISABLED
	region.player(1).set_physics_process(false)
	region.player(1).global_position = Vector2(7300, 6520)


func after_test() -> void:
	ArtCatalog.reset()
	Tuning.load_all()
	SaveStoreTestHelper.remove_tree(_dir)


func _tick() -> void:
	_her.process_tick(DT)
	_her.update_sprite()
	_one_basket()


func _one_basket() -> void:
	var c: CitizenCatch = _her.catching
	if c.baskets_shown() != 1 or c.ground.visible != (c.rules.on_ground and not c.is_basket_in_hands()):
		fail("%d baskets in phase %d" % [c.baskets_shown(), c.rules.phase])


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


func _outdoors() -> bool:
	return not _her.is_indoors()


func test_her_whole_day_twice() -> void:
	var rules: FishCatch = _her.catching.rules
	assert_bool(_her.is_indoors()).is_true()
	for day: int in 2:
		_until(_outdoors)
		var time: float = 0.0
		while not rules.is_working():
			assert_array(rules.basket).is_empty()
			assert_str(_her.body_sprite.art_id).is_equal("eel_seller_empty")
			_tick()
			time += DT
			assert_float(time).is_less(30.0)
		var caught: Array[StringName] = []
		while rules.is_working():
			var in_hand: StringName = rules.in_hand
			var had: int = rules.basket.size()
			if rules.phase in [P.PUT_DOWN, P.PICK_UP]:
				assert_str(_her.body_sprite.art_id).is_equal("eel_seller_basket")
				assert_str(_her.body_sprite.animation).is_equal("set_%d" % (_her.catching.set_step() + 1))
			else:
				assert_str(_her.body_sprite.art_id).is_equal("eel_seller_catch")
				assert_str(_her.body_sprite.animation).is_equal(CitizenCatch.POSES[rules.phase])
			assert_bool(_her.body_sprite.flip_h).is_equal(CitizenCatch.AT_BASKET.has(rules.phase))
			_tick()
			time += DT
			if rules.basket.size() > had:
				caught.append(in_hand)
		assert_int(caught.size()).is_equal(Tuning.citizens.catch_count)
		while _outdoors():
			assert_array(rules.basket).is_equal(caught)
			assert_str(_her.body_sprite.art_id).is_equal("eel_seller_empty")
			_tick()
			time += DT
			assert_float(time).is_less(120.0)
		_tick()
		assert_array(rules.basket).is_empty()


## Her feet are in the water, the basket on dry ground, 300 px from every
## cluster member, and not far from her door.
func test_the_place_is_right() -> void:
	var c: CitizenCatch = _her.catching
	var at: Vector2 = _her.brain.waypoints[c.stop_index]
	assert_float(RiverCourse.inside(at)).is_greater(RiverArt.WET)
	assert_float(RiverCourse.inside(at + CitizenCatch.BASKET_AT)).is_less(0.0)
	# Her hands go into open water, not into the foam at the bank.
	for pose: StringName in CitizenCatch.UNDER:
		for hand: Vector2 in CitizenCatch.UNDER[pose]:
			assert_float(RiverCourse.inside(at + hand / ArtCatalog.DETAIL)).is_greater(20.0)
	assert_float(at.distance_to(_her.brain.waypoints[0])).is_less(400.0)
	for cluster: EncounterCluster in _router.current_region().clusters():
		if cluster.is_patrol():
			continue
		for e: Enemy in cluster.living_members():
			for stop: Vector2 in _her.brain.waypoints:
				assert_float(stop.distance_to(e.global_position)).is_greater_equal(300.0)


## A fright at every step of the round, by a landed blow and by an enemy seen:
## one basket at every tick, and she still brings the full catch home.
func test_a_fright_anywhere_leaves_one_basket_and_she_carries_on() -> void:
	var rules: FishCatch = _her.catching.rules
	Tuning.citizens.catch_count = 2
	Tuning.citizens.calm_time = 0.5
	var steps: Dictionary = {
		"her step": func() -> bool: return _her.brain.is_pausing() and _her.brain.target_index == 1,
		"on the way out": func() -> bool: return _her.global_position.y > 6600.0 and rules.basket.is_empty(),
		"home, in the river": func() -> bool: return rules.done and _her.global_position.x < 6990.0,
		"home, on the quay": func() -> bool: return rules.done and _her.brain.is_pausing() \
			and _her.brain.target_index > _her.catching.stop_index and _outdoors(),
	}
	for phase: String in P.keys():
		if phase not in ["NONE", "TAKE_NET", "PUT_NET"]:
			steps["catching: " + phase] = func() -> bool: return rules.phase == P[phase]
	for step: String in steps:
		_until(func() -> bool: return _her.is_indoors())
		_until(_outdoors)
		_until(steps[step])
		var had: Array[StringName] = rules.basket.duplicate()
		_her.notice_hit(_her.global_position + Vector2(60, 30))
		assert_bool(_her.is_scattering()).override_failure_message(step).is_true()
		_her.update_sprite()
		_one_basket()
		assert_str(_her.body_sprite.art_id).override_failure_message(step).is_equal("eel_seller_empty")
		assert_array(rules.basket).override_failure_message(step).is_equal(had)
		_until(func() -> bool: return not _her.is_scattering())
		# Home, with everything she had and what was missing.
		var last: Array[StringName] = []
		for i: int in roundi(150.0 / DT):
			if _her.is_indoors():
				break
			last = rules.basket.duplicate()
			_tick()
		assert_bool(_her.is_indoors()).override_failure_message(step).is_true()
		assert_int(last.size()).override_failure_message(step).is_equal(2)
		assert_array(last.slice(0, had.size())).override_failure_message(step).is_equal(had)


## Either player, at every step outdoors; the work waits, and she turns.
func test_both_players_can_talk_to_her_anywhere_outdoors() -> void:
	var rules: FishCatch = _her.catching.rules
	Tuning.citizens.catch_count = 1
	var steps: Array[Callable] = [
		func() -> bool: return _her.global_position.y > 6480.0 and _her.velocity.y > 1.0,
		func() -> bool: return rules.done and _her.velocity.x > 1.0,
		func() -> bool: return rules.done and _her.velocity.y < -1.0,
	]
	for phase: FishCatch.Phase in P.values():
		if phase not in [P.NONE, P.TAKE_NET, P.PUT_NET]:
			steps.append(func() -> bool: return rules.phase == phase)
	for i: int in steps.size():
		_until(func() -> bool: return _her.is_indoors())
		_until(_outdoors)
		_until(steps[i])
		for hero: Player in _heroes:
			for side: float in [-1.0, 1.0]:
				var home: Vector2 = hero.global_position
				hero.global_position = _her.global_position + Vector2(30.0 * side, 4.0)
				var box: DialogueBox = _her.talk.interact(hero)
				assert_object(box).override_failure_message("step %d" % i).is_not_null()
				var at: Vector2 = _her.global_position
				var phase: FishCatch.Phase = rules.phase
				var left: float = rules.left
				for t: int in 30:
					_tick()
				assert_vector(_her.global_position).is_equal(at)
				assert_int(rules.phase).is_equal(phase)
				assert_float(rules.left).is_equal(left)
				# With the basket in her hands she keeps still.
				assert_str(_her.body_sprite.facing).is_equal("left" if _her.catching.is_basket_in_hands()
					else "right" if side > 0.0 else "left")
				box.close()
				hero.global_position = home
				await get_tree().process_frame


func test_a_hero_on_her_spot_makes_her_wait() -> void:
	_until(_outdoors)
	_heroes[1].global_position = _her.brain.waypoints[_her.catching.stop_index]
	await get_tree().physics_frame
	for i: int in roundi(15.0 / DT):
		_tick()
	assert_bool(_her.catching.is_working()).is_false()
	assert_bool(_her.catching.rules.done).is_false()
	_heroes[1].global_position = Vector2(7360, 6520)
	await get_tree().physics_frame
	_until(func() -> bool: return _her.catching.is_working(), 5.0)


## The same steps, tick for tick, with the pictures and without.
func test_her_pictures_change_nothing_and_missing_ones_are_safe() -> void:
	var ways: Array = []
	for table: Dictionary in [ArtCatalog.TABLE, {}, _without(&"eel_seller_catch"), _without(&"eel_seller_empty"),
			_without(&"eel_seller_basket"), _without(&"eel_seller_bare")]:
		ArtCatalog.use(table)
		_her.catching.rules.sell()
		_her.catching.rules.dice.seed = 7
		_same_river()
		_her.global_position = _her.brain.waypoints[0]
		_her.setup()
		var way: Array = []
		for i: int in roundi(60.0 / DT):
			_her.process_tick(DT)
			_her.update_sprite()
			_her.catching.ground.queue_redraw()
			way.append([_her.global_position, _her.catching.rules.phase, _her.catching.rules.basket.size()])
			if _her.body_sprite.is_shown():
				assert_int(_her.catching.baskets_shown()).is_equal(1)
		ways.append(way)
	for way: Array in ways:
		assert_bool(way == ways[0]).is_true()
	assert_int(ways[0][-1][2]).is_greater(0)


func _without(id: StringName) -> Dictionary:
	var out: Dictionary = ArtCatalog.TABLE.duplicate(true)
	out.erase(id)
	return out


## A save made while she works, or while the party is in her shop, holds
## nothing about her.
func test_nothing_is_saved() -> void:
	_until(func() -> bool: return _her.catching.rules.basket.size() == 2)
	_router.go_to(SHOP, &"door")
	assert_bool(_gs.trips.has(_ID)).is_true()
	var saved: String = JSON.stringify(SaveCodec.to_dict(_gs.data))
	for word: String in ["fish_", "eel_seller", "basket", "catch", "trip"]:
		assert_bool(saved.contains(word)).override_failure_message(word).is_false()


# --- the bell on her counter ---

const SHOP: StringName = &"eel_mongers_shack"
const _ID: StringName = &"citadel_citizen_03"


func _enter_shop() -> ShopKeeper:
	_router.go_to(SHOP, &"door")
	var keeper: ShopKeeper = _router.current_region().get_node(^"ShopKeeper") as ShopKeeper
	keeper.set_process(false)
	keeper.bell.set_process(false)
	return keeper


func _back_out() -> void:
	_router.go_to(WorldMap.CITADEL, &"eel_mongers_shack_door")
	for node: Node in _router.current_region().get_node(^"Citizens").get_children():
		if (node as Citizen).citizen_id == _ID:
			_her = node as Citizen
			_her.set_physics_process(false)
			_her.set_process(false)
	_quiet()


## At every step of her trip: nobody behind the counter, and outside she goes
## on exactly there, with the same fish, the one in her hands included.
func test_while_she_is_out_the_counter_is_empty_and_she_goes_on_where_she_was() -> void:
	var steps: Array[Callable] = [
		func() -> bool: return _her.global_position.y > 6550.0,
		func() -> bool: return _her.catching.rules.done and _her.velocity.x > 1.0,
		func() -> bool: return _her.catching.rules.done and _her.brain.is_pausing() \
			and _her.brain.target_index > _her.catching.stop_index,
	]
	for phase: FishCatch.Phase in P.values():
		if phase not in [P.NONE, P.TAKE_NET, P.PUT_NET]:
			steps.append(func() -> bool: return _her.catching.rules.phase == phase)
	Tuning.citizens.catch_count = 2
	for i: int in steps.size():
		var what: String = "step %d" % i
		_until(func() -> bool: return _her.is_indoors())
		_until(_outdoors)
		_until(steps[i])
		_tick()
		var rules: FishCatch = _her.catching.rules
		var want: Array = [_her.global_position, rules.phase, rules.left, rules.in_hand,
			rules.basket.duplicate(), rules.done, _her.brain.target_index, _her.brain.state,
			_her.brain.pause_left if _her.brain.is_pausing() else 0.0]
		var keeper: ShopKeeper = _enter_shop()
		assert_bool(keeper.is_out()).override_failure_message(what).is_true()
		assert_bool(keeper.body_sprite.is_shown()).is_false()
		assert_bool(keeper.is_solid()).is_false()
		assert_str(keeper.prompt_text()).is_equal("Ring")
		_back_out()
		var now: FishCatch = _her.catching.rules
		assert_array([_her.global_position, now.phase, now.left, now.in_hand, now.basket, now.done,
			_her.brain.target_index, _her.brain.state,
			_her.brain.pause_left if _her.brain.is_pausing() else 0.0]) \
			.override_failure_message(what).is_equal(want)
		assert_float(_her.modulate.a).is_equal(1.0)
		assert_bool(_gs.trips.is_empty()).is_true()
		await get_tree().process_frame
		_her.update_sprite()
		_one_basket()


## Either player rings; about 3 seconds later she stands there, another second
## later her basket is on the barrel with her real catch in it, and she can be
## talked to. Afterwards she is at home.
func test_the_bell_brings_her_in() -> void:
	for index: int in 2:
		_until(_outdoors)
		_until(func() -> bool: return _her.catching.rules.basket.size() == 2)
		var fish: Array[StringName] = _her.catching.rules.basket.duplicate()
		var keeper: ShopKeeper = _enter_shop()
		var hero: Player = _router.current_region().player(1)
		hero.player_index = index + 1
		hero.global_position = keeper.global_position + Vector2(0, 36)
		keeper.update_prompt()
		assert_bool(keeper.is_prompt_showing()).is_true()
		# Over the head of a hero who stands in front of it.
		assert_float(keeper.mark_height(44.0, 0.0)).is_greater(90.0)
		assert_object(keeper.interact(hero)).is_null()
		var time: float = 0.0
		var seen_coming: bool = false
		while keeper.is_out() and time < 10.0:
			keeper.update_prompt()
			assert_bool(keeper.is_prompt_showing()).is_false()
			assert_bool(keeper.is_in_group(&"interactables")).is_false()
			# Ringing again changes nothing.
			keeper.bell.ring()
			keeper.bell.tick(DT)
			time += DT
			if keeper.bell.walker != null:
				seen_coming = true
				assert_bool(keeper.body_sprite.is_shown()).is_false()
				# One basket: with her, or on the barrel once she has let go of it.
				var sprite: ActorSprite = keeper.bell.walker.get_child(0) as ActorSprite
				assert_bool(keeper.basket.visible).is_equal(sprite.animation == &"set_6")
		assert_float(time).is_between(3.5, 4.5)
		assert_bool(seen_coming).is_true()
		assert_object(keeper.bell.walker).is_null()
		assert_str(keeper.body_sprite.art_id).is_equal("eel_seller_bare")
		assert_bool(keeper.basket.visible).is_true()
		assert_array(keeper.bell.trip.rules.basket).is_equal(fish)
		assert_bool(keeper.is_solid()).is_true()
		assert_str(keeper.prompt_text()).is_equal("Talk")
		var box: DialogueBox = keeper.interact(hero)
		assert_object(box).is_not_null()
		assert_str(box.speaker()).is_equal("Eel-Monger")
		box.close()
		_back_out()
		assert_bool(_her.is_indoors()).is_true()
		assert_array(_her.catching.rules.basket).is_empty()
		await get_tree().process_frame


func test_at_home_she_stands_behind_the_counter_as_ever() -> void:
	assert_bool(_her.is_indoors()).is_true()
	var keeper: ShopKeeper = _enter_shop()
	assert_bool(keeper.is_out()).is_false()
	assert_str(keeper.body_sprite.art_id).is_equal("eel_seller_bare")
	assert_bool(keeper.basket.visible).is_true()
	assert_bool(keeper.barrel.is_shown()).is_true()
	assert_str(keeper.prompt_text()).is_equal("Talk")
	assert_object(keeper.interact(_router.current_region().player(1))).is_not_null()


## Frightened when the party leaves: calm again when they are back, still on
## the right side of her work. A rest in camp starts her day over.
func test_a_fright_is_forgotten_and_a_rest_begins_the_day_anew() -> void:
	_until(func() -> bool: return _her.catching.rules.basket.size() == 1 \
		and _her.catching.rules.phase == P.WRIGGLE)
	_her.notice_hit(_her.global_position + Vector2(40, 0))
	_enter_shop()
	_back_out()
	assert_bool(_her.is_scattering()).is_false()
	assert_int(_her.catching.rules.basket.size()).is_equal(1)
	_until(func() -> bool: return _her.catching.rules.done)
	assert_int(_her.catching.rules.basket.size()).is_equal(Tuning.citizens.catch_count)
	_enter_shop()
	_gs.rest_at(WorldMap.CAMP_CAMPFIRE, WorldMap.CAMP)
	assert_bool(_gs.trips.is_empty()).is_true()
	_back_out()
	assert_bool(_her.is_indoors()).is_true()


## Without pictures the bell works just the same.
func test_the_bell_works_without_art() -> void:
	ArtCatalog.set_placeholders(true)
	_until(func() -> bool: return _her.catching.rules.basket.size() == 1)
	var keeper: ShopKeeper = _enter_shop()
	keeper.interact(_router.current_region().player(1))
	for i: int in roundi(5.0 / DT):
		keeper.bell.tick(DT)
	assert_bool(keeper.is_out()).is_false()
	assert_object(keeper.interact(_router.current_region().player(1))).is_not_null()
