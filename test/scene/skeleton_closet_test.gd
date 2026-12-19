extends GdUnitTestSuite
## Slice 4 chunk 14 (plan sections 4.1, 4.5, 4.8 quest 9, chunk 14 tests):
## *The Skeleton in the Closet* in small hand-built regions, so no test
## depends on the Citadel's layout (the slow suite loads the real scenes).
## Covered: the Gala (Mortimer, his wardrobe, the footmen, the music stand,
## the pieces) only at night; locked without the Necromancer (his "not
## now"), the stand-in opens it; the offer starts it; the three routes:
## the **Makeover** (the three pieces, each with its stamp, the wig toppling
## its footman; a talk with all three dresses him, he follows his leg,
## waits while everyone is far, and the footman finds him on the list), the
## **Delivery** only with the Brute active (60% speed, no dash or attack,
## the footmen bounce off, the door takes it; put down, swapped off, wiped),
## and the **Dance** stand-in (Necromancers only; misses pop bones; 8 hits
## take him in); all three end the same at the ballroom's reunion (the
## dinner bell, no Core); scenes loaded mid-quest place him from the save.
##
## Every test uses its own GameState on a temporary save directory. The
## nodes' own processing is off; the test drives the ticks.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const DT: float = 1.0 / 60.0
const O := QuestStageDef.Objective
## The test layout (a 30 x 16 tile region).
const HOME: Vector2 = Vector2(200, 250)
const DOOR: Vector2 = Vector2(700, 250)
const LEG: Array[Vector2] = [Vector2(200, 250), Vector2(400, 300), Vector2(600, 320)]
const FOOTMEN: Array[Vector2] = [Vector2(652, 280), Vector2(748, 280)]
const WALTZ: Vector2 = Vector2(264, 214)
const PIECES: Array[Vector2] = [Vector2(652, 280), Vector2(820, 230), Vector2(360, 180)]
const FAR: Vector2 = Vector2(900, 470)

var _dir: String
var _gs: Node
var _region: Region
var _m: MortimerWardrobe
var _set: GalaSet
var _waltz: GalaWaltz
var _props: Array[GalaProp] = []


