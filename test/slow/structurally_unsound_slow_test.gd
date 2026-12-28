extends GdUnitTestSuite
## Slice 4.5 chunk 6: *Structurally Unsound* in the real scenes, with the
## real Digger, Shooter and Heavy: the chase over the Wharf, the four posts,
## the collapse, the door that is left, and Agnes's shop at camp.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const DT: float = 1.0 / 60.0
const S := preload("res://src/quests/citadel/structurally_unsound.gd")
const HOUSE: StringName = &"toll_house"

var _dir: String
var _gs: Node
var _router: Node


func before_test() -> void:
	Tuning.load_all()
	_dir = create_temp_dir("unsound_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	var host: Node2D = auto_free(Node2D.new())
	add_child(host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, host)
	add_child(_router)


func after_test() -> void:
	Engine.time_scale = 1.0
	Tuning.load_all()
	SaveStoreTestHelper.remove_tree(_dir)


# --- helpers ---

## A game at stage [param stage], standing in [param scene].
func _start(stage: int, scene: StringName = WorldMap.CITADEL, players: int = 1) -> void:
	_gs.player_count = players
	_gs.new_game()
	_gs.recruit_hero(&"vampire")
	if stage >= 0:
		_gs.data.quests[S.QUEST] = {"stage": stage, "done": false}
	_router.start_game()
	await _go(scene)


func _go(scene: StringName) -> void:
	_router.go_to(scene, &"door" if scene == HOUSE else &"toll_house_door"
		if scene == WorldMap.CITADEL else &"camp_fire")
	await _ticks(2)


func _ticks(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## Physics ticks until [param done] or [param limit] of them; false when the
## limit came first.
func _until(done: Callable, limit: int) -> bool:
	for i: int in limit:
		if done.call():
			return true
		await get_tree().physics_frame
	return done.call()


func _p(index: int = 1) -> Player:
	return _router.current_region().player(index)


func _site() -> TollHouseSite:
	return _router.current_region().get_node("TollHouseSite") as TollHouseSite


func _works() -> TollHouseWorks:
	return _router.current_region().get_node("TollHouseWorks") as TollHouseWorks


func _stage() -> int:
	return S.stage(_gs.data)


func _on_disk() -> SaveData:
	return SaveStore.new(_dir).read().data


func _keep_alive() -> void:
	for slot: HeroSlot in _p().party.slots:
		slot.health.heal_full()


## Walks the hero one tick toward [param to]; it never leaves [param e]
## farther behind than [param lead].
func _lead(e: Enemy, to: Vector2, lead: float) -> void:
	var p: Player = _p()
	_keep_alive()
	if p.global_position.distance_to(e.global_position) < lead:
		p.global_position = p.global_position.move_toward(to, 150.0 * DT)


func _blow(e: Enemy, damage: float = 9999.0) -> void:
	if e is Digger:
		(e as Digger).burrow.state = BurrowCycle.State.SURFACED
	var h := Hitbox.new()
	h.damage = damage
	h.source_id = &"brute"
	h.source = _p()
	e.receive_hit(h)
	h.free()


func _talk(npc: Talkable, pick: int = 0) -> void:
	_p().global_position = npc.global_position + Vector2(0, 30)
	var box: DialogueBox = npc.interact(_p())
	assert_object(box).is_not_null()
	for i: int in 600:
		if not is_instance_valid(box) or not box.is_open():
			break
		if box.is_choosing():
			box.select(pick)
		box.press_interact()
		await get_tree().process_frame
	assert_bool(is_instance_valid(box) and box.is_open()).is_false()
	await _ticks(1)


# --- the chase ---

func test_every_soldier_can_really_be_led_to_the_house() -> void:
	await _start(S.FETCH_STAGE)
	var leads: Array[float] = [150.0, 260.0, 120.0]
	for kind: int in ChaseRules.KIND_COUNT:
		var site: TollHouseSite = _site()
		_p().global_position = S.SOLDIER_SPOTS[kind] + Vector2(60, -20)
		await _ticks(3)
		var e: Enemy = site.soldiers[kind]
		assert_bool(site.is_following(kind)).is_true()
		assert_bool(e.quest_enemy).is_true()
		assert_bool(e.counts_for_loot).is_false()
		var in_house: bool = await _until(func() -> bool:
			if S.is_delivered(_gs.data, kind):
				return true
			_lead(e, S.DOOR + Vector2(0, 60), leads[kind])
			return false, 60 * 45)
		assert_bool(in_house).override_failure_message("soldier %d never arrives, he is at %s, returning %s, the hero at %s" % [
			kind, e.global_position, e.is_returning(), _p().global_position]).is_true()
		assert_bool(S.is_delivered(_on_disk(), kind)).is_true()
		assert_int(_stage()).is_equal(S.FETCH_STAGE if kind < 2 else S.POSTS_STAGE)
	assert_int(_gs.region(&"citadel").kill_count).is_equal(0)
	assert_bool(_gs.data.flag(S.bark_flag(&"brute"))).is_true()
	assert_bool(_gs.data.flag(S.bark_flag(&"gunslinger"))).is_false()


func test_each_soldier_keeps_up_at_his_limit_and_goes_home_past_it() -> void:
	await _start(S.FETCH_STAGE)
	var site: TollHouseSite = _site()
	site.auto_step = false
	site.tick(DT)
	var lost: Array[int] = []
	site.soldier_lost.connect(func(kind: int) -> void: lost.append(kind))
	for kind: int in ChaseRules.KIND_COUNT:
		var e: Enemy = site.soldiers[kind]
		e.set_physics_process(false)
		e.dormant = false
		var limit: float = S.lose_distance(kind, Tuning.quest_minigames)
		_p().global_position = e.global_position + Vector2(-limit, 0)
		site.tick(DT)
		assert_bool(site.is_following(kind)).is_true()
		_p().global_position = e.global_position + Vector2(-limit - 1.0, 0)
		site.tick(DT)
		assert_bool(e.is_returning()).is_true()
		assert_bool(site.is_following(kind)).is_false()
		assert_vector(e.home_position).is_equal(S.SOLDIER_SPOTS[kind])
	assert_array(lost).is_equal([0, 1, 2])
	assert_str((_router.current_region().get_node("Agnes") as Agnes).bubble.text) \
		.is_equal(TollHouseSite.NEVER_MIND)


func test_a_lost_and_a_beaten_soldier_come_back_and_the_others_stay() -> void:
	await _start(S.FETCH_STAGE)
	S.deliver(_gs.quests, ChaseRules.SHOOTER)
	await _go(WorldMap.CITADEL)
	var site: TollHouseSite = _site()
	site.auto_step = false
	assert_object(site.soldiers[ChaseRules.SHOOTER]).is_null()
	var digger: Enemy = site.soldiers[ChaseRules.DIGGER]
	digger.global_position += Vector2(200, 0)
	digger.dormant = false
	# The Heavy is beaten: another one is at his post, after a while.
	_blow(site.soldiers[ChaseRules.HEAVY])
	assert_bool(site.soldiers[ChaseRules.HEAVY].alive).is_false()
	_p().global_position = digger.global_position + Vector2(100, 0)
	site.tick(Tuning.quest_minigames.crown_respawn_time - 0.1)
	assert_object(site.soldiers[ChaseRules.HEAVY]).is_null()
	assert_bool(site.is_following(ChaseRules.DIGGER)).is_true()
	site.tick(0.2)
	assert_vector(site.soldiers[ChaseRules.HEAVY].global_position).is_equal(S.SOLDIER_SPOTS[2])
	assert_bool(site.soldiers[ChaseRules.HEAVY].dormant).is_true()
	# The Digger is lost: he walks home, healed.
	digger.health.damage(10.0)
	_p().global_position = digger.global_position + Vector2(500, 0)
	site.tick(DT)
	for i: int in 60 * 10:
		if digger.dormant:
			break
		digger.process_tick(DT)
	assert_bool(digger.dormant).is_true()
	assert_float(digger.global_position.distance_to(S.SOLDIER_SPOTS[0])).is_less(4.0)
	assert_float(digger.health.current).is_equal(digger.health.max_hp)
	assert_bool(S.is_delivered(_gs.data, ChaseRules.SHOOTER)).is_true()
	assert_int(_gs.data.counter(S.DELIVERED)).is_equal(1)


func test_a_hit_wakes_a_soldier_and_a_far_away_party_finds_him_at_his_post() -> void:
	await _start(S.FETCH_STAGE)
	var site: TollHouseSite = _site()
	site.auto_step = false
	site.tick(DT)
	var heavy: Enemy = site.soldiers[ChaseRules.HEAVY]
	assert_bool(heavy.dormant).is_true()
	_blow(heavy, 5.0)
	assert_bool(heavy.dormant).is_false()
	heavy.global_position += Vector2(80, 0)
	_p().global_position = heavy.global_position + Vector2(-Tuning.globals.sim_radius - 50.0, 0)
	site.tick(DT)
	assert_vector(heavy.global_position).is_equal(S.SOLDIER_SPOTS[2])
	assert_bool(heavy.dormant).is_true()


func test_the_diggers_mound_follows_and_bursts_only_when_the_hero_stops() -> void:
	await _start(S.FETCH_STAGE)
	var site: TollHouseSite = _site()
	site.auto_step = false
	site.tick(DT)
	var d: Digger = site.soldiers[ChaseRules.DIGGER] as Digger
	d.set_physics_process(false)
	_p().set_physics_process(false)
	_p().global_position = d.global_position + Vector2(30, 0)
	site.tick(DT)
	for i: int in 120:
		_p().global_position += Vector2(1.5, 0)
		site.tick(DT)
		d.process_tick(DT)
		assert_bool(d.burrow.state == BurrowCycle.State.BURROWED).is_true()
	assert_float(d.global_position.distance_to(_p().global_position)).is_less(150.0)
	var burst: bool = false
	for i: int in 180:
		site.tick(DT)
		d.process_tick(DT)
		burst = burst or d.burrow.state == BurrowCycle.State.SURFACED
	assert_bool(burst).is_true()


# --- the house can't be broken ---

func test_no_heros_hit_breaks_the_house_or_a_post_whatever_the_move() -> void:
	for scene: StringName in [WorldMap.CITADEL, HOUSE]:
		await _start(S.POSTS_STAGE, scene)
		var guard: VandalGuard
		var at: Vector2
		if scene == HOUSE:
			guard = _works().guard
			at = TollHouseWorks.POST_SPOTS[0] + Vector2(0, 34)
			_works().auto_step = false
		else:
			guard = _site().guard
			at = S.DOOR + Vector2(-90, TollHouseSite.GROUND.end.y + 11.0)  # up against its wall
		_p().set_physics_process(false)
		for n: Node in get_tree().get_nodes_in_group(Enemy.QUEST_ENEMY_GROUP):
			n.free()
		var stamps: Array[Vector2] = []
		guard.stamped.connect(func(where: Vector2) -> void: stamps.append(where))
		for hero: StringName in [&"brute", &"gunslinger", &"vampire"]:
			_p().change_party([hero])
			for skill: bool in [false, true]:
				_p().rest()
				_p().global_position = at
				await _ticks(60)  # the stamp's gap
				stamps.clear()
				# Press for a second (charging the skill), then let go. (After a
				# rest the button must be up once first.)
				for i: int in 100:
					var down: bool = i >= 5 and i < 65
					_p().step(DT, Vector2.ZERO, Vector2.UP, false, false,
						down and not skill, down and skill)
					await get_tree().physics_frame
				var what: String = "%s %s %s" % [scene, hero, "skill" if skill else "attack"]
				assert_array(stamps).override_failure_message(what).is_not_empty()
				assert_int(_gs.data.counter(S.POSTS_DOWN)).override_failure_message(what).is_equal(0)
				assert_bool(S.house_stands(_gs.data)).override_failure_message(what).is_true()


# --- the posts ---

func test_the_soldiers_really_break_their_posts_when_a_hero_baits_them() -> void:
	await _start(S.POSTS_STAGE, HOUSE)
	var works: TollHouseWorks = _works()
	await _ticks(2)
	for post: int in HousePosts.COUNT:
		assert_int(works.posts.current()).is_equal(post)
		await _ticks(2)
		for kind: int in ChaseRules.KIND_COUNT:
			assert_bool(works.soldiers[kind].dormant).is_equal(not works.posts.needs(kind))
		var spot: Vector2 = TollHouseWorks.POST_SPOTS[post]
		var fell: bool = await _until(func() -> bool:
			_keep_alive()
			# Close to the post, on the soldier's side; out of the Shooter's
			# line while he glows.
			var side := Vector2(0, 30)
			var gun: Shooter = works.soldiers[ChaseRules.SHOOTER] as Shooter
			if gun != null and not gun.dormant:
				side = (gun.global_position - spot).normalized() * 30.0
				if gun.brain.is_glowing() or _flying():
					side = side.orthogonal() * 2.0
			_p().global_position = spot + side
			return works.posts.fallen > post, 60 * 60)
		assert_bool(fell).override_failure_message("post %d never falls" % (post + 1)).is_true()
		assert_int(_on_disk().counter(S.POSTS_DOWN)).is_equal(post + 1)
	assert_int(_stage()).is_equal(S.RETURN_STAGE)


func _flying() -> bool:
	for n: Node in _router.current_region().get_children():
		if n is EnemyBullet:
			return true
	return false


func test_a_bullet_a_hero_stops_does_not_count_and_one_in_the_wood_does() -> void:
	await _start(S.POSTS_STAGE, HOUSE)
	S.record_posts(_gs.quests, HousePosts.new(1))
	await _go(HOUSE)
	var works: TollHouseWorks = _works()
	works.auto_step = false
	works.tick(DT)
	var gun: Shooter = works.soldiers[ChaseRules.SHOOTER] as Shooter
	gun.set_physics_process(false)
	_p().set_physics_process(false)
	var post: Vector2 = TollHouseWorks.POST_SPOTS[1]
	gun.global_position = post + Vector2(0, 150)
	for hero_in_the_way: bool in [true, false]:
		_p().global_position = post + (Vector2(0, 24) if hero_in_the_way else Vector2(-200, 0))
		await _ticks(2)
		var before: int = works.posts.hits
		gun.fire_at(post)
		assert_bool(await _until(func() -> bool: return not _flying(), 120)).is_true()
		assert_int(works.posts.hits).is_equal(before if hero_in_the_way else before + 1)
	# Even one he stops right against the wood.
	for stopped: bool in [true, false]:
		var before: int = works.posts.hits
		var bullet: EnemyBullet = gun.fire_at(post)
		bullet.global_position = post + Vector2(0, 20)
		if stopped:
			bullet.hit.emit(_p().get_node("Hurtbox") as Hurtbox)
		bullet.call(&"_finish")
		assert_bool(works.posts.hits == before and works.posts.fallen == 1).is_equal(stopped)


func test_only_the_right_attack_near_enough_counts() -> void:
	await _start(S.POSTS_STAGE, HOUSE)
	var works: TollHouseWorks = _works()
	works.auto_step = false
	var spot: Vector2 = TollHouseWorks.POST_SPOTS[0]
	assert_int(works.strike(ChaseRules.HEAVY, spot, 60.0, 0.0)).is_equal(HousePosts.Result.IGNORED)
	assert_int(works.strike(ChaseRules.SHOOTER, spot, 4.0, 0.0)).is_equal(HousePosts.Result.IGNORED)
	assert_int(works.strike(ChaseRules.DIGGER, spot + Vector2(200, 0), 20.0, 24.0)) \
		.is_equal(HousePosts.Result.IGNORED)
	assert_int(works.strike(ChaseRules.DIGGER, spot, 20.0, 24.0)).is_equal(HousePosts.Result.FELL)
	assert_int(_gs.data.counter(S.POSTS_DOWN)).is_equal(1)


func test_a_soldier_beaten_inside_is_replaced_through_a_door() -> void:
	await _start(S.POSTS_STAGE, HOUSE)
	var works: TollHouseWorks = _works()
	works.auto_step = false
	works.tick(DT)
	var first: Enemy = works.soldiers[ChaseRules.DIGGER]
	var heavy: Enemy = works.soldiers[ChaseRules.HEAVY]
	_blow(first)
	works.tick(Tuning.quest_minigames.house_respawn_time - 0.1)
	assert_object(works.soldiers[ChaseRules.DIGGER]).is_null()
	works.tick(0.2)
	var second: Enemy = works.soldiers[ChaseRules.DIGGER]
	assert_object(second).is_not_null()
	assert_array(TollHouseWorks.DOORS).contains([second.global_position])
	assert_object(works.soldiers[ChaseRules.HEAVY]).is_same(heavy)
	assert_int(_gs.wallet().coins).is_equal(0)


func test_leaving_and_quitting_keep_the_posts_that_fell() -> void:
	await _start(S.POSTS_STAGE, HOUSE)
	_works().strike(ChaseRules.DIGGER, TollHouseWorks.POST_SPOTS[0], 20.0, 0.0)
	_gs.save()
	assert_bool(_gs.continue_game()).is_true()
	_router.start_game()
	await _go(HOUSE)
	assert_int(_works().posts.current()).is_equal(1)
	var bodies: Node = _works().get_node("Posts")
	assert_bool((bodies.get_child(0) as CollisionShape2D).disabled).is_true()
	assert_bool((bodies.get_child(1) as CollisionShape2D).disabled).is_false()


func test_the_roof_comes_down_only_at_the_last_post_and_hurts_who_stays() -> void:
	await _start(S.POSTS_STAGE, HOUSE)
	var works: TollHouseWorks = _works()
	works.auto_step = false
	works.tick(DT)
	assert_array(works.debris).is_empty()
	works.posts = HousePosts.new(HousePosts.LAST)
	for e: Enemy in works.soldiers:
		e.set_physics_process(false)
	_p().set_physics_process(false)
	_p().global_position = Vector2(384, 380)
	works.tick(DT)
	assert_array(works.debris).has_size(1)
	var hp: float = _p().party.active_slot().health.current
	# The shadow alone does nothing; standing on it when it lands does.
	for i: int in 50:
		works.tick(DT)
		await get_tree().physics_frame
	assert_float(_p().party.active_slot().health.current).is_equal(hp)
	for i: int in 20:
		works.tick(DT)
		await get_tree().physics_frame
	assert_float(_p().party.active_slot().health.current).is_less(hp)


# --- the collapse and the door that is left ---

func _to_the_collapse() -> TollHouseWorks:
	await _start(S.POSTS_STAGE, HOUSE)
	S.record_posts(_gs.quests, HousePosts.new(HousePosts.LAST))
	await _go(HOUSE)
	var works: TollHouseWorks = _works()
	for kind: int in ChaseRules.KIND_COUNT:
		works.strike(kind, TollHouseWorks.POST_SPOTS[3], 20.0, 0.0)
	await _ticks(2)
	assert_bool(works.is_collapsing()).is_true()
	return works


func test_everybody_runs_and_whoever_stays_is_put_outside_unharmed_by_the_end() -> void:
	Tuning.quest_minigames.collapse_time = 2.0
	Tuning.quest_minigames.debris_damage = 0.0
	var works: TollHouseWorks = await _to_the_collapse()
	assert_str(works.last_stamp.text).is_equal(TollHouseWorks.RUN)
	for n: Node in get_tree().get_nodes_in_group(Enemy.QUEST_ENEMY_GROUP):
		assert_bool((n as Enemy).is_returning()).is_true()
	var hp: float = _p().party.active_slot().health.current
	var out: bool = await _until(func() -> bool:
		return _router.current_scene_id == WorldMap.CITADEL, 60 * 5)
	assert_bool(out).is_true()
	await _ticks(2)
	assert_float(_p().global_position.distance_to(S.DOOR)).is_less(100.0)
	assert_float(_p().party.active_slot().health.current).is_equal(hp)


func test_the_house_folds_once_wall_by_wall_and_its_door_stays_shut() -> void:
	await _to_the_collapse()
	await _go(WorldMap.CITADEL)
	var site: TollHouseSite = _site()
	site.auto_step = false
	assert_float(site.fold_time_left).is_greater(0.0)
	var seen: Array[int] = []
	for i: int in 200:
		if seen.is_empty() or seen[-1] != site.walls_up():
			seen.append(site.walls_up())
		site.tick(DT)
	assert_array(seen).is_equal([4, 3, 2, 1, 0])
	await _ticks(2)
	var door: RegionGate = _router.current_region().get_node("Doors/TollHouseDoor") as RegionGate
	assert_bool(door.monitoring).is_false()
	assert_bool(door.visible).is_false()
	for wall: CollisionShape2D in site.get_node("Front").get_children():
		assert_bool(wall.disabled).is_true()
	# Not again on the next visit.
	await _go(WorldMap.CITADEL)
	assert_int(_site().walls_up()).is_equal(0)


func test_the_painted_house_is_whole_then_folds_in_pieces_then_is_gone() -> void:
	await _start(S.FETCH_STAGE)
	var site: TollHouseSite = _site()
	assert_bool(site.house.visible and site.house.picture.is_shown()).is_true()
	assert_bool(site.pieces.visible).is_false()
	assert_vector(site.house.picture_rect().size).is_equal(Vector2(288, 352))
	# The whole picture and the unfolded pieces reach equally high.
	var top: float = site.house.picture_rect().position.y
	await _to_the_collapse()
	await _go(WorldMap.CITADEL)
	site = _site()
	site.auto_step = false
	site.fold_time_left = TollHouseSite.FOLD_TIME * TollHouseSite.WALLS
	site.tick(0.0)
	assert_bool(site.house.visible).is_false()
	assert_bool(site.pieces.visible).is_true()
	var roof: float = site.roof_piece.global_position.y
	assert_float(roof - ArtCatalog.frame_height(TollHouseSite.ROOF_ART) * 2.0).is_equal_approx(top, 2.0)
	for up: int in [3, 2, 1]:
		site.tick(TollHouseSite.FOLD_TIME)
		var shown: int = 0
		for piece: ActorSprite in site.wall_pieces:
			shown += 1 if piece.visible else 0
		assert_int(shown).is_equal(up)
		assert_int(site.walls_up()).is_equal(up)
		# The roof rides down.
		assert_float(site.roof_piece.global_position.y).is_equal_approx(roof + 64.0 * (4 - up), 0.1)
	site.tick(TollHouseSite.FOLD_TIME)
	assert_bool(site.pieces.visible).is_false()


func test_the_toll_house_is_see_through_and_hides_nobody_in_front() -> void:
	await _start(S.FETCH_STAGE)
	var site: TollHouseSite = _site()
	var region: Region = _router.current_region()
	var line: float = site.house.global_position.y
	for path: NodePath in [^"Agnes", ^"Signposts/SignDrawbridge", ^"Doors/TollHouseDoor"]:
		assert_float((region.get_node(path) as Node2D).global_position.y).is_greater(line)
	_p().global_position = site.house.global_position + Vector2(60, -200)
	site.house.update_fade()
	assert_float(site.house.picture.modulate.a).is_equal_approx(Tuning.art.behind_alpha, 0.001)
	_p().global_position = S.DOOR + Vector2(0, 60)
	site.house.update_fade()
	assert_float(site.house.picture.modulate.a).is_equal(1.0)


func test_the_bridge_keeper_works_without_his_toll_house() -> void:
	await _start(S.RETURN_STAGE)
	_gs.give_key_item(&"foreclosure_seal")
	await _talk(_router.current_region().get_node("BridgeKeeper") as Talkable)
	assert_bool(_gs.data.flag(Drawbridge.CITADEL_FLAG)).is_true()
	assert_bool(_gs.has_key_item(&"foreclosure_seal")).is_false()


# --- Agnes, from the offer to her shop ---

func test_agnes_gives_and_ends_the_quest_and_then_sells_the_campfire_levels() -> void:
	await _start(-1)
	assert_object(_site().soldiers[0]).is_null()
	await _talk(_router.current_region().get_node("Agnes") as Agnes)
	assert_int(_stage()).is_equal(S.FETCH_STAGE)
	await _ticks(2)
	assert_object(_site().soldiers[0]).is_not_null()
	# Nobody at camp sells anything yet.
	await _go(WorldMap.CAMP)
	var camp: CampResidents = _router.current_region().find_child("CampResidents", true, false)
	assert_object(camp.resident(&"agnes")).is_null()
	_gs.data.quests[S.QUEST] = {"stage": S.RETURN_STAGE, "done": false}
	await _go(WorldMap.CITADEL)
	var agnes: Agnes = _router.current_region().get_node("Agnes") as Agnes
	await _talk(agnes, 1)
	assert_bool(S.is_done(_gs.data)).is_true()
	assert_bool(_gs.data.flag(QuestRules.choice_flag(S.QUEST, S.DRAUGHT))).is_true()
	assert_int(_gs.wallet().cores).is_equal(0)
	await _ticks(2)
	assert_bool(agnes.visible).is_false()
	assert_bool(agnes.is_in_group(&"interactables")).is_false()
	# At camp: knock, and the shop opens once the talk has ended.
	await _go(WorldMap.CAMP)
	camp = _router.current_region().find_child("CampResidents", true, false)
	var door: AgnesDoor = (camp.resident(&"agnes") as AgnesResident).door
	assert_str(door.prompt_text()).is_equal("Knock")
	await _talk(door)
	var shop: CampShop = _p().modal as CampShop
	assert_object(shop).is_not_null()
	assert_bool(shop.choose()).is_false()
	assert_int(_gs.data.campfire_level).is_equal(1)
	_gs.add_coins(125)
	assert_str(shop.rows()[0]).contains("Campfire level 2: Banked Embers  [40 Brass]  available")
	assert_str(shop.rows()[0]).contains("25%")
	assert_bool(shop.choose()).is_true()
	assert_int(_gs.wallet().coins).is_equal(85)
	assert_int(_on_disk().campfire_level).is_equal(2)
	assert_str(shop.rows()[0]).contains("Campfire level 3: Something Warm  [80 Brass]")
	assert_bool(shop.choose()).is_true()
	assert_int(_gs.wallet().coins).is_equal(5)
	assert_int(_on_disk().campfire_level).is_equal(3)
	assert_str(shop.rows()[0]).contains("owned")
	assert_bool(shop.choose()).is_false()
	shop.close()


func test_two_players_share_the_chase() -> void:
	await _start(S.FETCH_STAGE, WorldMap.CITADEL, 2)
	var site: TollHouseSite = _site()
	site.auto_step = false
	site.tick(DT)
	var heavy: Enemy = site.soldiers[ChaseRules.HEAVY]
	heavy.set_physics_process(false)
	_p(1).global_position = heavy.global_position + Vector2(-900, 0)
	_p(2).global_position = heavy.global_position + Vector2(100, 0)
	site.tick(DT)
	site.tick(DT)
	assert_bool(site.is_following(ChaseRules.HEAVY)).is_true()
