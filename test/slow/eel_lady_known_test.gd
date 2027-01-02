extends GdUnitTestSuite
## Eel Lady Plan part 3 in play: at stage 3 her house is mended and two people
## from Baker's Row come down the Grand Stair, wait beside her door and go home.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const DT: float = 1.0 / 30.0
const SHOP: StringName = &"eel_mongers_shack"
const FRONT: StringName = &"eel_mongers_shack_front"
const CUSTOMERS: Array[StringName] = [&"citadel_citizen_10", &"citadel_citizen_11"]
## Their walk is longer than any other round: a limit of its own, seconds.
const LONGEST: float = 300.0
const HOUSE_HELPED: String = "Eel-Monger: New roof. Your brass is up there somewhere, holding off the rain."
const HOUSE_ALONE: String = "Eel-Monger: Roof's mended. I kept the bowl under it. Habit."
const NET_LINES: Array[String] = ["Eel-Monger: That net? Half of it's yours. The half with the holes.",
	"Eel-Monger: See the net? New.", "Eel-Monger: Did it all myself. Eel by eel."]
const VISIT_LINES: Dictionary = {
	&"citadel_citizen_10": "It's a real queue. I'm in it. I could cry.",
	&"citadel_citizen_11": "I came for eels. I have eels. I don't know what to do with my face.",
}

var _dir: String
var _gs: Node
var _router: Node


func before_test() -> void:
	Tuning.load_all()
	_dir = create_temp_dir("eel_known_%d" % Time.get_ticks_usec())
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

func _start(stage: int, players: int = 1) -> void:
	_gs.player_count = players
	_gs.new_game()
	_gs.add_coins(50)
	_lady().stage = stage
	_router.start_game()


func _lady() -> EelLady:
	return _gs.data.eel_lady


func _p(index: int = 1) -> Player:
	return _router.current_region().player(index)


func _rest(wake: StringName = DayPhase.DAY) -> void:
	_router.go_to(WorldMap.CAMP, &"camp_fire")
	_router.current_region().campfire(WorldMap.CAMP_CAMPFIRE).rest(_p(), wake)


func _quit_and_continue() -> void:
	_gs.save()
	assert_bool(_gs.continue_game()).is_true()
	_router.start_game()


func _buy_eels() -> void:
	_router.go_to(SHOP, &"door")
	var shop: BrassShop = _keeper().open_shop(_p())
	assert_bool(shop.select_id(BrassGoods.EELS)).is_true()
	assert_bool(shop.choose()).is_true()
	shop.close()


func _keeper() -> ShopKeeper:
	var keeper: ShopKeeper = _router.current_region().get_node(^"ShopKeeper") as ShopKeeper
	keeper.set_process(false)
	keeper.bell.set_process(false)
	return keeper


## Into the Citadel, where only the test moves the citizens and nothing else
## frightens them. The heroes stand on the quay, out of everybody's way.
func _to_the_citadel() -> void:
	_router.go_to(WorldMap.CITADEL, WorldMap.CITADEL_ENTRY_SPAWN)
	var region: Region = _router.current_region()
	for node: Node in region.get_node(^"Citizens").get_children():
		node.set_physics_process(false)
		node.set_process(false)
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		node.process_mode = Node.PROCESS_MODE_DISABLED
		node.remove_from_group(&"enemies")  # one frozen beside them would scare them for ever
	for node: Node in region.find_children("*", "RunnerSpawner", true, false):
		node.process_mode = Node.PROCESS_MODE_DISABLED
	for p: Player in region.players():
		p.set_physics_process(false)
		p.global_position = Vector2(7340 + 60 * p.player_index, 6540)
	await get_tree().physics_frame


func _citizen(id: StringName) -> Citizen:
	for node: Node in _router.current_region().get_node(^"Citizens").get_children():
		if (node as Citizen).citizen_id == id:
			return node as Citizen
	return null


func _shack() -> ArtProp:
	for node: Node in _router.current_region().get_node(^"Fronts").get_children():
		if (node as ArtProp).art_id == FRONT:
			return node as ArtProp
	return null


## The stops of [param c]'s round where it stays, in the scene: at home, or
## those of its visit.
func _waits(c: Citizen, visit: bool) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for stop: Node in c.get_children():
		if stop is RoundStop and (stop as RoundStop).visit == visit and (stop as RoundStop).pause != 0.0 \
				and (stop as RoundStop).only != Citizen.QUEUE:  # the stall: mud_kid_job_play_test
			out.append((stop as RoundStop).global_position)
	return out