func before_test() -> void:
	_dir = create_temp_dir("skeleton_closet_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	_gs.new_game()
	_gs.data.time_phase = DayPhase.NIGHT


func after_test() -> void:
	SaveStoreTestHelper.remove_tree(_dir)
	Tuning.load_all()


# --- helpers ---


func _night_only(node: Node) -> void:
	var po := PhaseOnly.new()
	po.name = "PhaseOnly"
	po.when = DayPhase.Show.NIGHT
	node.add_child(po)


## A 30 x 16 tile region with the Gala: Mortimer's wardrobe, the set, the
## music stand and the three pieces, each night-only as the generator
## places them. Everything's own processing is off.
func _build() -> Region:
	var r := Region.new()
	r.name = "Region"
	r.region_id = &"citadel"
	r.cols = 30
	r.rows = 16
	r.game_state = _gs
	var ground := TileMapLayer.new()
	ground.name = "Ground"
	r.add_child(ground)
	_m = MortimerWardrobe.new()
	_m.name = "MortimerWardrobe"
	_m.position = HOME
	_m.door_at = DOOR
	_m.list_footman_at = FOOTMEN[1]
	_m.leg_path = PackedVector2Array(LEG)
	_m.auto_step = false
	_night_only(_m)
	r.add_child(_m)
	_set = GalaSet.new()
	_set.name = "GalaSet"
	_set.footmen = FOOTMEN.duplicate()
	_set.auto_step = false
	_night_only(_set)
	r.add_child(_set)
	_waltz = GalaWaltz.new()
	_waltz.name = "GalaWaltz"
	_waltz.position = WALTZ
	_waltz.auto_step = false
	_night_only(_waltz)
	r.add_child(_waltz)
	_props = []
	for i: int in 3:
		var p := GalaProp.new()
		p.name = "GalaProp%d" % i
		p.kind = i as GalaProp.Kind
		p.position = PIECES[i]
		_night_only(p)
		r.add_child(p)
		_props.append(p)
	add_child(r)
	auto_free(r)
	_region = r
	for p: Player in r.players():
		p.position = FAR
		p.set_physics_process(false)
	_m.set_physics_process(false)
	_set.set_physics_process(false)
	_waltz.set_physics_process(false)
	return r


func _p() -> Player:
	return _region.player(1)


func _rules() -> QuestRules:
	return _gs.quests as QuestRules


func _stage() -> int:
	return _rules().state.stage(SkeletonCloset.QUEST)


func _standin() -> void:
	_gs.data.set_flag(QuestGate.standin_flag(&"necromancer"), true)


## The quest at stage index [param n] (3 done), straight in the save.
func _at(n: int) -> void:
	_standin()
	_gs.data.quests[SkeletonCloset.QUEST] = {"stage": n, "done": n >= SkeletonCloset.STAGE_COUNT}


func _outfit() -> void:
	for item: StringName in SkeletonCloset.OUTFIT:
		_gs.data.key_items.append(item)


## F1 Pretend active (session only).
func _pretend(hero: StringName) -> void:
	_gs.pretend_hero = hero
	_gs.quests.gate.pretend_hero = hero


## A talk with Mortimer ends, as the dialogue box would end it.
func _talk_ends() -> void:
	_m.call(&"_on_finished", _p())


func _tick(seconds: float) -> void:
	var n: int = roundi(seconds / DT)
	for i: int in n:
		_m.tick(DT)
		_set.tick(DT)
		_waltz.tick(DT)


## [param p] walks with [param dir] for [param ticks] ticks; Mortimer and the
## set follow each tick.
func _walk(p: Player, dir: Vector2, ticks: int) -> void:
	for i: int in ticks:
		p.step(DT, dir, Vector2.ZERO, false)
		_m.tick(DT)
		_set.tick(DT)


# --- the Gala at night ---


func test_the_gala_is_out_only_at_night() -> void:
	_gs.data.time_phase = DayPhase.DAY
	_build()
	await get_tree().process_frame
	for n: Node2D in [_m, _set, _waltz, _props[0], _props[1], _props[2]] as Array[Node2D]:
		assert_bool(n.visible).override_failure_message(n.name).is_false()
	_region.set_phase(DayPhase.NIGHT)
	await get_tree().process_frame
	for n: Node2D in [_m, _set, _waltz] as Array[Node2D]:
		assert_bool(n.visible).override_failure_message(n.name).is_true()


func test_before_the_necromancer_he_says_not_yet_the_stand_in_opens_it() -> void:
	_build()
	var ctx := DialogueContext.for_player(_p(), _gs.data)
	_gs.wire_dialogue(ctx)
	assert_str(_m.title_for(ctx)).is_equal("mortimer_waiting")
	_talk_ends()
	assert_int(_stage()).is_equal(-1)
	_standin()
	assert_str(_m.title_for(ctx)).is_equal("mortimer")
	# By day the quest cannot start (he is not out then anyway).
	_gs.data.time_phase = DayPhase.DAY
	assert_str(_m.title_for(ctx)).is_equal("mortimer_waiting")
	_gs.data.time_phase = DayPhase.NIGHT
	_talk_ends()
	assert_int(_stage()).is_equal(SkeletonCloset.GALA_STAGE)
	# The offer talk does not dress him or set him off.
	_tick(1.0)
	assert_bool(_m.in_wardrobe()).is_true()


# --- the Makeover ---


func test_the_pieces_stamp_their_names_and_the_wig_topples_its_footman() -> void:
	_build()
	for p: GalaProp in _props:
		assert_bool(p.is_showing()).is_false()
	_at(SkeletonCloset.GALA_STAGE)
	var names: Array[String] = ["POWDERED WIG", "VELVET MASK", "LACE CRAVAT"]
	for i: int in 3:
		assert_bool(_props[i].is_showing()).is_true()
		assert_int(_props[i].interact(_p())).is_equal(PropRules.Pick.TAKEN)
		assert_str(_props[i].last_stamp.text).is_equal(names[i])
		assert_bool(_gs.data.key_items.has(GalaProp.ITEMS[i])).is_true()
		assert_bool(_props[i].is_showing()).is_false()
		if i == 0:
			_set.tick(DT)
			assert_float(_set.topple_left).is_greater(0.0)
	assert_bool(SkeletonCloset.has_outfit(_gs.data)).is_true()


func test_dressed_he_follows_to_the_door_waits_and_the_footman_finds_him() -> void:
	_build()
	_at(SkeletonCloset.GALA_STAGE)
	_outfit()
	_p().global_position = HOME + Vector2(40, 0)
	_talk_ends()
	assert_bool(_gs.data.flag(SkeletonCloset.DRESSED)).is_true()
	assert_bool(_m.is_walking()).is_true()
	assert_bool(_m.is_in_group(&"interactables")).is_false()
	# 120 px/s: one second along the first segment.
	_m.tick(1.0)
	assert_float(_m.global_position.distance_to(HOME)).is_equal_approx(120.0, 0.01)
	# Everyone farther than 400 px: he waits.
	_p().global_position = _m.global_position + Vector2(0, 401)
	var at: Vector2 = _m.global_position
	_tick(1.0)
	assert_vector(_m.global_position).is_equal(at)
	_p().global_position = _m.global_position + Vector2(0, 100)
	_tick(4.0)
	assert_bool(_m.is_walking()).is_false()
	assert_vector(_m.global_position).is_equal(LEG[2])
	assert_str(_m.footman_bubble.text).is_equal(MortimerWardrobe.NAME_LINE)
	_tick(1.6)
	assert_str(_m.bubble.text).is_equal(MortimerWardrobe.MORTIMER_LINE)
	_tick(1.5)
	assert_str(_m.footman_bubble.text).is_equal(MortimerWardrobe.LIST_LINE)
	assert_int(_stage()).is_equal(SkeletonCloset.GALA_STAGE)
	_tick(3.0)
	assert_int(_stage()).is_equal(SkeletonCloset.REUNION_STAGE)
	assert_str(String(SkeletonCloset.route(_gs.data))).is_equal("makeover")
	assert_bool(_m.is_gone()).is_true()
	for item: StringName in SkeletonCloset.OUTFIT:
		assert_bool(_gs.data.key_items.has(item)).is_false()


func test_without_all_three_a_talk_does_not_dress_him() -> void:
	_build()
	_at(SkeletonCloset.GALA_STAGE)
	_gs.data.key_items.append(SkeletonCloset.WIG)
	_gs.data.key_items.append(SkeletonCloset.MASK)
	_talk_ends()
	assert_bool(_gs.data.flag(SkeletonCloset.DRESSED)).is_false()
	assert_bool(_m.in_wardrobe()).is_true()


# --- the Delivery ---


func test_only_the_brute_picks_the_wardrobe_up() -> void:
	_build()
	_p().global_position = HOME + Vector2(20, 0)
	assert_bool(_m.wants_carry(_p())).is_false()
	_at(SkeletonCloset.GALA_STAGE)
	assert_str(String(_p().active_hero_id())).is_equal("brute")
	assert_bool(_m.wants_carry(_p())).is_true()
	assert_str(_m.prompt_text()).is_equal(MortimerWardrobe.PICK_UP)
	_p().change_party([&"gunslinger", &"brute"])
	assert_bool(_m.wants_carry(_p())).is_false()
	assert_bool(_m.pick_up(_p())).is_false()
	assert_str(_m.prompt_text()).is_equal(Talkable.PROMPT)
	# F1 Pretend active does not lift a wardrobe.
	_pretend(&"necromancer")
	_p().change_party([&"brute", &"gunslinger"])
	assert_bool(_m.wants_carry(_p())).is_true()
	assert_object(_m.interact(_p())).is_null()
	assert_bool(_m.is_carried()).is_true()
	assert_object(_p().carrying).is_same(_m)


func test_carrying_is_60_percent_speed_with_no_dash_or_attack() -> void:
	_build()
	_at(SkeletonCloset.GALA_STAGE)
	var p: Player = _p()
	p.global_position = Vector2(300, 400)
	var speed: float = p.active_stats().move_speed
	p.step(DT, Vector2.RIGHT, Vector2.ZERO, false)
	var free_step: float = p.velocity.length()
	assert_float(free_step).is_equal_approx(speed, 0.5)
	p.global_position = HOME + Vector2(10, 0)
	_m.pick_up(p)
	p.step(DT, Vector2.RIGHT, Vector2.ZERO, false)
	assert_float(p.velocity.length()).is_equal_approx(speed * 0.6, 0.5)
	p.step(DT, Vector2.RIGHT, Vector2.ZERO, true)
	assert_bool(p.party.active_slot().dash.is_dashing()).is_false()
	# The wardrobe rides along.
	_m.tick(DT)
	assert_vector(_m.global_position).is_equal(p.global_position + MortimerWardrobe.CARRY_OFFSET)
	# The tuning is live.
	Tuning.quest_minigames.carry_speed_mult = 0.5
	_m.tick(DT)
	p.step(DT, Vector2.RIGHT, Vector2.ZERO, false)
	assert_float(p.velocity.length()).is_equal_approx(speed * 0.5, 0.5)


func test_the_footmen_bounce_off_and_the_door_takes_the_wardrobe() -> void:
	_build()
	_at(SkeletonCloset.GALA_STAGE)
	var p: Player = _p()
	p.global_position = HOME + Vector2(10, 0)
	assert_bool(_m.pick_up(p)).is_true()
	# Straight at the first footman, then on to the door.
	p.global_position = FOOTMEN[0] + Vector2(-90, -24)
	_walk(p, Vector2.RIGHT, 60)
	assert_int(_set.bounces).is_greater_equal(1)
	assert_bool(_set.is_bouncing(0)).is_true()
	assert_str(_set.last_stamp.text).is_equal(GalaSet.BOUNCE_TEXT)
	# Bouncing never stops it: on to the door.
	p.global_position = DOOR + Vector2(-SkeletonCloset.DOOR_REACH - 20, 6)
	_walk(p, Vector2.RIGHT, 30)
	assert_int(_stage()).is_equal(SkeletonCloset.REUNION_STAGE)
	assert_str(String(SkeletonCloset.route(_gs.data))).is_equal("delivery")
	assert_str(_m.bubble.text).is_equal(MortimerWardrobe.TA_DA_LINE)
	assert_object(p.carrying).is_null()
	assert_float(p.carry_mult).is_equal(1.0)
	_tick(2.0)
	assert_bool(_m.is_gone()).is_true()


func test_put_down_swapping_off_the_brute_and_a_wipe() -> void:
	_build()
	_at(SkeletonCloset.GALA_STAGE)
	var p: Player = _p()
	p.global_position = HOME + Vector2(10, 0)
	_m.pick_up(p)
	p.global_position = Vector2(400, 400)
	_m.tick(DT)
	assert_str(_m.prompt_text()).is_equal(MortimerWardrobe.PUT_DOWN)
	# Interact puts it down where it is; nobody else can.
	_m.interact(p)
	assert_bool(_m.in_wardrobe()).is_true()
	assert_vector(_m.wardrobe_at).is_equal(Vector2(400, 400) + MortimerWardrobe.CARRY_OFFSET)
	assert_object(p.carrying).is_null()
	# Swapping off the Brute puts it down.
	_m.pick_up(p)
	p.step(DT, Vector2.ZERO, Vector2.ZERO, false, true)
	assert_str(String(p.active_hero_id())).is_equal("gunslinger")
	_m.tick(DT)
	assert_bool(_m.in_wardrobe()).is_true()
	assert_object(p.carrying).is_null()
	# A wipe puts it back by the gate.
	p.change_party([&"brute", &"gunslinger"])
	_m.pick_up(p)
	_m.call(&"_on_carrier_wiped")
	assert_bool(_m.in_wardrobe()).is_true()
	assert_vector(_m.global_position).is_equal(HOME)
	assert_vector(_m.wardrobe_at).is_equal(HOME)
	assert_int(_stage()).is_equal(SkeletonCloset.GALA_STAGE)


# --- the Dance (stand-in) ---


func test_the_waltz_is_for_the_necromancer_only() -> void:
	_build()
	_p().global_position = WALTZ + Vector2(10, 0)
	assert_bool(_waltz.can_start()).is_false()
	_at(SkeletonCloset.GALA_STAGE)
	assert_bool(_waltz.can_start()).is_true()
	assert_bool(_waltz.interact(_p())).is_false()
	assert_str(_waltz.last_stamp.text).is_equal(GalaWaltz.REFUSED_TEXT)
	assert_bool(_m.is_dancing()).is_false()
	_pretend(&"necromancer")
	assert_bool(_waltz.interact(_p())).is_true()
	assert_bool(_waltz.is_dancing()).is_true()
	assert_bool(_m.is_dancing()).is_true()
	assert_bool(_m.is_in_group(&"interactables")).is_false()


func test_misses_pop_bones_and_eight_hits_waltz_him_in() -> void:
	_build()
	_at(SkeletonCloset.GALA_STAGE)
	_pretend(&"necromancer")
	_waltz.interact(_p())
	# Off the beat: a bone; a beat let pass: another.
	_tick(0.2)
	assert_int(_waltz.step()).is_equal(WaltzBeat.Press.MISS)
	assert_int(_m.bones_popped).is_equal(1)
	assert_str(_m.last_stamp.text).is_equal(MortimerWardrobe.POP_TEXT)
	_tick(1.0)
	assert_int(_m.bones_popped).is_equal(2)
	# Eight on the beat.
	var hits: int = 0
	for i: int in 600:
		if _waltz.beat != null and _waltz.beat.in_window():
			_waltz.interact(_p())
			hits += 1
			if not _waltz.is_dancing():
				break
		_tick(DT)
	assert_int(hits).is_equal(8)
	assert_int(_stage()).is_equal(SkeletonCloset.REUNION_STAGE)
	assert_str(String(SkeletonCloset.route(_gs.data))).is_equal("dance")
	assert_str(_m.bubble.text).is_equal(MortimerWardrobe.DANCE_DONE_LINE)
	_tick(2.0)
	assert_bool(_m.is_gone()).is_true()


func test_the_waltz_does_not_start_once_he_is_dressed() -> void:
	_build()
	_at(SkeletonCloset.GALA_STAGE)
	_outfit()
	_gs.data.set_flag(SkeletonCloset.DRESSED, true)
	_pretend(&"necromancer")
	assert_bool(_waltz.can_start()).is_false()
	assert_bool(_waltz.interact(_p())).is_false()


# --- loading mid-quest ---


func test_a_scene_loaded_with_him_dressed_starts_his_walk_from_the_gate() -> void:
	_at(SkeletonCloset.GALA_STAGE)
	_outfit()
	_gs.data.set_flag(SkeletonCloset.DRESSED, true)
	_build()
	assert_bool(_m.is_walking()).is_true()
	assert_vector(_m.global_position).is_equal(HOME)


func test_a_scene_loaded_once_he_is_in_has_no_wardrobe() -> void:
	for n: int in [SkeletonCloset.REUNION_STAGE, SkeletonCloset.STAGE_COUNT]:
		_at(n)
		_build()
		assert_bool(_m.is_gone()).override_failure_message(str(n)).is_true()
		assert_bool(_m.visible).is_false()
		assert_bool(_m.is_in_group(&"interactables")).is_false()
		_region.queue_free()
		await get_tree().process_frame


# --- the reunion ---


## The ballroom: Mortimer, Lord Pompington and the Duchess.
func _ballroom() -> GalaMortimer:
	var r := Region.new()
	r.name = "Ballroom"
	r.region_id = &"pompington_manor"
	r.cols = 16
	r.rows = 10
	r.game_state = _gs
	var ground := TileMapLayer.new()
	ground.name = "Ground"
	r.add_child(ground)
	var gm := GalaMortimer.new()
	gm.name = "GalaMortimer"
	gm.position = Vector2(256, 110)
	r.add_child(gm)
	for k: int in 2:
		var g := GalaGuest.new()
		g.name = "Guest%d" % k
		g.kind = k as GalaGuest.Kind
		g.position = Vector2(120 + 272 * k, 130)
		r.add_child(g)
	add_child(r)
	auto_free(r)
	_region = r
	gm.set_physics_process(false)
	return gm


func test_every_route_ends_the_same_at_the_reunion() -> void:
	for route: StringName in SkeletonCloset.ROUTES:
		_at(SkeletonCloset.GALA_STAGE)
		var gm: GalaMortimer = _ballroom()
		assert_bool(gm.is_present()).is_false()
		assert_bool(gm.is_in_group(&"interactables")).is_false()
		var cores: int = _gs.data.wallet.cores
		assert_bool(SkeletonCloset.arrive(_rules(), route)).is_true()
		gm.refresh()
		assert_bool(gm.is_present()).is_true()
		assert_bool(gm.is_in_group(&"interactables")).is_true()
		gm.call(&"_on_finished", _region.player(1))
		assert_bool(SkeletonCloset.is_done(_gs.data)).override_failure_message(String(route)).is_true()
		assert_bool(_gs.data.key_items.has(SkeletonCloset.DINNER_BELL)).is_true()
		assert_int(_gs.data.wallet.cores).is_equal(cores)
		# He stays for the visit.
		assert_bool(gm.is_present()).is_true()
		_region.queue_free()
		await get_tree().process_frame
		_gs.data.quests.erase(SkeletonCloset.QUEST)
		_gs.data.key_items.clear()
		for r: StringName in SkeletonCloset.ROUTES:
			_gs.data.flags.erase(SkeletonCloset.route_flag(r))
		_gs.data.flags.erase(SkeletonCloset.AT_GALA)


func test_a_ballroom_loaded_with_the_quest_done_has_no_mortimer() -> void:
	_at(SkeletonCloset.STAGE_COUNT)
	var gm: GalaMortimer = _ballroom()
	assert_bool(gm.is_present()).is_false()
	assert_bool(gm.visible).is_false()
	assert_object(gm.interact(_region.player(1))).is_null()
