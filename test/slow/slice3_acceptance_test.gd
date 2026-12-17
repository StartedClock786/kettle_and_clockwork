extends GdUnitTestSuite
## Slice 3 chunk 20 (plan section 6, chunk 20): the main-path integration
## test. From a New Game, in the real camp, Citadel, interiors and arena, with
## a real GameState, SceneRouter and save, on real physics, player 1 is
## driven by scripted input only (move, aim, one press per attack, dash,
## swap, Interact through the sensor; no F1 button, no placement, no debug
## call):
##
##  1. New Game in camp, on foot through camp's east gate into the Citadel.
##  2. Primus Whipple's carriage stop at the Wharf landing unlocked; a rest at
##     the Wharf Campfire.
##  3. Slice 4 chunk 8: the three stamp quests stamp the slip, resting on
##     the way: *Collateral* (Edmund on Baker's Row, the Matron and Ivy in
##     the Collateral Ward, Edmund again), *Pending Deceased* (Pendleworth
##     and the six windows in the Hall of Windows, Bureau Terrace) and *Off
##     With His Head* (Dimble at the scaffold; the jam from the Evidence
##     Yard and the cabbage from the Kitchen Garden, each cluster fought
##     first; the trapdoor key from the Clockwork Sentry on the west
##     battlements; the show at the scaffold, each action while Crackwell
##     reads her clipboard; Dimble's certificate).
##  4. A rest at the Outer Ward Campfire, Sextus's stop unlocked, then up the
##     stair into the gatehouse siege: every wave fought; the Gate Clerk
##     takes the slip and the Tax Office gate opens.
##  5. Through the gate into the Keep: Septimus's stop unlocked; by carriage
##     down to the Outer Ward to rest and back up; the Clockwork Tax
##     Collector beaten in the Great Tally Works: the Seal, the Core, the
##     flag.
##  6. Out into the Keep, by carriage to Floodgate Wharf, on foot east to the
##     Bridge-Keeper: he takes the Seal, the bridge lowers, the party walks
##     over the stub to the Whispering Briar sign.
##
## Also here (over 1 s): a Slice 2 end-of-slice save continues into Slice 3
## with everything kept.
##
## Run once with the starters only, once after freeing the Vampire on the
## main path (the whole rescue quest, played the same way) and taking him in
## the party at a Campfire, and once more with the starters, quitting and
## continuing between every step (the persistence test): each quit writes the
## save that Continue restores to the letter, and the run ends in the same
## state as the uninterrupted one.
##
## The fight bot fights whatever is awake within reach of the route (the
## hero's own way: punches and the charged Shockwave, shots and the fan,
## claws and bites), steps out of telegraphed circles and tags out a badly
## hurt hero. A wipe is played as a player would: the party is back at the
## last rested Campfire and the step is tried again (at most three times).
## Long stretches run the engine at 600 physics ticks per second with a time
## scale of 10, as the chunk 13 and 15 runs do: every tick is still 1/60 s.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const DT: float = 1.0 / 60.0
const SPEED_UP: int = 10
const S := BossPhases.State
const HS := HeavyCycle.State
const TRIES: int = 3
## gdUnit's timer runs on scaled time (x10 here): generous.
const RUN_TIMEOUT: int = 4 * 60 * 60 * 1000
## Enemies awake within this distance of player 1 are fought before walking on.
const FIGHT_RADIUS: float = 520.0
## Dormant cluster members the planner keeps clear of (their aggro is 200 px).
const AVOID_RADIUS: float = 250.0

const VAMPIRE_QUEST: StringName = &"quest_vampire_rescue"
const MAIN_QUESTS: Array[StringName] = [
	&"quest_collateral", &"quest_pending_deceased", &"quest_off_with_his_head",
	&"quest_appointment", &"quest_bridge_seal",
]
## The Hall of Windows in an order its stamp chain takes.
const WINDOW_ORDER: Array[int] = [3, 4, 6, 2, 5, 1]
## Crackwell's clipboard: act only with at least this long left of a look down.
const SHOW_MARGIN: float = 0.6

enum Go { ARRIVED, SCENE_CHANGED, WIPED, TIMEOUT }

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D

var _old_tps: int
var _old_scale: float
var _old_steps: int

# Driver: what player 1 does on the next tick.
var _bot: Callable = Callable()
var _move: Vector2 = Vector2.ZERO
var _aim: Vector2 = Vector2.ZERO
var _attack: bool = false
var _skill: bool = false
var _dash: bool = false
var _swap: bool = false
var _attack_toggle: bool = false
var _skill_hold: int = 0
var _orbit: float = 1.0
var _ticks: int = 0
var _wiped: bool = false
var _wipes: int = 0

# Walking.
var _path: PackedVector2Array = PackedVector2Array()
var _path_i: int = 0
var _goal: Vector2 = Vector2.ZERO
var _replan: bool = true
var _best: float = INF
var _stuck: int = 0
var _sidestep: int = 0
var _fought: bool = false

# The boss fight.
var _boss: TaxCollector = null
var _arena: BossArena = null
var _saw: Dictionary = {}
var _lowest_hp: float = INF

# Persistence: the run quits and continues after every step.
var _quit_between_steps: bool = false
var _quits: int = 0
var _log: Array[String] = []
## The uninterrupted starters run's end state, for the persistence run.
var _reference: Dictionary = {}


func before() -> void:
	_old_tps = Engine.physics_ticks_per_second
	_old_scale = Engine.time_scale
	_old_steps = Engine.max_physics_steps_per_frame


func after() -> void:
	_fast(false)


func before_test() -> void:
	_dir = create_temp_dir("slice3_acc_%d" % Time.get_ticks_usec())
	_host = auto_free(Node2D.new())
	add_child(_host)
	_gs = _new_game_state()
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, _host)
	add_child(_router)
	_router.scene_changed.connect(_on_scene_changed)
	get_tree().physics_frame.connect(_drive)
	_ticks = 0
	_wipes = 0
	_quits = 0
	_log = []
	_quit_between_steps = false


func after_test() -> void:
	_fast(false)
	if get_tree().physics_frame.is_connected(_drive):
		get_tree().physics_frame.disconnect(_drive)
	SaveStoreTestHelper.remove_tree(_dir)
	Tuning.load_all()


# --- the runs ---

func test_the_main_path_with_the_starters(timeout: int = RUN_TIMEOUT) -> void:
	var start: int = Time.get_ticks_msec()
	await _main_path(false)
	_report("starters", start)
	if not is_failure():
		_assert_end_state(false)
		_reference = _progress(_gs.data)


func test_the_main_path_after_freeing_the_vampire(timeout: int = RUN_TIMEOUT) -> void:
	var start: int = Time.get_ticks_msec()
	await _main_path(true)
	_report("vampire", start)
	if not is_failure():
		_assert_end_state(true)


func test_quitting_and_continuing_between_every_step_ends_in_the_same_state(timeout: int = RUN_TIMEOUT) -> void:
	var start: int = Time.get_ticks_msec()
	_quit_between_steps = true
	await _main_path(false)
	_report("persistence", start)
	if is_failure():
		return
	_assert_end_state(false)
	assert_int(_quits).is_greater_equal(8)
	if not _reference.is_empty():
		assert_object(_progress(_gs.data)).is_equal(_reference)


## The whole main path; stops at the first failing step.
func _main_path(with_vampire: bool) -> void:
	var steps: Array[Callable] = [_step_into_the_citadel_on_foot, _step_unlock_a_carriage_stop]
	if with_vampire:
		steps.append_array([_step_free_the_vampire, _step_take_him_in_the_party])
	steps.append_array([
		_step_collateral, _step_pending_deceased, _step_off_with_his_head,
		_step_the_clerk, _step_the_tax_collector, _step_the_bridge,
	])
	_fast(true)
	for step: Callable in steps:
		var ok: bool = false
		for attempt: int in TRIES:
			_wiped = false
			ok = await step.call()
			if is_failure():
				break
			if ok:
				break
			_note("%s: attempt %d %s" % [step.get_method(), attempt + 1, "wiped" if _wiped else "failed"])
			await _after_wipe()
		if is_failure() or not ok:
			_fast(false)
			fail("main path stopped at %s (%s)" % [step.get_method(), "; ".join(_log)])
			return
		_note("%s done (tick %d)" % [step.get_method(), _ticks])
		if _quit_between_steps:
			await _quit_and_continue()
			if is_failure():
				_fast(false)
				return
	_fast(false)


# --- the steps ---

func _step_into_the_citadel_on_foot() -> bool:
	if _router.current_scene_id == WorldMap.CITADEL:
		return true
	if _router.current_scene_id != WorldMap.CAMP:
		_gs.new_game()
		_router.start_game()
	assert_str(String(_router.current_scene_id)).is_equal(String(WorldMap.CAMP))
	assert_array(_p().party_ids()).is_equal([&"brute", &"gunslinger"] as Array[StringName])
	var gate: RegionGate = _region().get_node("EastGate") as RegionGate
	var r: Go = await _go(gate.global_position, 60 * 30)
	if r != Go.SCENE_CHANGED:
		return false
	await _physics(2)
	assert_str(String(_router.current_scene_id)).is_equal(String(WorldMap.CITADEL))
	assert_float(_p().global_position.distance_to(
		_region().spawn_marker(WorldMap.CITADEL_ENTRY_SPAWN).position_for(1))).is_less(8.0)
	assert_bool(_gs.data.districts_visited.has(&"wharf")).is_true()
	return true