func _on_the_stair(at: Vector2) -> bool:
	return absf(at.x - 5760.0) <= 128.0


## Walks [param c] once round; returns the places where it waited.
func _walk_round(c: Citizen) -> Array[Vector2]:
	var waited: Array[Vector2] = []
	var left: bool = false
	for i: int in roundi(LONGEST / DT):
		c.process_tick(DT)
		if c.brain.is_pausing():
			if waited.is_empty() or waited[-1] != c.global_position:
				waited.append(c.global_position)
			if left and c.brain.target_index == 0:
				return waited
			left = left or c.brain.target_index != 0
	fail("%s did not get round" % c.citizen_id)
	return waited


## Until [param c] waits beside her door.
func _until_there(c: Citizen) -> void:
	for i: int in roundi(LONGEST / DT):
		if c.is_visiting() and c.brain.is_pausing():
			return
		c.process_tick(DT)
	fail("%s never came" % c.citizen_id)


## Talks to [param npc] to the end; returns its lines.
func _talk(npc: Talkable) -> Array[String]:
	var lines: Array[String] = []
	var ended: Array[bool] = []
	var box: DialogueBox = npc.interact(_p())
	assert_object(box).is_not_null()
	box.auto_step = false
	if box.line != null:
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


func _news(told: Array[String]) -> Array[String]:
	return told.filter(func(line: String) -> bool:
		return line in NET_LINES or line in [HOUSE_HELPED, HOUSE_ALONE])


# --- rests and the save ---

func test_six_rests_alone_four_with_eels_and_quitting_keeps_it() -> void:
	for buys: bool in [false, true]:
		_start(1)
		for n: int in 4 if buys else 6:
			assert_int(_lady().stage).is_less(3)
			if buys:
				_buy_eels()
			_rest()
			_quit_and_continue()
		assert_int(_lady().stage).is_equal(3)
		await _to_the_citadel()
		assert_str(_shack().state).is_equal("mended")
		_router.go_to(SHOP, &"door")
		assert_array(_news(await _talk(_keeper()))).is_equal(
			[HOUSE_HELPED if buys else HOUSE_ALONE] as Array[String])
		_quit_and_continue()
		_router.go_to(SHOP, &"door")
		assert_array(_news(await _talk(_keeper()))).is_empty()
		await _to_the_citadel()
		assert_str(_shack().state).is_equal("mended")


# --- the news ---

## The net was never mentioned: she tells only the house, and the net counts as
## told. Told in the street, it is not told again at the counter.
func test_only_the_newest_news_and_only_once() -> void:
	_start(2)
	_router.go_to(SHOP, &"door")
	_lady().stage = 3
	assert_array(_news(await _talk(_keeper()))).is_equal([HOUSE_ALONE] as Array[String])
	assert_array(_news(await _talk(_keeper()))).is_empty()
	assert_bool(_gs.data.flag(EelLady.NET_TOLD)).is_true()
	_start(3)
	await _to_the_citadel()
	var her: Citizen = _citizen(&"citadel_citizen_03")
	while her.is_indoors():
		her.process_tick(DT)
	assert_array(_news(await _talk(her.talk))).is_equal([HOUSE_ALONE] as Array[String])
	assert_array(_news(await _talk(her.talk))).is_empty()


# --- the house ---

func test_the_house_changes_its_picture_and_nothing_else() -> void:
	var grounds: Array = []
	for stage: int in [1, 2, 3]:
		_start(stage)
		await _to_the_citadel()
		var shack: ArtProp = _shack()
		var want: String = "mended" if stage == 3 else "idle"
		assert_str(shack.state).is_equal(want)
		assert_str(shack.picture.animation).is_equal(want)
		var solid: Array[Rect2] = []
		for shape: Node in shack.body.get_children():
			var c: CollisionShape2D = shape as CollisionShape2D
			solid.append(Rect2(c.global_position, (c.shape as RectangleShape2D).size))
		grounds.append([shack.global_position, solid, shack.doorway, shack.fades, shack.picture_rect(),
			(_router.current_region().get_node(^"FrontThings/EelBarrel") as Node2D).global_position])
	assert_array(grounds[1]).is_equal(grounds[0])
	assert_array(grounds[2]).is_equal(grounds[0])


