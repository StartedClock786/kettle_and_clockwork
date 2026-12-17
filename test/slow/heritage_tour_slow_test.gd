extends GdUnitTestSuite
## Slice 4 chunk 11, the slow half of heritage_tour_test.gd (test/scene):
## *The Glorious Heritage Tour* in the real Citadel and its two interior
## stops, through real talks, once per choice, with a quit and continue at
## every stage (the identical state comes back each time). Dossie's post and
## the outdoor stops' props are where the generator put them; she walks
## each leg to its stop; at each stop the exhibit, then the plaque, which
## brings its three guards; inside, her twin stands by the exhibit and
## walks out after the plaque; back outside she heads on from the door; at
## the last stop her talk pays 1 Core either way; afterwards the city puts
## her by the camp gate (truth) or back at her post (lies).

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const QUEST: StringName = HeritageTour.QUEST
const DT: float = 1.0 / 60.0

var _dirs: Array[String] = []
var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	_dir = create_temp_dir("heritage_slow_%d" % Time.get_ticks_usec())
	_dirs.append(_dir)
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	_host = auto_free(Node2D.new())
	add_child(_host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, _host)
	add_child(_router)
	_gs.new_game()
	_router.start_game()


func after() -> void:
	for dir: String in _dirs:
		SaveStoreTestHelper.remove_tree(dir)


func _region() -> Region:
	return _router.current_region() as Region


func _p(index: int = 1) -> Player:
	return _region().player(index)


func _on_disk() -> SaveData:
	return SaveStore.new(_dir).read().data


func _stage() -> int:
	return _gs.quests.state.stage(QUEST)


## The city, coming out of [param spawn] (a door's spawn).
func _citadel(spawn: StringName = &"hall_of_windows_door") -> Region:
	_router.go_to(WorldMap.CITADEL, spawn)
	_dossie().auto_step = false
	return _region()


## An interior stop, through its door.
func _inside(interior: StringName) -> Region:
	_router.go_to(interior, &"door")
	_dossie().auto_step = false
	return _region()


func _dossie() -> Dossie:
	return _region().get_node_or_null("Dossie") as Dossie


func _prop(n: String) -> TourProp:
	return _region().get_node_or_null(n) as TourProp


## Talks to [param npc] as player 1 to the end, taking choice [param pick].
func _talk(npc: Talkable, pick: int = 0) -> Array[String]:
	_p().global_position = npc.global_position + Vector2(0, 30)
	var box: DialogueBox = npc.interact(_p())
	assert_object(box).override_failure_message("no box from %s" % npc.name).is_not_null()
	if box == null:
		return []
	box.auto_step = false
	var lines: Array[String] = []
	if box.line != null:
		lines.append(box.full_text())
	box.line_shown.connect(func(_c: String, text: String) -> void: lines.append(text))
	var ended: Array[bool] = []
	box.finished.connect(func() -> void: ended.append(true))
	for i: int in 200:
		if not ended.is_empty():
			break
		box.press_dash()
		if box.is_choosing():
			box.select(pick)
		box.press_interact()
		await get_tree().process_frame
	assert_array(ended).has_size(1)
	return lines


## Quits and continues: the live save must equal the file, and stays equal
## after the reload.
func _quit_and_continue() -> void:
	var before: Dictionary = SaveCodec.to_dict(_gs.data)
	assert_object(SaveCodec.to_dict(_on_disk())).is_equal(before)
	_gs.end_game()
	assert_bool(_gs.continue_game()).is_true()
	assert_object(SaveCodec.to_dict(_gs.data)).is_equal(before)


## Walks the city's Dossie to the end of her leg, player 1 at her side.
func _follow() -> void:
	var d: Dossie = _dossie()
	for i: int in 60 * 120:
		if d.has_arrived():
			break
		_p().global_position = d.global_position + Vector2(40, 0)
		d.tick(DT)
	assert_bool(d.has_arrived()).is_true()


## Inspects and chalks the stop whose props are [param exhibit] and
## [param plaque]; checks the ambush and takes it away (the test is not
## about fighting it).
func _do_stop(stop: int, exhibit: TourProp, plaque: TourProp) -> void:
	var lines: Array[String] = await _talk(plaque)
	assert_bool(lines.any(func(l: String) -> bool: return l.contains("Look at the exhibit first"))) \
		.override_failure_message(str(lines)).is_true()
	assert_int(HeritageTour.plaques(_gs.data)).is_equal(stop)
	await _talk(exhibit)
	assert_int(HeritageTour.exhibits(_gs.data)).is_equal(stop + 1)
	lines = await _talk(plaque)
	assert_bool(lines.any(func(l: String) -> bool: return l.contains("You chalk"))).is_true()
	assert_int(HeritageTour.plaques(_gs.data)).is_equal(stop + 1)
	assert_array(plaque.ambush).has_size(HeritageTour.AMBUSH_SIZE)
	for e: Enemy in plaque.ambush:
		assert_bool(e is BrassShieldGuard).is_true()
		assert_bool(e.quest_enemy).is_true()
		e.queue_free()
	await get_tree().process_frame