func _step_unlock_a_carriage_stop() -> bool:
	if not await _to_citadel():
		return false
	if not await _talk_on_foot(_stop(&"citadel_wharf").coachman()):
		return false
	assert_bool(_gs.is_stop_unlocked(&"citadel_wharf")).is_true()
	assert_bool(_on_disk().carriage_stops_unlocked.has(&"citadel_wharf")).is_true()
	# His prompt now reads Travel: the menu lists camp and the Wharf (here).
	var menu: CarriageMenu = await _carriage_menu(&"citadel_wharf")
	if menu == null:
		return false
	assert_array(menu.items()).contains(["Camp", "Floodgate Wharf (here)"])
	menu.close()
	return await _rest_at(&"citadel_wharf")


## The Vampire Rescue Quest doc, played on the Wharf and Baker's Row.
func _step_free_the_vampire() -> bool:
	if not await _to_citadel():
		return false
	var r: Region = _region()
	var voice: FallsVoice = r.get_node("FallsVoice") as FallsVoice
	var miller: Miller = r.get_node("Miller") as Miller
	var stage: int = _quest_stage(VAMPIRE_QUEST)
	# Stages 1 to 3: the falls, the Miller, the Customs House clerk.
	if stage < 1:
		if not await _talk_on_foot(voice):
			return false
		assert_int(_quest_stage(VAMPIRE_QUEST)).is_equal(1)
	if _quest_stage(VAMPIRE_QUEST) < 2:
		if not await _talk_on_foot(miller):
			return false
	if _quest_stage(VAMPIRE_QUEST) < 3:
		var door: RegionGate = _region().get_node("Doors/CustomsHouseDoor") as RegionGate
		if await _go(door.global_position, 60 * 60) != Go.SCENE_CHANGED:
			return false
		await _physics(2)
		if not await _talk_on_foot(_region().get_node("CustomsClerk") as Talkable):
			return false
		if not await _leave_interior():
			return false
	assert_int(_quest_stage(VAMPIRE_QUEST)).is_greater_equal(3)
	# Stage 4: the falls again, then stay for the hum.
	voice = _region().get_node("FallsVoice") as FallsVoice
	if _quest_stage(VAMPIRE_QUEST) < 4:
		if not await _talk_on_foot(voice):
			return false
	if _quest_stage(VAMPIRE_QUEST) < 5 and not voice.hummed:
		var waited: bool = await _until(func() -> bool: return voice.hummed, 60 * 12)
		assert_bool(waited).override_failure_message("no hum by the falls").is_true()
	# Stage 5: the Miller walks down, listens and stops the wheel.
	miller = _region().get_node("Miller") as Miller
	if _quest_stage(VAMPIRE_QUEST) < 5:
		if not await _talk_on_foot(miller):
			return false
	if _quest_stage(VAMPIRE_QUEST) < 7:
		var stopped: bool = await _until(
			func() -> bool: return _gs.data.flag(&"mill_wheel_stopped"), 60 * 60)
		assert_bool(stopped).override_failure_message("the wheel never stopped").is_true()
		var falls: FallsCurtain = _region().get_node("FallsCurtain") as FallsCurtain
		assert_bool(await _until(func() -> bool: return falls.is_passable(), 60 * 6)).is_true()
	# Stage 7: through the gaol door; he joins from his cell. Make the
	# Gunslinger active first, so he takes her as his partner.
	if _quest_stage(VAMPIRE_QUEST) < 7:
		if _p().active_hero_id() != &"gunslinger":
			await _swap_to(&"gunslinger")
		var gaol: RegionGate = _region().get_node("Doors/WaterGaolDoor") as RegionGate
		if await _go(gaol.global_position, 60 * 30) != Go.SCENE_CHANGED:
			return false
		await _physics(2)
		assert_str(String(_router.current_scene_id)).is_equal("water_gaol")
		if not await _talk_on_foot(_region().get_node("CellVampire") as Talkable):
			return false
		await _physics(2)
		assert_bool(_gs.data.roster.has(&"vampire")).is_true()
		assert_array(_p().party_ids()).is_equal([&"vampire", &"gunslinger"] as Array[StringName])
		assert_float(_p().slot_for(&"vampire").health.current).is_equal(CellVampire.STARVED_HP)
		# Out onto the quay: the Garlic Keepers come at once.
		if not await _leave_interior():
			return false
		assert_bool(await _until(func() -> bool: return _cluster_awake(&"wharf_c2"), 30)).is_true()
	if not await _to_citadel():
		return false
	# Stage 8: the Keepers (after a wipe they are home again: walk up to them).
	if _quest_stage(VAMPIRE_QUEST) < 9 and not _cluster_cleared(&"wharf_c2"):
		if not _cluster_awake(&"wharf_c2"):
			var home: Vector2 = _region().cluster(&"wharf_c2").living_positions()[0]
			var walked: Go = await _go(home + Vector2(0, 150), 60 * 120)
			if walked == Go.WIPED:
				return false
		if not await _fight_until(func() -> bool: return _cluster_cleared(&"wharf_c2"), 60 * 180, &"wharf_c2"):
			return false
		_note("garlic keepers cleared")
	# Stage 9: the quay scene, which plays when he is near the spot.
	if not _gs.quests.state.is_done(VAMPIRE_QUEST):
		var spot: Vector2 = (_region().get_node("VampireRescue") as Node2D).global_position
		if not await _until(func() -> bool: return _p().has_modal(), 60 * 2):
			await _go(spot + Vector2(0, 120), 60 * 60)
		var box: bool = await _until(func() -> bool: return _p().modal is DialogueBox, 60 * 10)
		assert_bool(box).override_failure_message("no quay scene").is_true()
		if not box:
			return false
		await _read_box(_p().modal as DialogueBox)
	assert_bool(_gs.quests.state.is_done(VAMPIRE_QUEST)).is_true()
	assert_bool(_on_disk().flag(&"falls_ledge_open")).is_true()
	return true


## The Wharf Campfire's Party page: Vampire + Brute (from Vampire +
## Gunslinger: the Gunslinger to the front, out, the Brute in), then a rest.
func _step_take_him_in_the_party() -> bool:
	if not await _to_citadel():
		return false
	var menu: CampfireMenu = await _campfire_menu(&"citadel_wharf")
	if menu == null:
		return false
	menu.select_item("Party")
	menu.choose()
	var want: Array[StringName] = [&"vampire", &"brute"]
	if _p().party_ids() != want:
		for id: StringName in [&"gunslinger", &"gunslinger", &"brute"]:
			menu.select(menu.pending.recruited.find(id))
			menu.choose()
	menu.back()
	menu.select_item("Rest")
	menu.choose()
	menu.choose()  # Wake at: the current phase (Slice 4 section 2)
	if _p().has_modal():
		_p().modal.call(&"close")
	assert_array(_p().party_ids()).is_equal(want)
	assert_str(String(_p().active_hero_id())).is_equal("vampire")
	assert_array(_on_disk().party).is_equal(want)
	assert_float(_p().slot_for(&"vampire").health.current) \
		.is_equal(_p().slot_for(&"vampire").health.max_hp)
	return true


## *Collateral* (Slice 4 chunk 6): Edmund outside his bakery, the Matron
## and Ivy in the Collateral Ward, Edmund again (the first choice).
func _step_collateral() -> bool:
	if not await _to_citadel():
		return false
	var q: StringName = Collateral.QUEST
	if _gs.quests.state.is_done(q):
		return true
	if _quest_stage(q) < Collateral.WARD_STAGE:
		if not await _talk_on_foot(_region().get_node("Edmund") as Talkable):
			return false
		assert_bool(_gs.has_key_item(Collateral.LOAF)).is_true()
	if _quest_stage(q) < Collateral.RETURN_STAGE:
		var door: RegionGate = _region().get_node("Doors/CollateralWardDoor") as RegionGate
		if await _go(door.global_position, 60 * 60) != Go.SCENE_CHANGED:
			return false
		await _physics(2)
		assert_str(String(_router.current_scene_id)).is_equal(String(Collateral.WARD))
		if _quest_stage(q) < Collateral.WINDOW_STAGE:
			if not await _talk_on_foot(_region().get_node("WardMatron") as Talkable):
				return false
		if not await _talk_on_foot(_region().get_node("WardIvy") as Talkable):
			return false
		assert_bool(_gs.data.stamps.has(StampBook.COLLATERAL)).is_true()
		if not await _leave_interior():
			return false
	if not await _talk_on_foot(_region().get_node("Edmund") as Talkable):
		return false
	assert_bool(_gs.quests.state.is_done(q)).is_true()
	assert_bool(_on_disk().stamps.has(StampBook.COLLATERAL)).is_true()
	assert_array(_gs.data.key_items).contains([&"appointment_slip"])
	return true