func test_without_the_new_picture_it_keeps_the_old_one_and_without_any_the_block() -> void:
	var table: Dictionary = ArtCatalog.TABLE.duplicate(true)
	(table[FRONT]["anims"] as Dictionary).erase(&"mended")
	ArtCatalog.use(table)
	_start(3)
	await _to_the_citadel()
	assert_bool(_shack().picture.is_shown()).is_true()
	assert_str(_shack().picture.animation).is_equal("idle")
	table.erase(FRONT)
	ArtCatalog.use(table)
	await _to_the_citadel()
	assert_bool(_shack().picture.is_shown()).is_false()
	assert_object(_shack().body).is_not_null()


## However her stage is raised, what stands before a hero stays as it was.
func test_nothing_changes_while_the_party_is_in_the_citadel_or_in_her_shop() -> void:
	_start(2)
	await _to_the_citadel()
	_gs.raise_eel_lady()
	for i: int in 5:
		await get_tree().process_frame
	assert_str(_shack().state).is_equal("idle")
	assert_str(_shack().picture.animation).is_equal("idle")
	for id: StringName in CUSTOMERS:
		assert_bool(_citizen(id).makes_visits()).is_false()
	# A stroll through the city and her shop moves her on by nothing.
	_start(2)
	_lady().points = 6
	_lady().rests = 5
	for i: int in 3:
		await _to_the_citadel()
		_router.go_to(SHOP, &"door")
	await _to_the_citadel()
	assert_int(_lady().stage).is_equal(2)
	assert_str(_shack().state).is_equal("idle")
	_rest()
	assert_int(_lady().stage).is_equal(3)
	await _to_the_citadel()
	assert_str(_shack().state).is_equal("mended")


# --- the net on its rack ---

func _rack() -> ArtProp:
	return _router.current_region().get_node(^"FrontThings/NetRack") as ArtProp


## From stage 2 on, and before that nothing at all: no picture, nothing solid.
func test_the_net_hangs_on_its_rack_from_stage_2_on() -> void:
	for stage: int in [1, 2, 3]:
		_start(stage)
		await _to_the_citadel()
		assert_bool(_rack().is_visible_in_tree()).is_equal(stage >= 2)
		assert_bool(_rack().body != null).is_equal(stage >= 2)
		assert_bool(_rack().picture.is_shown()).is_true()


## Raised before the party's eyes, it waits until the region is loaded again.
func test_the_rack_never_appears_in_front_of_anybody() -> void:
	_start(1)
	await _to_the_citadel()
	_gs.raise_eel_lady()
	for i: int in 5:
		await get_tree().process_frame
	assert_int(_lady().stage).is_equal(2)
	assert_bool(_rack().visible).is_false()
	assert_object(_rack().body).is_null()
	await _to_the_citadel()
	assert_bool(_rack().visible).is_true()


## Clear of the shack, its door, the barrel, her way and her customers' ways,
## and with no gap to the cliff behind it for anybody to get stuck in.
func test_the_rack_stands_in_nobodys_way() -> void:
	_start(3)
	await _to_the_citadel()
	var things: Node = _router.current_region().get_node(^"FrontThings")
	var solid: Array[Rect2] = []
	for thing: String in ["NetRack", "GoodsBarrel", "EelBarrel"]:
		var prop: ArtProp = things.get_node(thing) as ArtProp
		solid.append(Rect2(prop.global_position + prop.footprint.position, prop.footprint.size))
	assert_bool(solid[1].grow(2.0 * Citizen.BODY_RADIUS).intersects(solid[2])).is_false()
	assert_float(_rack().picture_rect().end.x).is_less_equal(_shack().picture_rect().position.x)
	for i: int in 2:
		assert_float(solid[i].end.x).is_less_equal(_shack().picture_rect().position.x)
		assert_float(solid[i].position.y - 6400.0).is_less(Citizen.BODY_RADIUS)
	for id: StringName in [&"citadel_citizen_03", CUSTOMERS[0], CUSTOMERS[1]]:
		var ways: Array[Vector2] = _citizen(id).brain.waypoints
		for i: int in ways.size():
			var to: Vector2 = ways[(i + 1) % ways.size()]
			for k: int in 101:
				for r: Rect2 in solid:
					assert_bool(r.grow(Citizen.BODY_RADIUS + 1.0).has_point(ways[i].lerp(to, k / 100.0))) \
						.override_failure_message("%s, stop %d" % [id, i]).is_false()


# --- the customers ---

func test_both_customers_are_painted() -> void:
	_start(3)
	await _to_the_citadel()
	for id: StringName in CUSTOMERS:
		var c: Citizen = _citizen(id)
		assert_bool(ArtCatalog.has_art(c.art_id)).override_failure_message(id).is_true()

