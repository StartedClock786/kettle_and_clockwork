extends GdUnitTestSuite
## Slice 4 chunk 4 (plan section 4.3): camp's residents and gags in the real
## Camp Hub. Each appears exactly when its conditions and phase hold, without
## a scene reload; each does its one thing (a line once per visit, Ivy's
## stamp, the #34 hero's number, Florian's corrections and shut stall,
## AME-1's walk, Horace's DING, the bell hammer's BONG, the Refund at the
## notice post).

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	_dir = create_temp_dir("camp_residents_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	_host = auto_free(Node2D.new())
	add_child(_host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, _host)
	add_child(_router)
	HoraceResident.seen_poops = -1


func after_test() -> void:
	Tuning.load_all()
	HoraceResident.seen_poops = -1
	SaveStoreTestHelper.remove_tree(_dir)


func _camp(players: int = 1) -> Region:
	_gs.player_count = players
	_gs.new_game()
	return _router.start_game()


func _region() -> Region:
	return _router.current_region()


func _spawner() -> CampResidents:
	return _region().get_node("CampResidents") as CampResidents


func _done(quest: StringName) -> void:
	_gs.data.quests[quest] = {"stage": 9, "done": true}


func _satisfy(id: StringName) -> void:
	var def: CampResidentDef = Tuning.camp_residents.get_def(id)
	for q: StringName in def.requires_quests_done:
		_done(q)
	for f: StringName in def.requires_flags:
		_gs.data.set_flag(f, true)


func _p1() -> Player:
	return _region().player(1)


func _shown(id: StringName) -> bool:
	var node: Node2D = _spawner().resident(id)
	if node == null:
		return false
	var cr: CampResident = node as CampResident
	return cr.present if cr != null else node.visible


func _step(node: Node, seconds: float, tick: float = 1.0 / 60.0) -> void:
	var t: float = 0.0
	while t < seconds:
		node.call(&"step", tick)
		t += tick


# --- who is at camp ---

func test_camp_has_the_spawner_and_the_notice_post_and_nobody_on_a_new_game() -> void:
	_camp()
	assert_object(_spawner()).is_not_null()
	assert_object(_region().get_node_or_null("NoticePost")).is_instanceof(NoticePost)
	for id: StringName in Tuning.camp_residents.ids():
		assert_object(_spawner().resident(id)).override_failure_message(String(id)).is_null()


func test_each_resident_appears_exactly_when_its_condition_and_phase_hold() -> void:
	for id: StringName in Tuning.camp_residents.ids():
		_camp()
		var def: CampResidentDef = Tuning.camp_residents.get_def(id)
		_spawner().refresh()
		assert_bool(_shown(id)).override_failure_message("%s before" % id).is_false()
		_satisfy(id)
		_spawner().refresh()
		assert_object(_spawner().resident(id)).override_failure_message(String(id)).is_not_null()
		var keeps_day: bool = def.phase != CampResidentDef.Phase.NIGHT
		assert_bool(_shown(id)).override_failure_message("%s by day" % id).is_equal(keeps_day)
		# The phase changes at a rest (no scene reload).
		_gs.set_phase(DayPhase.NIGHT)
		var keeps_night: bool = def.phase != CampResidentDef.Phase.DAY
		assert_bool(_shown(id)).override_failure_message("%s by night" % id).is_equal(keeps_night)
		# Nobody else came with it.
		for other: StringName in Tuning.camp_residents.ids():
			if other != id:
				assert_object(_spawner().resident(other)) \
						.override_failure_message("%s came with %s" % [other, id]).is_null()


func test_residents_are_there_when_camp_loads_after_their_quest() -> void:
	_camp()
	_done(&"quest_collateral")
	_done(&"quest_over_quota")
	_gs.save()
	assert_bool(_gs.continue_game()).is_true()
	_router.start_game()
	assert_bool(_shown(&"ivy")).is_true()
	assert_bool(_shown(&"horace")).is_true()
	assert_bool(_shown(&"mortimer")).is_false()


func test_a_resident_leaves_when_its_condition_stops_holding() -> void:
	_camp()
	_satisfy(&"ivy")
	_spawner().refresh()
	var ivy: Node2D = _spawner().resident(&"ivy")
	assert_object(ivy).is_not_null()
	_gs.data.quests.erase(&"quest_collateral")
	_spawner().refresh()
	assert_object(_spawner().resident(&"ivy")).is_null()
	assert_bool(ivy.is_queued_for_deletion()).is_true()


func test_a_hidden_resident_says_nothing() -> void:
	_camp()
	_satisfy(&"mortimer")
	_spawner().refresh()
	var mort: CampResident = _spawner().resident(&"mortimer") as CampResident
	mort.auto_step = false
	_p1().global_position = mort.global_position
	_step(mort, 0.5)
	assert_bool(mort.line_done).is_false()
	assert_bool(mort.visible).is_false()


# --- what each does ---

func test_a_resident_line_is_said_once_per_visit_when_a_player_comes_close() -> void:
	for id: StringName in [&"ivy", &"mortimer", &"gus_lantern"]:
		_camp()
		_satisfy(id)
		_gs.set_phase(DayPhase.NIGHT if id != &"ivy" else DayPhase.DAY)
		_spawner().refresh()
		var r: CampResident = _spawner().resident(id) as CampResident
		r.auto_step = false
		var said: Array[String] = []
		r.line_said.connect(func(t: String) -> void: said.append(t))
		_p1().global_position = r.global_position + Vector2(r.line_radius + 50, 0)
		_step(r, 0.5)
		assert_array(said).override_failure_message(String(id)).is_empty()
		_p1().global_position = r.global_position + Vector2(20, 0)
		_step(r, 0.5)
		_p1().global_position = r.global_position + Vector2(r.line_radius + 50, 0)
		_step(r, 0.5)
		_p1().global_position = r.global_position + Vector2(20, 0)
		_step(r, 0.5)
		assert_array(said).override_failure_message(String(id)).is_equal([r.line])
		assert_str(r.bubble.text).is_equal(r.line)
	# The lines the plan gives.
	assert_str(auto_free(MortimerResident.new()).line).is_equal("Finally, someone answers the bell.")
	assert_str(auto_free(GusLanternResident.new()).line).is_equal("Still my pistol, though.")
	assert_str(auto_free(IvyResident.new()).line).is_equal("Owed: nothing.")


func test_ivy_stamps_a_close_heros_boots_now_and_then() -> void:
	_camp()
	_satisfy(&"ivy")
	_spawner().refresh()
	var ivy: IvyResident = _spawner().resident(&"ivy") as IvyResident
	ivy.auto_step = false
	_p1().global_position = ivy.global_position + Vector2(30, 0)
	_step(ivy, ivy.stamp_interval - 0.5)
	assert_object(ivy.last_stamp).is_null()
	_step(ivy, 1.0)
	assert_object(ivy.last_stamp).is_not_null()
	assert_str(ivy.last_stamp.text).is_equal(IvyResident.STAMP_TEXT)
	assert_float(ivy.last_stamp.global_position.distance_to(_p1().global_position)).is_less(20.0)
	# Nobody close: no stamps.
	var first: WorldStamp = ivy.last_stamp
	_p1().global_position = ivy.global_position + Vector2(600, 0)
	_step(ivy, ivy.stamp_interval * 2.0)
	assert_object(ivy.last_stamp).is_same(first)


func test_the_34_hero_says_the_real_number_once_per_visit_only_when_active() -> void:
	_camp()
	_satisfy(&"hero_34")
	var r: RegionState = _gs.data.region(&"citadel")
	r.tobin_kill = 37
	r.tobin_hero = &"gunslinger"
	_spawner().refresh()
	var h: Hero34Resident = _spawner().resident(&"hero_34") as Hero34Resident
	h.auto_step = false
	var p: Player = _p1()
	p.global_position = h.global_position + Vector2(40, 0)
	# The Brute is active: nothing.
	assert_str(String(p.active_hero_id())).is_equal("brute")
	_step(h, 0.5)
	assert_bool(h.said).is_false()
	# The Gunslinger far from the fire: nothing.
	p.set_lineup([&"brute", &"gunslinger"] as Array[StringName],
		[&"gunslinger", &"brute"] as Array[StringName])
	p.global_position = h.global_position + Vector2(400, 0)
	_step(h, 0.5)
	assert_bool(h.said).is_false()
	p.global_position = h.global_position + Vector2(40, 0)
	_step(h, 0.5)
	assert_bool(h.said).is_true()
	assert_object(h.said_by).is_same(p)
	assert_str(p.speech_bubble.text).is_equal("...Thirty-seven.")
	# Once per visit.
	p.speech_bubble.clear()
	_step(h, 2.0)
	assert_bool(p.speech_bubble.is_showing()).is_false()
	# A new visit says it again.
	_router.go_to(WorldMap.CAMP, &"camp_fire")
	var h2: Hero34Resident = _spawner().resident(&"hero_34") as Hero34Resident
	assert_bool(h2.said).is_false()


func test_florian_corrects_each_hero_once_per_visit_and_his_stall_stays_shut() -> void:
	_camp()
	_satisfy(&"florian")
	_spawner().refresh()
	var f: FlorianResident = _spawner().resident(&"florian") as FlorianResident
	f.auto_step = false
	var said: Array[String] = []
	f.line_said.connect(func(t: String) -> void: said.append(t))
	var p: Player = _p1()
	p.global_position = f.global_position + Vector2(30, 0)
	_step(f, 1.0)
	p.set_lineup([&"brute", &"gunslinger"] as Array[StringName],
		[&"gunslinger", &"brute"] as Array[StringName])
	_step(f, 1.0)
	p.set_lineup([&"brute", &"gunslinger"] as Array[StringName],
		[&"brute", &"gunslinger"] as Array[StringName])
	_step(f, 1.0)
	assert_array(said).is_equal([FlorianResident.correction_for(&"brute"),
		FlorianResident.correction_for(&"gunslinger")])
	assert_str(FlorianResident.correction_for(&"vampire")).is_not_equal(
		FlorianResident.correction_for(&"brute"))
	assert_bool(f.stall_closed()).is_true()
	assert_str(FlorianResident.STALL_SIGN).is_equal("Closed until the Duelist arrives")
	# At night Florian goes; the piste and the shut stall stay.
	_gs.set_phase(DayPhase.NIGHT)
	assert_bool(f.present).is_false()
	assert_bool(f.visible).is_true()
	said.clear()
	p.set_lineup([&"brute", &"vampire"] as Array[StringName],
		[&"vampire", &"brute"] as Array[StringName])
	_step(f, 1.0)
	assert_array(said).is_empty()
	# Nothing to buy: the stall is not an interactable.
	for node: Node in get_tree().get_nodes_in_group(&"interactables"):
		assert_bool(f.is_ancestor_of(node)).is_false()


func test_ame1_follows_the_box_across_camp_once_then_is_gone() -> void:
	_camp()
	_satisfy(&"ame1_intern")
	_spawner().refresh()
	var a: AmeInternResident = _spawner().resident(&"ame1_intern") as AmeInternResident
	a.auto_step = false
	assert_bool(a.gone).is_false()
	_step(a, 2.0)
	assert_float(a.ame_pos().x).is_less(a.box_pos.x)
	var distance: float = a.from_offset.distance_to(a.to_offset)
	_step(a, distance / a.walk_speed + 1.0)
	assert_bool(a.gone).is_true()
	var at: Vector2 = a.box_pos
	_step(a, 5.0)
	assert_vector(a.box_pos).is_equal(at)


func test_horace_dings_whenever_a_poop_drops() -> void:
	_camp()
	_satisfy(&"horace")
	_gs.data.poops_dropped = 3
	_spawner().refresh()
	var h: HoraceResident = _spawner().resident(&"horace") as HoraceResident
	h.auto_step = false
	_step(h, 0.5)
	assert_int(h.dings).is_equal(0)
	_gs.data.poops_dropped = 4
	_step(h, 0.1)
	assert_int(h.dings).is_equal(1)
	assert_bool(h.is_smiling()).is_true()
	_step(h, HoraceResident.SMILE_TIME + 0.1)
	assert_bool(h.is_smiling()).is_false()
	assert_int(h.dings).is_equal(1)
	# A poop dropped while away: one DING on the next visit.
	_gs.data.poops_dropped = 6
	_router.go_to(WorldMap.CAMP, &"camp_fire")
	var h2: HoraceResident = _spawner().resident(&"horace") as HoraceResident
	h2.auto_step = false
	_step(h2, 0.1)
	assert_int(h2.dings).is_equal(1)


func test_the_bell_hammer_bongs_on_each_phase_change() -> void:
	_camp()
	_satisfy(&"bell_hammer")
	_spawner().refresh()
	var b: BellHammerResident = _spawner().resident(&"bell_hammer") as BellHammerResident
	assert_int(b.bongs).is_equal(0)
	_gs.set_phase(DayPhase.NIGHT)
	assert_int(b.bongs).is_equal(1)
	_gs.set_phase(DayPhase.NIGHT)  # no change
	assert_int(b.bongs).is_equal(1)
	_gs.set_phase(DayPhase.DAY)
	assert_int(b.bongs).is_equal(2)


func test_the_refund_plays_at_the_notice_post() -> void:
	_camp()
	_gs.data.set_flag(ReceiptSet.COMPLETE_FLAG, true)
	_spawner().refresh()
	var clerk: RefundClerk = _spawner().resident(&"the_refund") as RefundClerk
	assert_object(clerk).is_not_null()
	var post: Node2D = _region().get_node("NoticePost") as Node2D
	assert_vector(clerk.global_position).is_equal(post.global_position)
	clerk.auto_step = false
	_step(clerk, 30.0, 0.1)
	assert_bool(clerk.is_done()).is_true()
	assert_bool(_gs.data.flag(RefundClerk.PAID_FLAG)).is_true()
	# Next visit: only the framed cheque.
	_router.go_to(WorldMap.CAMP, &"camp_fire")
	var again: RefundClerk = _spawner().resident(&"the_refund") as RefundClerk
	assert_bool(again.is_done()).is_true()
	assert_bool(again.cheque_hung()).is_true()


func test_a_resident_appears_when_its_flag_is_raised_at_camp() -> void:
	_camp()
	var panel: TuningPanel = _region().get_node("TuningPanel") as TuningPanel
	panel.open_all_caches()
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_object(_spawner().resident(&"the_refund")).is_not_null()