## *Pending Deceased* (chunk 7), after a rest at the Bureau Campfire:
## Pendleworth, the six windows in order, Pendleworth at Window 1.
func _step_pending_deceased() -> bool:
	if not await _to_citadel():
		return false
	var q: StringName = PendingDeceased.QUEST
	if _gs.quests.state.is_done(q):
		return true
	if not await _rest_at(&"citadel_bureau"):
		return false
	var door: RegionGate = _region().get_node("Doors/HallOfWindowsDoor") as RegionGate
	if await _go(door.global_position, 60 * 60) != Go.SCENE_CHANGED:
		return false
	await _physics(2)
	assert_str(String(_router.current_scene_id)).is_equal(String(PendingDeceased.HALL))
	var pendleworth: Pendleworth = _region().get_node("Pendleworth") as Pendleworth
	if _quest_stage(q) < PendingDeceased.CHAIN_STAGE:
		if not await _talk_on_foot(pendleworth):
			return false
	for w: int in WINDOW_ORDER:
		if not PendingDeceased.card_runs(_gs.data):
			break
		if PendingDeceased.chain(_gs.data).has(w):
			continue
		var window: HallWindow = _region().get_node("Window%d" % w) as HallWindow
		if await _go(_beside(window.global_position), 60 * 20) != Go.ARRIVED:
			return false
		await _physics(3)
		if not _p().try_interact():
			_note("no interact at window %d" % w)
			return false
		assert_bool(PendingDeceased.chain(_gs.data).has(w) or not PendingDeceased.card_runs(_gs.data)) \
			.override_failure_message("window %d did not stamp" % w).is_true()
	assert_bool(PendingDeceased.at_window_one(_gs.data)).is_true()
	# He walks to Window 1; talk to him there.
	var arrived: bool = await _until(
		func() -> bool: return pendleworth.state == Pendleworth.State.AT_WINDOW, 60 * 10)
	assert_bool(arrived).override_failure_message("Pendleworth never reached Window 1").is_true()
	if not await _talk_on_foot(pendleworth):
		return false
	assert_bool(_gs.quests.state.is_done(q)).is_true()
	assert_bool(_on_disk().stamps.has(StampBook.PENDING_DECEASED)).is_true()
	return await _leave_interior()


## *Off With His Head* (chunk 8): Dimble; the jam (the Evidence Yard
## fought first); a rest at the Outer Ward Campfire; the cabbage (the
## Kitchen Garden fought first) and the trapdoor key (the Clockwork
## Sentry); a rest; down to the scaffold for the show; Dimble's
## certificate.
func _step_off_with_his_head() -> bool:
	if not await _to_citadel():
		return false
	var q: StringName = OffWithHisHead.QUEST
	if _gs.quests.state.is_done(q):
		return true
	if not await _rest_at(&"citadel_garrison"):
		return false
	if _quest_stage(q) < OffWithHisHead.PROPS_STAGE:
		if not await _talk_on_foot(_region().get_node("Dimble") as Talkable):
			return false
	if OffWithHisHead.props_wanted(_gs.data):
		if not _gs.has_key_item(OffWithHisHead.JAM):
			if not await _take_guarded_prop("JamProp", OffWithHisHead.JAM_GUARD):
				return false
		if not (_gs.has_key_item(OffWithHisHead.CABBAGE) and _gs.has_key_item(OffWithHisHead.KEY)):
			if not await _rest_at(&"citadel_outer_ward"):
				return false
		if not _gs.has_key_item(OffWithHisHead.CABBAGE):
			if not await _take_guarded_prop("CabbageProp", OffWithHisHead.CABBAGE_GUARD):
				return false
		if not _gs.has_key_item(OffWithHisHead.KEY):
			var station: Vector2 = (_region().get_node("TrapdoorSentry") as Node2D).global_position
			var woke: Go = await _go(station + Vector2(0, 150), 60 * 240)
			if woke == Go.WIPED:
				return false
			if not await _fight_until(func() -> bool: return _gs.has_key_item(OffWithHisHead.KEY),
					60 * 120):
				return false
			_note("trapdoor key taken")
	assert_bool(OffWithHisHead.show_runs(_gs.data) or OffWithHisHead.show_over(_gs.data)).is_true()
	if OffWithHisHead.show_runs(_gs.data):
		if not await _rest_at(&"citadel_garrison"):
			return false
		if not await _the_show():
			return false
	assert_bool(_on_disk().stamps.has(StampBook.OFF_WITH_HIS_HEAD)).is_true()
	if not await _talk_on_foot(_region().get_node("Dimble") as Talkable):
		return false
	assert_bool(_gs.quests.state.is_done(q)).is_true()
	assert_array(_gs.data.key_items).is_equal([&"appointment_slip"] as Array[StringName])
	return true


## Walks to the cluster guarding [param prop_node], fights it until it is
## cleared, then picks the prop up through the sensor.
func _take_guarded_prop(prop_node: String, cluster_id: StringName) -> bool:
	var prop: QuestProp = _region().get_node(prop_node) as QuestProp
	if not _cluster_cleared(cluster_id):
		var walked: Go = await _go(prop.global_position + Vector2(0, 150), 60 * 240)
		if walked == Go.WIPED:
			return false
		if not await _fight_until(func() -> bool: return _cluster_cleared(cluster_id), 60 * 180,
				cluster_id):
			return false
		_note("%s cleared" % cluster_id)
	if await _go(_beside(prop.global_position), 60 * 60) != Go.ARRIVED:
		return false
	await _physics(3)
	if not _p().try_interact():
		_note("no interact at %s" % prop_node)
		return false
	assert_bool(_gs.has_key_item(prop.item_id)).override_failure_message(prop_node).is_true()
	return true


## The show at the scaffold: each of the four spots in turn, Interact only
## while Crackwell has her eyes on her clipboard (with [constant
## SHOW_MARGIN] left of the look down), as a player watching her would.
func _the_show() -> bool:
	var show: ScaffoldShow = _region().get_node("ScaffoldShow") as ScaffoldShow
	for attempt: int in 12:
		if not OffWithHisHead.show_runs(_gs.data):
			break
		var action: StringName = OffWithHisHead.watch(_gs.data).next_action()
		var spot: ScaffoldSpot = show.spot(action)
		if await _go(_beside(spot.global_position), 60 * 60) != Go.ARRIVED:
			return false
		var eyes_down := func() -> bool:
			return show.watch != null and not show.looking_up() \
				and show.watch.time_left() > SHOW_MARGIN
		var safe: bool = await _until(eyes_down, 60 * 10)
		if not safe:
			return false
		if not _p().try_interact():
			_note("no interact at the %s spot" % action)
			return false
		await _physics(1)
	if not OffWithHisHead.show_over(_gs.data):
		_note("the show never finished")
		return false
	_note("the show: QUOTA MET")
	return true


## The siege and the Gate Clerk.
func _step_the_clerk() -> bool:
	if not await _to_citadel():
		return false
	if not _gs.data.flag(&"appointment_kept"):
		if not await _rest_at(&"citadel_outer_ward"):
			return false
		if not _gs.is_stop_unlocked(&"citadel_outer_ward"):
			if not await _talk_on_foot(_stop(&"citadel_outer_ward").coachman()):
				return false
		var clerk: Talkable = _region().get_node("GateClerk") as Talkable
		# Up the stair toward the clerk: the siege wakes on the way and is
		# fought wave by wave before the talk.
		var r: Go = await _go(clerk.global_position + Vector2(0, 40), 60 * 240)
		if r != Go.ARRIVED:
			return false
		assert_bool(_cluster_awake(&"outer_ward_c1") or _cluster_cleared(&"outer_ward_c1")).is_true()
		if not await _fight_until(func() -> bool: return _cluster_cleared(&"outer_ward_c1"), 60 * 240,
				&"outer_ward_c1"):
			return false
		_note("siege cleared")
		var lines: Array[String] = await _talk_lines(clerk)
		if lines.is_empty():
			return false
		assert_str(lines[0]).contains("Three stamps")
	assert_bool(_gs.data.flag(&"appointment_kept")).is_true()
	assert_array(_gs.data.key_items).not_contains([&"appointment_slip"])
	await _physics(3)
	var gate: TaxOfficeGate = _region().get_node("TaxOfficeGate") as TaxOfficeGate
	assert_bool(gate.is_open()).is_true()
	# Through the gate into the Keep, on foot; Septimus's stop.
	if not await _talk_on_foot(_stop(&"citadel_keep").coachman()):
		return false
	assert_bool(_gs.is_stop_unlocked(&"citadel_keep")).is_true()
	assert_bool(_gs.data.districts_visited.has(&"keep")).is_true()
	return true