func test_at_stage_3_they_walk_all_the_way_down_and_home_again() -> void:
	_start(3)
	await _to_the_citadel()
	for id: StringName in CUSTOMERS:
		var c: Citizen = _citizen(id)
		var home: Array[Vector2] = _waits(c, false)
		var want: Array[Vector2] = [home[0]]
		want.append_array(_waits(c, true))
		want.append_array(home.slice(1))
		want.append(home[0])
		assert_array(_walk_round(c)).override_failure_message(id).is_equal(want)


## Hour after hour, both are at her door together in every round.
func test_they_meet_at_her_door_every_time() -> void:
	_start(3)
	await _meet_every_time(720.0)


## At stage 5 both stop at the market stall too, for the same time.
func test_they_still_meet_when_they_stop_at_the_stall() -> void:
	_start(5)
	_gs.data.mud_kid.stage = 5
	await _meet_every_time(855.0)


func _meet_every_time(seconds: float) -> void:
	await _to_the_citadel()
	var both: Array[int] = []
	for i: int in roundi(seconds / DT):
		var there: int = 0
		for id: StringName in CUSTOMERS:
			_citizen(id).process_tick(DT)
			there += 1 if _citizen(id).is_visiting() else 0
		if there == 2 and (both.is_empty() or i - both[-1] > roundi(60.0 / DT)):
			both.append(i)
		elif there == 2:
			both[-1] = i
	assert_int(both.size()).is_equal(3)


func test_before_stage_3_and_at_night_they_keep_todays_round() -> void:
	for what: Array in [[1, DayPhase.DAY], [2, DayPhase.DAY], [3, DayPhase.NIGHT]]:
		_start(what[0])
		_gs.set_phase(what[1])
		await _to_the_citadel()
		for id: StringName in CUSTOMERS:
			var c: Citizen = _citizen(id)
			# A player near by, or it would be asleep.
			_p().global_position = c.global_position + Vector2(0, 300)
			var home: Array[Vector2] = _waits(c, false)
			assert_array(c.brain.waypoints).is_equal(home)
			var waited: Array[Vector2] = _walk_round(c)
			assert_array(waited).is_equal(home + ([home[0]] as Array[Vector2]))
			assert_bool(c.brain.beyond.has_area()).is_false()


func test_nightfall_finds_nobody_left_on_the_wharf() -> void:
	_start(3)
	await _to_the_citadel()
	for id: StringName in CUSTOMERS:
		_until_there(_citizen(id))
	_gs.set_phase(DayPhase.NIGHT)
	for id: StringName in CUSTOMERS:
		var c: Citizen = _citizen(id)
		assert_bool(c.district.contains(c.global_position)).is_true()
		assert_bool(c.makes_visits()).is_false()
	_gs.set_phase(DayPhase.DAY)
	for id: StringName in CUSTOMERS:
		assert_bool(_citizen(id).makes_visits()).is_true()


## Everyone but the two, at stage 3 by day, frightened now and then: never out
## of their district, never on the stair of their own will.
func test_every_other_citizen_stays_home_and_off_the_stair() -> void:
	_start(3)
	await _to_the_citadel()
	var others: int = 0
	for node: Node in _router.current_region().get_node(^"Citizens").get_children():
		var c: Citizen = node as Citizen
		if c.citizen_id in CUSTOMERS:
			continue
		others += 1
		assert_bool(c.brain.beyond.has_area()).is_false()
		# The mud kid may leave only on the days he works at her stall, which is not yet.
		assert_str(c.visit_district).is_equal("bakers_row" if c.citizen_id == MudlarkBoat.BROTHER else "")
		assert_bool(c.makes_visits()).is_false()
		var n: int = c.brain.waypoints.size()
		for i: int in n:
			var a: Vector2 = c.brain.waypoints[i]
			var b: Vector2 = c.brain.waypoints[(i + 1) % n]
			for k: int in 21:
				var at: Vector2 = a.lerp(b, k / 20.0)
				assert_bool(_on_the_stair(at)).override_failure_message(c.name).is_false()
				assert_bool(c.district.contains(at)).override_failure_message(c.name).is_true()
		var only: PhaseOnly = PhaseOnly.of(c)
		if only != null and only.when == DayPhase.Show.NIGHT:
			only.apply(DayPhase.NIGHT)
			await get_tree().physics_frame
		var area: Rect2 = c.district.world_rect().grow(0.01)
		for i: int in 600:
			if i % 150 == 0:
				c.brain.alarm(c.global_position + Vector2(90, 0).rotated(i))
			BodyMotion.move(c, c.brain.step(c.global_position, DT))
			assert_bool(area.has_point(c.global_position)).override_failure_message(c.name).is_true()
	assert_int(others).is_equal(44)  # with Minnow