func test_the_city_has_dossie_at_her_post_and_the_outdoor_stops() -> void:
	_citadel()
	assert_vector(_dossie().global_position).is_equal(HeritageTour.START)
	assert_int(_dossie().stop).is_equal(-1)
	assert_object(PhaseOnly.of(_dossie())).is_not_null()
	for row: Array in [["FountainExhibit", 0, 0, Vector2(5840, 3450)],
			["FountainPlaque", 1, 0, Vector2(5920, 3420)],
			["FirstCoinExhibit", 0, 3, Vector2(6000, 1440)],
			["FirstCoinPlaque", 1, 3, Vector2(6080, 1460)]]:
		var p: TourProp = _prop(row[0])
		assert_object(p).override_failure_message(row[0]).is_not_null()
		assert_int(p.kind).is_equal(row[1])
		assert_int(p.stop).is_equal(row[2])
		assert_vector(p.global_position).is_equal(row[3])
	# The fountain's props stand by the fountain; the coin's on the Outer
	# Ward landing; Dossie waits beside them, not on top of them.
	var fountain: Node2D = _region().find_child("FoundersFountain", true, false) as Node2D
	assert_float(_prop("FountainExhibit").global_position.distance_to(fountain.global_position)) \
		.is_less(150.0)
	for n: String in ["FountainExhibit", "FountainPlaque"]:
		assert_float(_prop(n).global_position.distance_to(HeritageTour.leg_end(0))).is_greater(100.0)
	for n: String in ["FirstCoinExhibit", "FirstCoinPlaque"]:
		assert_float(_prop(n).global_position.distance_to(HeritageTour.leg_end(3))).is_greater(100.0)


func test_the_interior_stops_hold_their_props_and_dossies_twin() -> void:
	for stop: int in [HeritageTour.HALL_OF_SMILES, HeritageTour.GUEST_WING]:
		_inside(HeritageTour.STOP_INTERIORS[stop])
		assert_object(_prop("TourExhibit")).is_not_null()
		assert_int(_prop("TourExhibit").stop).is_equal(stop)
		assert_int(_prop("TourPlaque").stop).is_equal(stop)
		assert_int(_dossie().stop).is_equal(stop)
		# Before the tour she is not there.
		assert_bool(_dossie().visible).is_false()
		assert_object(_dossie().interact(_p())).is_null()


func _run_whole_quest(pick: int) -> void:
	# Stage 0: Dossie's welcome.
	_citadel()
	var lines: Array[String] = await _talk(_dossie())
	assert_bool(lines.has("Please keep your hands inside the tour! Gratitude is mandatory and also free!")) \
		.override_failure_message(str(lines)).is_true()
	assert_int(_stage()).is_equal(HeritageTour.TOUR_STAGE)
	_quit_and_continue()
	# Stop 1: she walks to the fountain; the coin slot, then the plaque.
	_citadel()
	_follow()
	assert_vector(_dossie().global_position).is_equal(HeritageTour.leg_end(0))
	await _do_stop(0, _prop("FountainExhibit"), _prop("FountainPlaque"))
	_quit_and_continue()
	# She walks on to the Hall of Smiles' door and waits there.
	_citadel()
	assert_vector(_dossie().global_position).is_equal(HeritageTour.leg(1)[0])
	_follow()
	assert_vector(_dossie().global_position).is_equal(HeritageTour.leg_end(1))
	# Stop 2, inside: her twin by the exhibit.
	_inside(&"hall_of_smiles")
	assert_bool(_dossie().is_present()).is_true()
	await _do_stop(1, _prop("TourExhibit"), _prop("TourPlaque"))
	var twin: Dossie = _dossie()
	for i: int in 600:
		twin.tick(DT)
	assert_int(twin.state).is_equal(Dossie.State.HIDDEN)
	_quit_and_continue()
	# Out of the door: she heads on to the Guest Wing.
	_citadel(&"hall_of_smiles_door")
	assert_int(_dossie().route_stop).is_equal(HeritageTour.GUEST_WING)
	_follow()
	# Stop 3, inside.
	_inside(&"guest_wing")
	assert_bool(_dossie().is_present()).is_true()
	await _do_stop(2, _prop("TourExhibit"), _prop("TourPlaque"))
	_quit_and_continue()
	# Stop 4: the First Coin on the Outer Ward landing.
	_citadel(&"guest_wing_door")
	_follow()
	assert_vector(_dossie().global_position).is_equal(HeritageTour.leg_end(3))
	await _do_stop(3, _prop("FirstCoinExhibit"), _prop("FirstCoinPlaque"))
	assert_int(_stage()).is_equal(HeritageTour.HONEST_STAGE)
	assert_int(_gs.data.wallet.cores).is_equal(0)
	_quit_and_continue()
	# Stage 2: the honest tour at the last stop, the choice, the Core.
	_citadel(&"guest_wing_door")
	assert_vector(_dossie().global_position).is_equal(HeritageTour.leg_end(3))
	lines = await _talk(_dossie(), pick)
	assert_bool(lines.has("If I say this to anyone, they will melt me.") \
		or lines.any(func(l: String) -> bool: return l.contains("they will melt me"))).is_true()
	assert_bool(_gs.quests.state.is_done(QUEST)).is_true()
	assert_int(_gs.data.wallet.cores).is_equal(1)
	assert_str(String(HeritageTour.choice(_gs.data))).is_equal(String(HeritageTour.OPTIONS[pick]))
	_quit_and_continue()
	# The ending: where the city puts her now, and she pays nothing more.
	_citadel()
	var at: Vector2 = HeritageTour.GATE_WALK if pick == 0 else HeritageTour.START
	assert_vector(_dossie().global_position).is_equal(at)
	await _talk(_dossie())
	assert_int(_gs.data.wallet.cores).is_equal(1)


func test_the_whole_tour_keeping_the_truth() -> void:
	await _run_whole_quest(0)


func test_the_whole_tour_restoring_the_lies_pays_the_same() -> void:
	await _run_whole_quest(1)