func _step_the_tax_collector() -> bool:
	if _gs.data.flag(BossArena.DEFEATED_FLAG):
		return true
	if not await _to_citadel():
		return false
	# Down to the Outer Ward by carriage to rest, and back up.
	if _gs.data.respawn_campfire != &"citadel_outer_ward" or not _party_full():
		if _in_keep():
			if not await _travel(&"citadel_keep", "The Outer Ward"):
				return false
		if not await _rest_at(&"citadel_outer_ward"):
			return false
	if not _in_keep():
		if not await _travel(&"citadel_outer_ward", "The Keep"):
			return false
	assert_bool(_party_full()).is_true()
	var door: RegionGate = _region().get_node("TallyWorksDoor") as RegionGate
	if await _go(door.global_position, 60 * 60) != Go.SCENE_CHANGED:
		return false
	await _physics(2)
	assert_str(String(_router.current_scene_id)).is_equal(String(WorldMap.GREAT_TALLY_WORKS))
	var region: Region = _region()
	_boss = region.get_node("TaxCollector") as TaxCollector
	_arena = region.get_node("BossArena") as BossArena
	assert_bool(_boss.dormant).is_true()
	_skill_hold = 0
	_lowest_hp = INF
	_saw = {}
	var start_ticks: int = _ticks
	var cores: int = _gs.wallet().cores
	_bot = _boss_bot
	var over: bool = await _until(
		func() -> bool: return _wiped or not is_instance_valid(_boss) or not _boss.alive, 6 * 60 * 60)
	_bot = Callable()
	_idle()
	_note("boss %s in %.1f s, lowest HP %.0f, %s" % [
		"won" if over and not _wiped else "LOST", float(_ticks - start_ticks) * DT, _lowest_hp, _saw])
	if _wiped or not over:
		return false
	assert_bool(_saw.get("phase3", false)).is_true()
	assert_bool(_gs.has_key_item(BossArena.SEAL)).is_true()
	assert_bool(_on_disk().flag(BossArena.DEFEATED_FLAG)).is_true()
	await _physics(3)
	assert_bool(_arena.doors_locked()).is_false()
	# Out into the Keep, on foot: the Core he dropped is in the wallet by
	# then (picked up, or swept in on the way out).
	var exit: RegionGate = region.get_node("ExitGate") as RegionGate
	if await _go(exit.global_position, 60 * 20) != Go.SCENE_CHANGED:
		return false
	await _physics(2)
	assert_str(String(_router.current_scene_id)).is_equal(String(WorldMap.CITADEL))
	assert_int(_gs.wallet().cores).is_equal(cores + 1)
	return true


## By carriage to the Wharf, on foot to the Bridge-Keeper, over the bridge.
func _step_the_bridge() -> bool:
	if not await _to_citadel():
		return false
	if _p().global_position.y < 6300.0:
		var from: StringName = _nearest_unlocked_stop()
		if not await _travel(from, "Floodgate Wharf"):
			return false
		assert_float(_p().global_position.distance_to(
			_region().spawn_marker(&"citadel_wharf_stop").position_for(1))).is_less(8.0)
	var bridge: Drawbridge = _region().get_node("Drawbridge") as Drawbridge
	if not _gs.data.flag(Drawbridge.CITADEL_FLAG):
		assert_bool(bridge.is_blocking()).is_true()
		var lines: Array[String] = await _talk_lines(_region().get_node("BridgeKeeper") as Talkable)
		if lines.is_empty():
			return false
		assert_str(lines[0]).contains("Foreclosure Seal")
	assert_bool(_gs.has_key_item(BossArena.SEAL)).is_false()
	assert_bool(_on_disk().flag(Drawbridge.CITADEL_FLAG)).is_true()
	assert_bool(await _until(func() -> bool: return bridge.is_lowered(), 60 * 4)).is_true()
	# Over the bridge and the stub to the sign, on foot.
	var sign_post: Signpost = _region().get_node("BriarSign") as Signpost
	if await _go(sign_post.global_position + Vector2(-40, 0), 60 * 60) != Go.ARRIVED:
		return false
	await _frames(2)
	assert_bool(sign_post.label_shown).is_true()
	assert_bool(_p().global_position.x > bridge.global_position.x).is_true()
	return true


# --- migration (plan chunk 20: a Slice 2 end-of-slice save continues) ---

## Continue at the Test Field Campfire, out through its gate to camp,
## through camp's east gate into the Citadel, a stop and a stamp: the next
## save is version 2 and holds every Slice 2 value. Gates are stepped on and
## talks opened by placement here (the main path walks them).
func test_a_slice2_save_continues_into_the_citadel_with_everything_kept() -> void:
	SaveStoreTestHelper.write_raw(_dir.path_join("save_slot_1.json"),
		FileAccess.get_file_as_string(SaveFixture.SLICE2_V1_SAVE))
	var slice2: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveFixture.SLICE2_V1_SAVE))
	assert_bool(_gs.continue_game()).is_true()
	_router.start_game()
	# Continue lands at the Slice 2 save's respawn: the Test Field Campfire.
	assert_str(String(_router.current_scene_id)).is_equal(String(WorldMap.TEST_FIELD))
	assert_array(_p().party_ids()).is_equal([&"brute", &"gunslinger"] as Array[StringName])
	# Out through the Test Field's gate to camp, and through camp's east gate
	# (now the Gilded Citadel) into the city.
	await _through(_region().get_node("WestGate") as RegionGate)
	assert_str(String(_router.current_scene_id)).is_equal(String(WorldMap.CAMP))
	assert_array(_campfire_items(&"camp")).is_equal(["Rest", "Party", "Ledger"])
	await _through(_region().get_node("EastGate") as RegionGate)
	assert_str(String(_router.current_scene_id)).is_equal(String(WorldMap.CITADEL))
	await _physics(2)
	# Slice 3 progress on top of it: a carriage stop and a stamp.
	await _talk_placed(_region().carriage_stop(&"citadel_wharf").coachman())
	(_region().get_node("TuningPanel") as TuningPanel).add_stamp()
	assert_bool(_gs.is_stop_unlocked(&"citadel_wharf")).is_true()
	assert_array(_gs.data.stamps).is_equal([&"debug_1"] as Array[StringName])
	assert_int(_gs.save()).is_equal(OK)
	# The file is the current version and every Slice 2 value is still in it.
	var file: Dictionary = _file()
	assert_int(int(file["version"])).is_equal(SaveData.VERSION)
	assert_object(file["wallet"]).is_equal(slice2["wallet"])
	assert_array(file["upgrades_owned"]).is_equal(slice2["upgrades_owned"])
	# Every Slice 2 region value is kept (Slice 4 adds keys of its own).
	for region_id: String in slice2["regions"]:
		for key: String in slice2["regions"][region_id]:
			assert_that(file["regions"][region_id][key]) \
				.override_failure_message("%s.%s" % [region_id, key]) \
				.is_equal(slice2["regions"][region_id][key])
	for flag: String in slice2["flags"]:
		assert_bool(bool(file["flags"][flag])).override_failure_message(flag) \
			.is_equal(bool(slice2["flags"][flag]))
	assert_array(file["campfires_discovered"]).contains(slice2["campfires_discovered"])
	assert_str(String(file["respawn_campfire"])).is_equal("field")
	assert_array(file["roster"]).is_equal(["brute", "gunslinger"])
	assert_array(file["party"]).is_equal(["brute", "gunslinger"])
	assert_array(file["carriage_stops_unlocked"]).contains(["camp", "citadel_wharf"])
	assert_array(file["districts_visited"]).contains(["wharf"])
	# And Continue restores it to the letter.
	var saved: Dictionary = SaveCodec.to_dict(_gs.data)
	var again: Node = _new_game_state()
	assert_bool(again.continue_game()).is_true()
	assert_object(SaveCodec.to_dict(again.data)).is_equal(saved)
	assert_int(again.region(WorldMap.TEST_FIELD).kill_count).is_equal(93)
	assert_bool(again.region(WorldMap.TEST_FIELD).runner_caught).is_true()
	again.queue_free()


func _campfire_items(id: StringName) -> Array[String]:
	var fire: Campfire = _region().campfire(id)
	_p().global_position = fire.global_position + Vector2(0, 24)
	fire.interact(_p())
	var menu: CampfireMenu = _p().modal as CampfireMenu
	var items: Array[String] = menu.items()
	menu.close()
	return items


## Steps onto [param gate] and waits for the scene to change.
func _through(gate: RegionGate) -> void:
	await _physics(1)  # the physics space sees the scene's bodies first
	_p().global_position = gate.global_position
	await _physics(3)


func _talk_placed(npc: Talkable) -> Array[String]:
	_p().global_position = npc.global_position + Vector2(0, 30)
	var box: DialogueBox = npc.interact(_p())
	assert_object(box).is_not_null()
	return await _read_box(box) if box != null else []


func _file() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(_dir.path_join("save_slot_1.json")))


# --- the end state ---

func _assert_end_state(with_vampire: bool) -> void:
	var d: SaveData = _on_disk()
	assert_object(SaveCodec.to_dict(d)).is_equal(SaveCodec.to_dict(_gs.data))
	for q: StringName in MAIN_QUESTS:
		assert_bool(_gs.quests.state.is_done(q)).override_failure_message(String(q)).is_true()
	assert_bool(_gs.quests.state.is_done(VAMPIRE_QUEST)).is_equal(with_vampire)
	for f: StringName in [&"appointment_kept", BossArena.DEFEATED_FLAG, Drawbridge.CITADEL_FLAG]:
		assert_bool(d.flag(f)).override_failure_message(String(f)).is_true()
	assert_array(d.key_items).is_empty()
	assert_array(d.stamps).contains_exactly_in_any_order(
		[StampBook.COLLATERAL, StampBook.PENDING_DECEASED, StampBook.OFF_WITH_HIS_HEAD])
	for stop: StringName in [&"camp", &"citadel_wharf", &"citadel_outer_ward", &"citadel_keep"]:
		assert_bool(d.carriage_stops_unlocked.has(stop)).override_failure_message(String(stop)).is_true()
	assert_bool(d.roster.has(&"vampire")).is_equal(with_vampire)
	var party: Array[StringName] = [&"brute", &"gunslinger"]
	if with_vampire:
		party = [&"vampire", &"brute"]
	assert_array(d.party).is_equal(party)
	assert_array(_gs.errand_lines()).is_equal([QuestRules.NO_ERRANDS])
	# The kill count was made on the way and the Tally shows it.
	assert_int(_gs.region(WorldMap.CITADEL).kill_count).is_greater(0)
	assert_int(d.version).is_equal(SaveData.VERSION)