## A blow from every side at every part of the way. Who was on the way there
## still goes there, and everybody gets home, through the stair and no wall.
func test_a_fright_anywhere_on_the_way_and_they_go_on_with_it() -> void:
	_start(3)
	await _to_the_citadel()
	var turn: int = 0
	var on_stair: int = 0
	for id: StringName in CUSTOMERS:
		var c: Citizen = _citizen(id)
		var b: CitizenBrain = c.brain
		var n: int = b.waypoints.size()
		for leg: int in n:
			var from: Vector2 = b.waypoints[posmod(leg - 1, n)]
			var steps: int = maxi(1, ceili(from.distance_to(b.waypoints[leg]) / 130.0))
			for k: int in steps:
				turn += 1
				var at: Vector2 = from.lerp(b.waypoints[leg], (k + 0.5) / steps)
				var what: String = "%s leg %d at %s" % [id, leg, at]
				c.global_position = at
				b.resume(leg, false, 0.0)
				b.visited = leg == 0 or leg > b.visit_stop
				var had_been: bool = b.visited
				on_stair += 1 if _on_the_stair(at) else 0
				c.notice_hit(at + Vector2(50, 0).rotated(turn * TAU * 0.381966))
				assert_bool(c.is_scattering()).override_failure_message(what).is_true()
				_gets_home(c, had_been, what)
	assert_int(on_stair).is_greater(20)


## Chased about for half a minute, then left in peace.
func test_chased_across_the_city_they_still_get_home() -> void:
	_start(3)
	await _to_the_citadel()
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	for id: StringName in CUSTOMERS:
		var c: Citizen = _citizen(id)
		for run: int in 40:
			var leg: int = dice.randi_range(0, c.brain.waypoints.size() - 1)
			c.global_position = c.brain.waypoints[leg]
			c.brain.resume(leg, false, 0.0)
			c.brain.visited = leg > c.brain.visit_stop
			var side: float = dice.randf() * TAU
			for i: int in roundi(30.0 / DT):
				if i % 30 == 0:
					side += dice.randf_range(-0.7, 0.7)
					c.notice_hit(c.global_position + Vector2(40, 0).rotated(side))
				c.process_tick(DT)
			_gets_home(c, true, "%s run %d from %s" % [id, run, c.global_position])


## Ticks [param c] until it is back at its first stop.
func _gets_home(c: Citizen, had_been: bool, what: String) -> void:
	var there: bool = false
	var row: Rect2 = District.find(get_tree(), &"bakers_row").world_rect().grow(0.01)
	var wharf: Rect2 = District.find(get_tree(), &"wharf").world_rect().grow(0.01)
	for i: int in roundi(2.0 * LONGEST / DT):
		c.process_tick(DT)
		if not (row.has_point(c.global_position) or wharf.has_point(c.global_position)):
			fail("%s: out of both districts at %s" % [what, c.global_position])
			return
		there = there or (c.is_visiting() and c.brain.is_pausing())
		if c.brain.is_pausing() and c.brain.target_index == 0 \
				and c.global_position.distance_to(c.brain.waypoints[0]) < 1.0:
			if not had_been:
				assert_bool(there).override_failure_message(what + ": never came to the shack").is_true()
			return
	fail("%s: never home, at %s for stop %d" % [what, c.global_position, c.brain.target_index])