## What the main path changes, without what depends on how the fights went
## (kills, Shards, HP, which Campfire was last rested at, how many districts
## a detour touched).
func _progress(d: SaveData) -> Dictionary:
	var quests: Dictionary = {}
	for id: Variant in d.quests:
		quests[String(id)] = d.quests[id]
	var flags: Dictionary = {}
	for id: Variant in d.flags:
		if d.flags[id]:
			flags[String(id)] = true
	var stops: Array = Array(d.carriage_stops_unlocked).map(func(s: StringName) -> String: return String(s))
	stops.sort()
	var stamps: Array = Array(d.stamps).map(func(s: StringName) -> String: return String(s))
	stamps.sort()
	return {
		"quests": quests, "flags": flags, "stops": stops, "stamps": stamps,
		"key_items": Array(d.key_items), "roster": Array(d.roster), "party": Array(d.party),
		"upgrades": Array(d.upgrades_owned),
	}


func _report(run: String, start_ms: int) -> void:
	var state: RegionState = _gs.region(WorldMap.CITADEL)
	prints("slice 3 main path (%s):" % run, "%d ticks (%.1f min of play)" % [_ticks, _ticks * DT / 60.0],
		"real %.1f s" % ((Time.get_ticks_msec() - start_ms) / 1000.0),
		"kills", state.kill_count if state != null else -1, "wipes", _wipes, "quits", _quits)
	for line: String in _log:
		prints("  ", line)


# --- persistence ---

## Quits (the window's close request) and continues from the title: the
## save on disk is the one quit with, Continue restores it to the letter.
func _quit_and_continue() -> void:
	_gs.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	_region().propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
	var saved: Dictionary = SaveCodec.to_dict(_gs.data)
	assert_object(SaveCodec.to_dict(_on_disk())).is_equal(saved)
	_gs.end_game()
	_gs.queue_free()
	_gs = _new_game_state()
	assert_bool(_gs.continue_game()).is_true()
	_router.configure(_gs, _host)
	_router.start_game()
	await _physics(2)
	assert_object(SaveCodec.to_dict(_gs.data)).is_equal(saved)
	var fire: StringName = _gs.data.respawn_campfire
	assert_str(String(_router.current_scene_id)).is_equal(String(WorldMap.campfire_scene(fire)))
	assert_bool(_p().party_ids() == _gs.data.party).is_true()
	_quits += 1


# --- the walker ---

## Walks player 1 to [param target] along a tile path, fighting whatever
## wakes on the way. Ends when within 6 px, when the scene changes (a door),
## on a wipe, or after [param limit] ticks.
func _go(target: Vector2, limit: int) -> Go:
	var scene: Node = _router.current_scene()
	_goal = target
	_replan = true
	_path = PackedVector2Array()
	_bot = _walk_bot
	var result: Go = Go.TIMEOUT
	for i: int in limit:
		if _wiped:
			result = Go.WIPED
			break
		if _router.current_scene() != scene:
			result = Go.SCENE_CHANGED
			break
		if _p().global_position.distance_to(target) <= 6.0 and _threats(_p()).is_empty():
			result = Go.ARRIVED
			break
		await get_tree().physics_frame
	_bot = Callable()
	_idle()
	if result == Go.TIMEOUT:
		_note("walk to %s timed out at %s" % [target, _p().global_position])
	return result


func _walk_bot(p: Player) -> void:
	if not _threats(p).is_empty():
		_fight_bot(p)
		_replan = true
		return
	if _replan:
		_path = _plan(p.global_position, _goal)
		_path_i = 0
		_replan = false
		_best = INF
		_stuck = 0
	_attack = false
	_skill = false
	_skill_hold = 0
	if _sidestep > 0:
		_sidestep -= 1
		return
	while _path_i < _path.size() - 1 and p.global_position.distance_to(_path[_path_i]) < 14.0:
		_path_i += 1
		_best = INF
	var next: Vector2 = _path[_path_i] if _path_i < _path.size() else _goal
	var to: Vector2 = next - p.global_position
	_aim = to
	_move = to.normalized() if to.length() > 3.0 else Vector2.ZERO
	# Stuck on a corner or another body: step aside, then plan again.
	if to.length() < _best - 0.5:
		_best = to.length()
		_stuck = 0
	else:
		_stuck += 1
		if _stuck > 45:
			_move = to.orthogonal().normalized() * _orbit
			_orbit = -_orbit
			_sidestep = 12
			_replan = true


## A tile path from [param from] to [param to] (world points, ending at
## [param to]). Tries to keep a tile off walls and clear of dormant cluster
## members, then only off walls, then any floor; never through a door other
## than one at [param to].
func _plan(from: Vector2, to: Vector2) -> PackedVector2Array:
	var r: Region = _region()
	var cols: int = r.cols
	var grids: Array = _grids(r)
	var base: PackedByteArray = (grids[0] as PackedByteArray).duplicate()
	var eroded: PackedByteArray = (grids[1] as PackedByteArray).duplicate()
	for g: RegionGate in r.gates():
		if g.global_position.distance_to(to) > 48.0:
			_clear_disc(base, cols, r.rows, g.global_position, 56.0)
			_clear_disc(eroded, cols, r.rows, g.global_position, 56.0)
	var avoid: PackedByteArray = eroded.duplicate()
	for c: EncounterCluster in r.clusters():
		if c.is_aggroed() or c.is_cleared():
			continue
		for e: Enemy in c.living_members():
			if e.dormant and e.alive:
				_clear_disc(avoid, cols, r.rows, e.global_position, AVOID_RADIUS)
	var start := Vector2i(floori(from.x / Region.TILE), floori(from.y / Region.TILE))
	var goal := Vector2i(floori(to.x / Region.TILE), floori(to.y / Region.TILE))
	for grid: PackedByteArray in [avoid, eroded, base]:
		var cells: PackedInt32Array = _astar(grid, cols, r.rows, start, goal)
		if cells.is_empty():
			continue
		var out := PackedVector2Array()
		for i: int in range(1, cells.size() - 1):
			var c: int = cells[i]
			out.append(Vector2((c % cols + 0.5) * Region.TILE, (c / cols + 0.5) * Region.TILE))
		out.append(to)
		return out
	return PackedVector2Array([to])


var _grid_key: String = ""
var _grid_cache: Array = []


## [floor, floor a tile off walls] for the region as it stands (cached
## until the region, the gate, the bridge or the falls change).
func _grids(r: Region) -> Array:
	var blocked: Array[Rect2] = []
	for node: Node in r.find_children("*", "StaticBody2D", true, false):
		var size: Vector2 = Vector2.ZERO
		if node is TaxOfficeGate and not (node as TaxOfficeGate).is_open():
			size = (node as TaxOfficeGate).size
		elif node is Drawbridge and (node as Drawbridge).is_blocking():
			size = (node as Drawbridge).size
		elif node is FallsCurtain and (node as FallsCurtain).is_blocking():
			size = (node as FallsCurtain).size
		if size != Vector2.ZERO:
			blocked.append(Rect2((node as Node2D).global_position - size / 2.0, size))
	var key: String = "%d %s" % [r.get_instance_id(), blocked]
	if key == _grid_key:
		return _grid_cache
	var grid := PackedByteArray()
	if not r.walkable_rects.is_empty():
		grid = r.floor_grid()
	else:
		grid.resize(r.cols * r.rows)
		for y: int in r.rows:
			for x: int in r.cols:
				if r.is_floor(Vector2i(x, y)):
					grid[y * r.cols + x] = 1
	for rect: Rect2 in blocked:
		for y: int in range(maxi(floori(rect.position.y / 32.0), 0), mini(ceili(rect.end.y / 32.0), r.rows)):
			for x: int in range(maxi(floori(rect.position.x / 32.0), 0), mini(ceili(rect.end.x / 32.0), r.cols)):
				grid[y * r.cols + x] = 0
	_grid_key = key
	_grid_cache = [grid, _erode(grid, r.cols, r.rows)]
	return _grid_cache


## Floor tiles of the region (1), with the closed Tax Office gate, the
## raised drawbridge and running falls blocked.
func _floor(r: Region) -> PackedByteArray:
	return _grids(r)[0] as PackedByteArray


func _erode(grid: PackedByteArray, cols: int, rows: int) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(grid.size())
	for y: int in range(1, rows - 1):
		for x: int in range(1, cols - 1):
			var i: int = y * cols + x
			if grid[i] == 1 and grid[i - 1] == 1 and grid[i + 1] == 1 \
					and grid[i - cols] == 1 and grid[i + cols] == 1:
				out[i] = 1
	return out


func _clear_disc(grid: PackedByteArray, cols: int, rows: int, at: Vector2, radius: float) -> void:
	var t: int = ceili(radius / Region.TILE)
	var cx: int = floori(at.x / Region.TILE)
	var cy: int = floori(at.y / Region.TILE)
	for y: int in range(maxi(cy - t, 0), mini(cy + t + 1, rows)):
		for x: int in range(maxi(cx - t, 0), mini(cx + t + 1, cols)):
			var centre := Vector2((x + 0.5) * Region.TILE, (y + 0.5) * Region.TILE)
			if centre.distance_to(at) <= radius:
				grid[y * cols + x] = 0


## A* over 8 neighbours (no corner cutting, octile costs in tenths). The
## start and the goal count as open. Returns the cells, start first.
func _astar(grid: PackedByteArray, cols: int, rows: int, start: Vector2i, goal: Vector2i) -> PackedInt32Array:
	var n: int = cols * rows
	var s: int = start.y * cols + start.x
	var g: int = goal.y * cols + goal.x
	if s < 0 or s >= n or g < 0 or g >= n:
		return PackedInt32Array()
	var open: PackedByteArray = grid.duplicate()
	open[s] = 1
	open[g] = 1
	var parent := PackedInt32Array()
	parent.resize(n)
	parent.fill(-1)
	var cost := PackedInt32Array()
	cost.resize(n)
	cost.fill(0x3fffffff)
	var closed := PackedByteArray()
	closed.resize(n)
	parent[s] = s
	cost[s] = 0
	# Binary heap of (priority << 20 | cell); cells < 2^20.
	var heap := PackedInt64Array([_octile(start, goal) << 20 | s])
	var dx: PackedInt32Array = [1, -1, 0, 0, 1, 1, -1, -1]
	var dy: PackedInt32Array = [0, 0, 1, -1, 1, -1, 1, -1]
	var step: PackedInt32Array = [10, 10, 10, 10, 14, 14, 14, 14]
	while heap.size() > 0:
		var top: int = heap[0]
		var last: int = heap[heap.size() - 1]
		heap.resize(heap.size() - 1)
		var hn: int = heap.size()
		if hn > 0:
			# Sift the last entry down from the root.
			var hi: int = 0
			while true:
				var hc: int = 2 * hi + 1
				if hc >= hn:
					break
				if hc + 1 < hn and heap[hc + 1] < heap[hc]:
					hc += 1
				if heap[hc] >= last:
					break
				heap[hi] = heap[hc]
				hi = hc
			heap[hi] = last
		var i: int = top & 0xfffff
		if closed[i] == 1:
			continue
		closed[i] = 1
		if i == g:
			break
		var x: int = i % cols
		var y: int = i / cols
		for k: int in 8:
			var nx: int = x + dx[k]
			var ny: int = y + dy[k]
			if nx < 0 or ny < 0 or nx >= cols or ny >= rows:
				continue
			var j: int = ny * cols + nx
			if open[j] == 0 or closed[j] == 1:
				continue
			if k >= 4 and (open[y * cols + nx] == 0 or open[ny * cols + x] == 0):
				continue
			var c: int = cost[i] + step[k]
			if c >= cost[j]:
				continue
			cost[j] = c
			parent[j] = i
			# Push and sift up.
			var v: int = (c + _octile(Vector2i(nx, ny), goal)) << 20 | j
			heap.append(v)
			var ui: int = heap.size() - 1
			while ui > 0:
				var up: int = (ui - 1) >> 1
				if heap[up] <= v:
					break
				heap[ui] = heap[up]
				ui = up
			heap[ui] = v
	if parent[g] == -1:
		return PackedInt32Array()
	var cells := PackedInt32Array()
	var at: int = g
	while at != s:
		cells.append(at)
		at = parent[at]
	cells.append(s)
	cells.reverse()
	return cells


static func _octile(a: Vector2i, b: Vector2i) -> int:
	var ddx: int = absi(a.x - b.x)
	var ddy: int = absi(a.y - b.y)
	return 10 * maxi(ddx, ddy) + 4 * mini(ddx, ddy)


# --- the fight bot ---

## Awake enemies within [constant FIGHT_RADIUS] of [param p] that can be
## fought (not the Runner, not on their way home, not burrowed out of reach).
func _threats(p: Player) -> Array[Enemy]:
	var out: Array[Enemy] = []
	var region: Region = _region()
	if region == null:
		return out
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		var e: Enemy = node as Enemy
		if e == null or not e.alive or e.dormant or e.sleeping or e.is_returning():
			continue
		if e is LootRunner or e is TaxCollector or not region.is_ancestor_of(e):
			continue
		if e.global_position.distance_to(p.global_position) <= FIGHT_RADIUS:
			out.append(e)
	return out


## Fights until [param done] holds (or a wipe, or [param limit] ticks),
## chasing anything awake near the party. With [param cluster_id], a member
## of that cluster gone home (leashed) is walked up to and woken again.
func _fight_until(done: Callable, limit: int, cluster_id: StringName = &"") -> bool:
	_bot = func(p: Player) -> void:
		if not _threats(p).is_empty():
			_fight_bot(p)
			return
		# Nothing in reach: walk toward the nearest awake enemy, or a member
		# of the cluster being fought.
		_idle()
		var far: Enemy = _nearest_awake(p.global_position)
		if far == null and cluster_id != &"" and _region().cluster(cluster_id) != null:
			var best_d: float = INF
			for e: Enemy in _region().cluster(cluster_id).living_members():
				var d: float = e.global_position.distance_to(p.global_position)
				if d < best_d:
					best_d = d
					far = e
		if far != null:
			var to: Vector2 = far.global_position - p.global_position
			_aim = to
			_move = _away_from_doors(p.global_position, to.normalized())
	var scene: Node = _router.current_scene()
	var ok: bool = await _until(
		func() -> bool: return _wiped or _router.current_scene() != scene or done.call(), limit)
	if _router.current_scene() != scene and not _wiped:
		_note("a fight left the scene, into %s" % _router.current_scene_id)
		ok = false
	_bot = Callable()
	_idle()
	if not ok and not _wiped:
		var left: Array[String] = []
		if cluster_id != &"" and _region().cluster(cluster_id) != null:
			for e: Enemy in _region().cluster(cluster_id).living_members():
				left.append("%s at %s hp %.0f%s%s%s%s" % [e.enemy_id if &"enemy_id" in e else e.name,
					e.global_position.round(), e.health.current,
					" dormant" if e.dormant else "", " returning" if e.is_returning() else "",
					" asleep" if e.sleeping else "", "" if e.is_targetable() else " untargetable"])
		_note("fight not over after %d ticks (%s); player at %s; left: %s" % [
			limit, cluster_id, _p().global_position.round(), ", ".join(left)])
	return ok and not _wiped


func _nearest_awake(pos: Vector2) -> Enemy:
	var best: Enemy = null
	var best_d: float = INF
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		var e: Enemy = node as Enemy
		if e == null or not e.alive or e.dormant or e is LootRunner or not _region().is_ancestor_of(e):
			continue
		var d: float = pos.distance_to(e.global_position)
		if d < best_d:
			best_d = d
			best = e
	return best


## One tick of fighting the nearest threat, each hero its own way, never
## stepping into a door.
func _fight_bot(p: Player) -> void:
	_fight_tick(p)
	_move = _away_from_doors(p.global_position, _move)


## Bends [param move] away from any door within 110 px (a fight that
## drifted through one would leave the scene).
func _away_from_doors(pos: Vector2, move: Vector2) -> Vector2:
	for g: RegionGate in _region().gates():
		var off: Vector2 = pos - g.global_position
		if off.length() < 110.0:
			var push: Vector2 = off.normalized() if off.length() > 0.5 else Vector2.DOWN
			if move.dot(push) < 0.0:
				move -= push * move.dot(push)
			move += push * 0.6
	return move.limit_length(1.0)