## Both wait; from every side a hero of either player walks up to the door, goes
## in and talks to her at the counter.
func test_a_hero_of_either_player_reaches_her_door_and_counter_past_them() -> void:
	for index: int in [1, 2]:
		for from: Vector2 in [Vector2(7024, 6640), Vector2(7330, 6470), Vector2(6860, 6470)]:
			_start(3, 2)
			await _to_the_citadel()
			for id: StringName in CUSTOMERS:
				var c: Citizen = _citizen(id)
				c.global_position = _waits(c, true)[0]
				c.brain.resume(c.brain.visit_stop, true, 1000.0)
			await get_tree().physics_frame
			var hero: Player = _p(index)
			hero.global_position = from
			await get_tree().physics_frame
			for goal: Vector2 in [Vector2(7024, 6470), Vector2(7024, 6396)]:
				for i: int in 400:
					if hero.global_position.distance_to(goal) < 1.0:
						break
					BodyMotion.move(hero, (goal - hero.global_position).limit_length(4.0))
				assert_float(hero.global_position.distance_to(goal)) \
					.override_failure_message("player %d from %s" % [index, from]).is_less(1.0)
			for i: int in 5:
				await get_tree().physics_frame
			_router.go_to(SHOP, &"door")
			var keeper: ShopKeeper = _keeper()
			hero = _p(index)
			hero.set_physics_process(false)
			var counter: Vector2 = keeper.global_position + Vector2(0, 60)
			for i: int in 400:
				BodyMotion.move(hero, (counter - hero.global_position).limit_length(4.0))
			assert_float(hero.global_position.distance_to(keeper.global_position)).is_less(70.0)
			assert_object(keeper.interact(hero)).is_not_null()


func test_they_can_be_talked_to_on_the_way_and_speak_of_eels_at_her_door() -> void:
	_start(3)
	await _to_the_citadel()
	for id: StringName in CUSTOMERS:
		var c: Citizen = _citizen(id)
		var line: String = VISIT_LINES[id]
		var spoken: Array[int] = [0]
		for i: int in c.brain.waypoints.size():
			c.global_position = c.brain.waypoints[i]
			c.brain.resume(i, false, 0.0)
			_p().global_position = c.global_position + Vector2(0, 26)
			c.process_tick(DT)
			var told: Array[String] = await _talk(c.talk)
			var here: bool = c.is_visiting()
			spoken[0] += 1 if here else 0
			assert_bool(told.has("%s: %s" % [c.speaker_name, line])).is_equal(here)
			assert_bool(c.current_lines() == PackedStringArray([line])).is_equal(here)
			assert_int(told.size()).is_greater_equal(1)
		assert_int(spoken[0]).is_equal(1)


func test_in_the_queue_one_speaks_at_a_time_and_both_get_their_turn() -> void:
	_start(3)
	await _to_the_citadel()
	var said: Array[StringName] = []
	for id: StringName in CUSTOMERS:
		var c: Citizen = _citizen(id)
		c.global_position = _waits(c, true)[0]
		c.brain.resume(c.brain.visit_stop, true, 1000.0)
		c.line_said.connect(func(_text: String) -> void: said.append(id))
	_p().global_position = Vector2(7120, 6480)
	for i: int in roundi(15.0 / DT):
		for id: StringName in CUSTOMERS:
			_citizen(id).process_tick(DT)
			_citizen(id).bubble.step(DT)
		assert_bool(_citizen(CUSTOMERS[0]).bubble.is_showing()
			and _citizen(CUSTOMERS[1]).bubble.is_showing()).is_false()
	assert_array(said).contains_exactly(CUSTOMERS)


## Somebody waiting at the shack sees them come, though the far end of their
## round is out of the usual range.
func test_they_come_while_a_hero_waits_east_of_the_shack() -> void:
	_start(3)
	await _to_the_citadel()
	_p().global_position = Vector2(7600, 6520)
	var queuer: Citizen = _citizen(CUSTOMERS[0])
	queuer.process_tick(DT)
	assert_float(queuer.global_position.distance_to(_p().global_position)) \
		.is_greater(Tuning.globals.sim_radius)
	assert_bool(queuer.sleeping).is_false()
	_until_there(queuer)


## A hero stands in their way on the stair: they step round.
func test_a_hero_on_the_stair_does_not_send_them_home() -> void:
	_start(3)
	await _to_the_citadel()
	for id: StringName in CUSTOMERS:
		var c: Citizen = _citizen(id)
		_p().global_position = Vector2(5720, 6200)
		await get_tree().physics_frame
		_until_there(c)
		assert_bool(c.brain.visited).is_false()
		c.brain.pause_left = 0.0
		_p().global_position = Vector2(5800, 6200)
		await get_tree().physics_frame
		_gets_home(c, true, String(id))


## A hero stands on their spot: they wait beside, not in the doorway.
func test_with_a_hero_on_their_spot_they_wait_beside_it() -> void:
	_start(3)
	await _to_the_citadel()
	for id: StringName in CUSTOMERS:
		var c: Citizen = _citizen(id)
		_p().global_position = _waits(c, true)[0]
		await get_tree().physics_frame
		_until_there(c)
		assert_float(c.global_position.x - 7024.0).is_greater(32.0 + Citizen.BODY_RADIUS)