func _fight_tick(p: Player) -> void:
	_fought = true
	var hero: StringName = p.active_hero_id()
	var slot: HeroSlot = p.party.active_slot()
	var foes: Array[Enemy] = _threats(p)
	_move = Vector2.ZERO
	_attack = false
	if foes.is_empty():
		_skill = false
		return
	var pos: Vector2 = p.global_position
	# A badly hurt hero tags out while the partner is in better shape.
	if p.party.has_partner() and p.party.swap_cd.is_ready() and _skill_hold == 0:
		var partner: HeroSlot = p.party.stowed_slot()
		if slot.health.current < slot.health.max_hp * 0.3 \
				and partner.health.current > partner.health.max_hp * 0.45:
			_swap = true
	var target: Enemy = _pick(pos, foes)
	if target == null:
		# Everything near is out of reach for now (burrowed): back off a little.
		_skill = false
		return
	var to: Vector2 = target.global_position - pos
	var dist: float = to.length()
	_aim = to
	# Out of a Heavy's slam circle.
	for e: Enemy in foes:
		if e is Heavy and (e as Heavy).heavy.state == HS.WINDUP:
			var at: Vector2 = (e as Heavy).slam_point()
			if pos.distance_to(at) < Tuning.enemy(&"heavy").slam_radius + 22.0:
				var away: Vector2 = pos - at
				if away.length() < 1.0:
					away = to.orthogonal()
				_move = away.normalized()
				_dash = (e as Heavy).heavy.windup_progress() > 0.55 and slot.dash.can_dash()
				_skill = _hero_skill(hero, slot, foes, target, dist)
				return
	var want: float = 34.0
	match hero:
		&"gunslinger":
			want = 170.0
		&"vampire":
			want = 28.0
	var radial: Vector2 = to.normalized() * clampf((dist - want) / 30.0, -1.0, 1.0)
	var tangent := Vector2.ZERO
	# Round a raised shield rather than into it.
	if target.shield != null and target.shield.absorbs(-to) and dist < 160.0:
		tangent = to.orthogonal().normalized() * _orbit
	if hero == &"gunslinger" and dist < 120.0:
		tangent = to.orthogonal().normalized() * _orbit * 0.6
	if _ticks % 240 == 0:
		_orbit = -_orbit
	_move = (radial + tangent).limit_length(1.0)
	match hero:
		&"gunslinger":
			_attack = dist < 330.0
		&"brute":
			_attack = dist < 58.0
		_:
			_attack = dist < 46.0
	_skill = _hero_skill(hero, slot, foes, target, dist)


## The nearest foe that can be hit now (a burrowed Digger cannot).
func _pick(pos: Vector2, foes: Array[Enemy]) -> Enemy:
	var best: Enemy = null
	var best_d: float = INF
	for e: Enemy in foes:
		if not e.is_targetable():
			continue
		var d: float = pos.distance_to(e.global_position)
		if d < best_d:
			best_d = d
			best = e
	return best


func _hero_skill(hero: StringName, slot: HeroSlot, foes: Array[Enemy], target: Enemy, dist: float) -> bool:
	match hero:
		&"brute":
			# The charged Shockwave on a crowd, a shield or a winding-up Heavy.
			if _skill_hold > 0:
				_skill_hold += 1
				var near: int = foes.filter(func(e: Enemy) -> bool:
					return e.global_position.distance_to(target.global_position) < 90.0).size()
				if _skill_hold > 54 and dist < 100.0 and (near >= 2 or target is Heavy or target is Shielded):
					_skill_hold = 0
					return false
				if _skill_hold > 200:
					_skill_hold = 0
					return false
				return true
			if slot.skill_cd.is_ready() and dist < 150.0:
				_skill_hold = 1
				return true
			return false
		&"gunslinger":
			_skill_hold = 0 if _skill_hold > 0 else (1 if slot.skill_cd.is_ready() and dist < 260.0 else 0)
			return _skill_hold > 0
		&"vampire":
			if _skill_hold > 0:
				_skill_hold = 0
				return false
			var hurt: bool = slot.health.current < slot.health.max_hp - 8.0
			if slot.skill_cd.is_ready() and hurt and dist < 56.0:
				_skill_hold = 1
				return true
	return false


# --- the boss bot (the chunk 13 and 15 bot, for whichever hero is active) ---

func _boss_bot(p: Player) -> void:
	if not is_instance_valid(_boss) or not _boss.alive:
		return
	var hero: StringName = p.active_hero_id()
	var slot: HeroSlot = p.party.active_slot()
	_lowest_hp = minf(_lowest_hp, slot.health.current)
	if _boss.phases.phase >= 3:
		_saw["phase3"] = true
	if p.party.has_partner() and p.party.swap_cd.is_ready() and _skill_hold == 0:
		var partner: HeroSlot = p.party.stowed_slot()
		if slot.health.current < slot.health.max_hp * 0.3 \
				and partner.health.current > partner.health.max_hp * 0.5:
			_swap = true
			_saw["swaps"] = int(_saw.get("swaps", 0)) + 1
	var pos: Vector2 = p.global_position
	var boss_pos: Vector2 = _boss.global_position
	var to_boss: Vector2 = boss_pos - pos
	var dist: float = to_boss.length()
	var st: S = _boss.phases.state
	var stats: TaxCollectorStats = Tuning.tax_collector
	_move = Vector2.ZERO
	_aim = to_boss
	_attack = false
	var dodging: bool = false
	if st == S.SLAM_TELEGRAPH and pos.distance_to(_boss.slam_point) < stats.slam_radius + 20.0:
		var away: Vector2 = pos - _boss.slam_point
		if away.length() < 1.0:
			away = to_boss.orthogonal()
		_move = away.normalized()
		dodging = true
		_dash = _boss.phases.telegraph_progress() > 0.55 and slot.dash.can_dash()
	elif st == S.FAN_TELEGRAPH and dist < 160.0:
		_move = to_boss.orthogonal().normalized() * _orbit
		dodging = true
	elif (st == S.SUCTION or st == S.SUCTION_TELEGRAPH) and dist < stats.suction_radius + 40.0:
		_move = -to_boss.normalized()
		dodging = true
	elif _arena.grid != null and _arena.grid.is_foreclosed(pos):
		_move = to_boss.normalized().rotated(0.6 * _orbit)
		dodging = true
	var add: Enemy = _nearest_add(pos, 110.0 if hero == &"gunslinger" else 70.0)
	if add != null:
		_aim = add.global_position - pos
		_attack = true
		if not dodging:
			_move = Vector2.ZERO if _aim.length() < 40.0 else _aim.normalized()
			if hero == &"gunslinger":
				_move = -_aim.normalized()
	elif not dodging:
		_move = _approach(hero, pos, to_boss, dist)
		_attack = _in_range(hero, dist)
	elif _in_range(hero, dist):
		_attack = true
	_skill = _boss_skill(hero, slot, dist, add != null)


func _approach(hero: StringName, pos: Vector2, to_boss: Vector2, dist: float) -> Vector2:
	var want: float = 200.0 if hero == &"gunslinger" else 36.0
	var radial: Vector2 = to_boss.normalized() * clampf((dist - want) / 40.0, -1.0, 1.0)
	var front: bool = _boss.ledger_up() and _boss.shield.absorbs(-to_boss)
	var tangent := Vector2.ZERO
	if front or hero == &"gunslinger":
		tangent = to_boss.orthogonal().normalized() * _orbit
		var near_wall: bool = pos.x < 72.0 or pos.x > 888.0 or pos.y < 72.0 or pos.y > 520.0
		if (near_wall and _ticks % 30 == 0) or _ticks % 600 == 0:
			_orbit = -_orbit
	return (radial + tangent).limit_length(1.0)


func _in_range(hero: StringName, dist: float) -> bool:
	match hero:
		&"gunslinger":
			return dist < 340.0
		&"brute":
			return dist < 60.0
	return dist < 48.0


func _boss_skill(hero: StringName, slot: HeroSlot, dist: float, add_near: bool) -> bool:
	match hero:
		&"brute":
			if _skill_hold > 0:
				_skill_hold += 1
				if _skill_hold > 54 and (dist < 110.0 or add_near):
					_skill_hold = 0
					return false
				return _skill_hold < 240
			if slot.skill_cd.is_ready() and (dist < 160.0 or add_near):
				_skill_hold = 1
				return true
			return false
		&"gunslinger":
			_skill_hold = 0 if _skill_hold > 0 else (1 if slot.skill_cd.is_ready() else 0)
			return _skill_hold > 0
		&"vampire":
			var hurt: bool = slot.health.current < slot.health.max_hp - 8.0
			if _skill_hold > 0:
				_skill_hold = 0
				return false
			if slot.skill_cd.is_ready() and (hurt or add_near) and dist < 56.0:
				_skill_hold = 1
				return true
	return false


func _nearest_add(pos: Vector2, within: float) -> Enemy:
	var best: Enemy = null
	var best_d: float = within
	for e: Enemy in _boss.adds:
		if not is_instance_valid(e) or not e.alive:
			continue
		var d: float = pos.distance_to(e.global_position)
		if d < best_d:
			best_d = d
			best = e
	return best


# --- the driver ---

## Every physics tick: player 1 of the current region does what the bot (if
## any) or the last intent says, one press per attack. A rig with a menu,
## a box or a ride open is held still, as in [method Player._physics_process].
func _drive() -> void:
	if _router == null or not is_instance_valid(_router):
		return
	var region: Region = _router.current_region()
	if region == null or not is_instance_valid(region) or not region.is_inside_tree():
		return
	var p: Player = region.player(1)
	if p == null or not is_instance_valid(p) or not p.is_inside_tree():
		return
	_ticks += 1
	if p.has_modal():
		p.step(DT, Vector2.ZERO, Vector2.ZERO, false)
		return
	if _bot.is_valid():
		_bot.call(p)
	_attack_toggle = not _attack_toggle
	var aim: Vector2 = _aim.normalized() if not _aim.is_zero_approx() else Vector2.ZERO
	p.step(DT, _move, aim, _dash, _swap, _attack and _attack_toggle, _skill)
	_dash = false
	_swap = false


func _idle() -> void:
	_move = Vector2.ZERO
	_aim = Vector2.ZERO
	_attack = false
	_skill = false
	_skill_hold = 0


func _on_scene_changed(scene: Node) -> void:
	var region: Region = scene as Region
	if region == null:
		return
	for p: Player in region.players():
		p.set_physics_process(false)
		if not p.wiped.is_connected(_on_wiped):
			p.wiped.connect(_on_wiped)


func _on_wiped() -> void:
	_wiped = true
	_wipes += 1
	_note("WIPE at %s in %s" % [_p().global_position.round(), _router.current_scene_id])


## After a wipe the region sends the party to the last rested Campfire
## (deferred); waits for it to settle.
func _after_wipe() -> void:
	_bot = Callable()
	_idle()
	await _frames(3)
	await _physics(3)
	for p: Player in _region().players():
		if not p.wiped.is_connected(_on_wiped):
			p.wiped.connect(_on_wiped)
		p.set_physics_process(false)
	_wiped = false


func _fast(on: bool) -> void:
	if on:
		Engine.max_physics_steps_per_frame = 64
		Engine.physics_ticks_per_second = 60 * SPEED_UP
		Engine.time_scale = float(SPEED_UP)
	else:
		Engine.physics_ticks_per_second = _old_tps
		Engine.time_scale = _old_scale
		Engine.max_physics_steps_per_frame = _old_steps


# --- on-foot actions ---

## Back in the Citadel (from camp after a Continue, or out of an interior).
func _to_citadel() -> bool:
	if _router.current_scene_id == WorldMap.CITADEL:
		return true
	if _router.current_scene_id == WorldMap.CAMP:
		return await _step_into_the_citadel_on_foot()
	return await _leave_interior()


## Out of an interior by its exit gate, on foot.
func _leave_interior() -> bool:
	var exit: RegionGate = _region().get_node_or_null("ExitGate") as RegionGate
	if exit == null:
		for g: RegionGate in _region().gates():
			exit = g
	if exit == null:
		return false
	if await _go(exit.global_position, 60 * 20) != Go.SCENE_CHANGED:
		return false
	await _physics(2)
	return _router.current_scene_id == WorldMap.CITADEL


## Walks up to [param npc] (a free tile next to it), presses Interact
## through the sensor and reads the conversation to its end.
func _talk_on_foot(npc: Talkable) -> bool:
	return not (await _talk_lines(npc)).is_empty()


func _talk_lines(npc: Talkable) -> Array[String]:
	var lines: Array[String] = []
	var spot: Vector2 = _beside(npc.global_position)
	var r: Go = await _go(spot, 60 * 120)
	if r != Go.ARRIVED:
		_note("could not reach %s (%s)" % [npc.npc_id, Go.keys()[r]])
		return lines
	await _physics(3)
	if not _p().try_interact():
		var near: Array = (_p().get_node("InteractSensor") as Area2D).get_overlapping_areas() \
			.map(func(a: Area2D) -> String: return String(a.name))
		_note("no interact at %s (player at %s, it at %s, overlapping %s)" % [npc.npc_id,
			_p().global_position.round(), npc.global_position.round(), near])
		return lines
	var box: DialogueBox = _p().modal as DialogueBox
	if box == null:
		_note("%s opened no box" % npc.npc_id)
		return lines
	lines = await _read_box(box)
	await _physics(2)
	return lines


## Reads an open box to its end (Dash shows a line, Interact advances).
func _read_box(box: DialogueBox) -> Array[String]:
	box.auto_step = false
	var lines: Array[String] = []
	if box.line != null:
		lines.append(box.full_text())
	box.line_shown.connect(func(_c: String, text: String) -> void: lines.append(text))
	var ended: Array[bool] = []
	box.finished.connect(func() -> void: ended.append(true))
	for i: int in 160:
		if not ended.is_empty():
			break
		box.press_dash()
		box.press_interact()
		await get_tree().process_frame
	assert_array(ended).override_failure_message("a conversation never ended").has_size(1)
	return lines


## A floor tile beside [param at] (below it if free), 36 px away.
func _beside(at: Vector2) -> Vector2:
	var grid: PackedByteArray = _floor(_region())
	for off: Vector2 in [Vector2(0, 36), Vector2(0, -36), Vector2(36, 0), Vector2(-36, 0)]:
		var t := Vector2i(floori((at + off).x / Region.TILE), floori((at + off).y / Region.TILE))
		var i: int = t.y * _region().cols + t.x
		if i >= 0 and i < grid.size() and grid[i] == 1:
			return at + off
	return at + Vector2(0, 36)


## Walks to the Campfire [param id] and rests there through its menu.
func _rest_at(id: StringName) -> bool:
	var menu: CampfireMenu = await _campfire_menu(id)
	if menu == null:
		return false
	menu.select_item("Rest")
	menu.choose()
	menu.choose()  # Wake at: the current phase (Slice 4 section 2)
	if _p().has_modal():
		_p().modal.call(&"close")
	assert_str(String(_gs.data.respawn_campfire)).is_equal(String(id))
	assert_bool(_party_full()).is_true()
	return true


func _campfire_menu(id: StringName) -> CampfireMenu:
	var fire: Campfire = _region().campfire(id)
	assert_object(fire).override_failure_message(String(id)).is_not_null()
	if fire == null:
		return null
	if await _go(_beside(fire.global_position), 60 * 150) != Go.ARRIVED:
		_note("could not reach the %s Campfire" % id)
		return null
	await _physics(3)
	if not _p().try_interact():
		return null
	var menu: CampfireMenu = _p().modal as CampfireMenu
	assert_object(menu).override_failure_message(String(id)).is_not_null()
	return menu


func _stop(id: StringName) -> CarriageStop:
	return _region().carriage_stop(id)


func _carriage_menu(stop_id: StringName) -> CarriageMenu:
	var coachman: Talkable = _stop(stop_id).coachman()
	if await _go(_beside(coachman.global_position), 60 * 150) != Go.ARRIVED:
		_note("could not reach the %s coachman" % stop_id)
		return null
	await _physics(3)
	if not _p().try_interact():
		return null
	var menu: CarriageMenu = _p().modal as CarriageMenu
	assert_object(menu).override_failure_message(String(stop_id)).is_not_null()
	return menu


## By carriage from [param from_stop] to the stop named [param to_name].
func _travel(from_stop: StringName, to_name: String) -> bool:
	var menu: CarriageMenu = await _carriage_menu(from_stop)
	if menu == null:
		return false
	var hp: float = _p().party.active_slot().health.current
	var respawn: StringName = _gs.data.respawn_campfire
	assert_bool(menu.select_item(to_name)).override_failure_message(to_name).is_true()
	assert_bool(menu.choose()).is_true()
	await _frames(3)
	await _physics(2)
	assert_float(_p().party.active_slot().health.current).is_equal(hp)
	assert_str(String(_gs.data.respawn_campfire)).is_equal(String(respawn))
	return true


## The unlocked Citadel stop nearest player 1.
func _nearest_unlocked_stop() -> StringName:
	var best: StringName = &""
	var best_d: float = INF
	for stop: CarriageStop in _region().carriage_stops():
		if not _gs.is_stop_unlocked(stop.stop_id):
			continue
		var d: float = stop.global_position.distance_to(_p().global_position)
		if d < best_d:
			best_d = d
			best = stop.stop_id
	return best


func _swap_to(hero: StringName) -> void:
	if _p().active_hero_id() == hero:
		return
	await _until(func() -> bool: return _p().party.swap_cd.is_ready(), 60 * 3)
	_swap = true
	await _physics(2)
	assert_str(String(_p().active_hero_id())).is_equal(String(hero))


# --- helpers ---

func _new_game_state() -> Node:
	var gs: Node = GAME_STATE.new()
	gs.configure(SaveStore.new(_dir))
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261213
	gs.set_rng(rng)
	add_child(gs)
	return gs


func _region() -> Region:
	return _router.current_region()


func _p() -> Player:
	return _region().player(1)


func _on_disk() -> SaveData:
	return SaveStore.new(_dir).read().data


func _quest_stage(id: StringName) -> int:
	return _gs.quests.state.stage(id)


## Looked up by id each time: a wipe or a door replaces the scene.
func _cluster_cleared(id: StringName) -> bool:
	var c: EncounterCluster = _region().cluster(id) if _region() != null else null
	return c != null and c.is_cleared()


func _cluster_awake(id: StringName) -> bool:
	var c: EncounterCluster = _region().cluster(id) if _region() != null else null
	return c != null and c.is_aggroed() and not c.is_cleared()


func _in_keep() -> bool:
	return _router.current_scene_id == WorldMap.CITADEL and _p().global_position.y < 720.0


func _party_full() -> bool:
	for id: StringName in _p().party_ids():
		var slot: HeroSlot = _p().slot_for(id)
		if slot.health.current < slot.health.max_hp:
			return false
	return true


func _note(line: String) -> void:
	_log.append(line)
	prints("  [main path]", line)


func _physics(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


## Waits physics ticks until [param cond] holds (at most [param limit]).
func _until(cond: Callable, limit: int) -> bool:
	for i: int in limit:
		if cond.call():
			return true
		await get_tree().physics_frame
	return bool(cond.call())
