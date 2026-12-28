extends GdUnitTestSuite
## Slice 3 chunk 15 (plan section 6, chunk 15): Lab acceptance. One Lab run
## that uses every Slice 3 system together, in the order a player would meet
## them, on real physics, with a real GameState, SceneRouter and save:
##
##  1. New Game in camp, F1 Go to Lab; the Lab Yard is visited.
##  2. The Lab Campfire: Rest, F1 Recruit Vampire, Party page: Vampire + Brute.
##  3. A dialogue quest: the Lab Clerk's kettle errand, with the shelf walked
##     into, paying 1 Core.
##  4. A mixed garlic group (ring Walker, garlic Shooter, Censer Monk) and a
##     Heavy in the Lab Street: the ring zeroes the bite, the cloud and the
##     garlic bullets reach the Vampire and never the Brute; the Vampire
##     bleeds them, the Brute staggers the Heavy mid-swing with his charged
##     Shockwave; the citizens nearby scatter and stay in their street, then
##     calm down.
##  5. A patrol woken, hurt and dragged west: it leashes, is untargetable on
##     the way home, heals and patrols again.
##  6. Carriages: two coachmen unlock their stops; Lab East to Lab West, Lab
##     West to camp, camp back to Lab East, HP kept, nothing rested.
##  7. The lift: used from the top (unlocked, ridden down), then ridden up.
##  8. The map at a carriage post: every district named, both stops, the
##     lift, the Campfire and the Tax Office.
##  9. Three stamps (Slice 4 chunk 8: from F1's +1 Stamp, through the
##     quests; the Lab's stand-in notaries are gone), the Gate Clerk takes
##     the slip, the Lab Keep gate opens, and the party walks through it to
##     the Great Tally Works door.
## 10. Rest, then the Clockwork Tax Collector beaten by the Vampire + Brute
##     party (scripted play, one press per attack, his adds, coins, suction
##     and patches on real physics): the Seal, the Core, the flag; out on
##     foot into the Citadel's Keep (chunk 16), then back to the Lab.
## 11. The Seal to the Bridge-Keeper: the bridge lowers, the party walks over
##     the stub to the Whispering Briar sign.
## 12. The Errands page is empty, and quitting and continuing restores the
##     identical save and a Lab with the gate open, the bridge down and the
##     lift unlocked.
##
## Long stretches (the fights, the leash, walks) run the engine at 600
## physics ticks per second with a time scale of 10, as the chunk 13 solo
## fights do: every tick is still exactly 1/60 s. Player 1 is driven by
## this suite through Player.step on every physics tick (its own physics
## processing is off); everything else in the region runs on its own.
## Moves between distant places are placements, as in the other Lab tests;
## the places where walking matters (the shelf, the leash, the Keep gate,
## the door, the bridge) are walked.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const DT: float = 1.0 / 60.0
const SPEED_UP: int = 10
const S := BossPhases.State
const HS := HeavyCycle.State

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

# What the street fight saw.
var _foes: Array[Enemy] = []
var _heavy: Heavy = null
var _saw: Dictionary = {}
var _lowest_hp: float = INF

# The boss fight.
var _boss: TaxCollector = null
var _arena: BossArena = null


func before() -> void:
	_old_tps = Engine.physics_ticks_per_second
	_old_scale = Engine.time_scale
	_old_steps = Engine.max_physics_steps_per_frame


func after() -> void:
	_fast(false)


func before_test() -> void:
	_dir = create_temp_dir("slice3_lab_acc_%d" % Time.get_ticks_usec())
	_host = auto_free(Node2D.new())
	add_child(_host)
	_gs = _new_game_state()
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, _host)
	add_child(_router)
	_router.scene_changed.connect(_on_scene_changed)
	get_tree().physics_frame.connect(_drive)


func after_test() -> void:
	_fast(false)
	if get_tree().physics_frame.is_connected(_drive):
		get_tree().physics_frame.disconnect(_drive)
	SaveStoreTestHelper.remove_tree(_dir)
	Tuning.load_all()


# --- the run ---

func test_one_lab_run_uses_every_slice3_system_together() -> void:
	# Each step builds on the last, so the run stops at the first failure.
	var steps: Array[Callable] = [
		_step_1_to_the_lab, _step_2_party_with_the_vampire, _step_3_dialogue_quest,
		_step_4_garlic_fight_in_the_street, _step_5_patrol_leash, _step_6_carriages,
		_step_7_lift, _step_8_map, _step_9_stamps_and_the_keep, _step_10_the_tax_collector,
		_step_11_seal_and_bridge, _step_12_errands_and_continue,
	]
	for step: Callable in steps:
		await step.call()
		if is_failure():
			prints("lab acceptance: stopped after", step.get_method())
			return


func _step_1_to_the_lab() -> void:
	_gs.new_game()
	_router.start_game()
	assert_str(String(_router.current_scene_id)).is_equal(String(WorldMap.CAMP))
	var panel: TuningPanel = _region().get_node("TuningPanel") as TuningPanel
	panel.go_to_lab()
	await _frames(3)
	assert_str(String(_router.current_scene_id)).is_equal(String(WorldMap.LAB))
	await _physics(2)
	assert_bool(_gs.data.districts_visited.has(&"lab_yard")).is_true()


func _step_2_party_with_the_vampire() -> void:
	var fire: Campfire = _region().campfire(WorldMap.LAB_CAMPFIRE)
	var menu: CampfireMenu = _campfire_menu()
	assert_array(menu.items()).is_equal(["Rest", "Party", "Map", "Ledger"])
	menu.select_item("Rest")
	menu.choose()
	menu.choose()  # Wake at: the current phase (Slice 4 section 2)
	if _p().has_modal():
		_p().modal.call(&"close")
	assert_str(String(_gs.data.respawn_campfire)).is_equal(String(WorldMap.LAB_CAMPFIRE))
	(_region().get_node("TuningPanel") as TuningPanel).recruit_vampire()
	assert_array(_gs.data.roster).contains([&"vampire"])
	menu = _campfire_menu()
	menu.select_item("Party")
	menu.choose()
	for id: StringName in [&"gunslinger", &"gunslinger", &"vampire", &"vampire"]:
		menu.select(menu.pending.recruited.find(id))
		menu.choose()
	menu.back()
	menu.back()
	assert_bool(_p().has_modal()).is_false()
	assert_array(_p().party_ids()).is_equal([&"vampire", &"brute"] as Array[StringName])
	assert_str(String(_p().active_hero_id())).is_equal("vampire")
	assert_array(_gs.data.party).is_equal([&"vampire", &"brute"] as Array[StringName])
	assert_object(fire).is_not_null()


func _step_3_dialogue_quest() -> void:
	var clerk: Talkable = _region().get_node("LabClerk") as Talkable
	var lines: Array[String] = await _talk(clerk)
	assert_array(lines).is_not_empty()
	assert_int(_gs.quests.state.stage(&"quest_lab_errand")).is_equal(1)
	# Walk into the shelf.
	var shelf: QuestArea = _region().get_node("LabShelf") as QuestArea
	_place(shelf.global_position + Vector2(0, 120))
	assert_bool(await _walk_to(shelf.global_position, 240)).is_true()
	await _physics(3)
	assert_array(_gs.data.key_items).contains([&"lab_kettle"])
	await _talk(clerk)
	assert_bool(_gs.quests.state.is_done(&"quest_lab_errand")).is_true()
	assert_int(_gs.wallet().cores).is_equal(1)
	assert_array(_gs.data.key_items).not_contains([&"lab_kettle"])


func _step_4_garlic_fight_in_the_street() -> void:
	var street: Rect2 = _district(&"lab_street").world_rect()
	_place(Vector2(900, 900))
	var panel: TuningPanel = _region().get_node("TuningPanel") as TuningPanel
	_foes = panel.spawn_garlic_group()
	_heavy = panel.spawn_heavy()
	assert_int(_foes.size()).is_equal(3)
	assert_object(_heavy).is_not_null()
	var ring_walker: Enemy = _foes[0]
	var shooter: Enemy = _foes[1]
	var monk: Enemy = _foes[2]
	assert_bool(shooter is Shooter).is_true()
	assert_bool(monk is GarlicCenserMonk).is_true()
	_foes.append(_heavy)
	_saw = {}
	_heavy.heavy.stagger_started.connect(
		func(interrupted: bool) -> void: _saw["stagger"] = interrupted)
	var p: Player = _p()

	# The citizens near the enemies scatter (before any hit lands, which
	# would alarm them too).
	await _physics(2)
	var near: int = 0
	for c: Citizen in _citizens():
		var threatened: bool = _foes.any(func(e: Enemy) -> bool:
			return c.global_position.distance_to(e.global_position) <= 200.0)
		if threatened:
			assert_bool(c.is_scattering()).override_failure_message(c.name).is_true()
			near += 1
	assert_int(near).is_greater_equal(1)

	# The ring: inside it the bite lands but heals nothing; the Brute would
	# not feel it: inside it the bite lands but heals
	# nothing; the Brute would not feel it.
	_place(ring_walker.global_position + Vector2(-40, 0))
	p.refresh_garlic()
	assert_array(p.garlic_effects()).contains([GarlicRules.EFFECT_RING])
	assert_array(p.garlic.effects(&"brute")).is_empty()
	p.party.active_slot().health.damage(30.0)
	var hp: float = p.party.active_slot().health.current
	var ring_hp: float = ring_walker.health.current
	var kit: VampireKit = p.active_kit() as VampireKit
	assert_float(kit.try_bite(Vector2.RIGHT)).is_equal(0.0)
	assert_float(p.party.active_slot().health.current).is_equal(hp)
	assert_float(ring_walker.health.current).is_less(ring_hp)
	# The censer cloud.
	_place(monk.global_position + Vector2(-50, 0))
	p.refresh_garlic()
	assert_array(p.garlic_effects()).contains([GarlicRules.EFFECT_CENSER])
	assert_array(p.garlic.effects(&"brute")).is_empty()
	_place(Vector2(900, 900))
	p.refresh_garlic()
	assert_array(p.garlic_effects()).is_empty()

	# The fight: the Vampire takes the garlic group, then the Brute the Heavy.
	_lowest_hp = INF
	_wiped = false
	_skill_hold = 0
	_saw["citizen_left_street"] = false
	_saw["max_scattering"] = near
	_bot = _street_bot
	_fast(true)
	var done: bool = await _until(func() -> bool: return _all_dead(_foes) or _wiped, 60 * 120)
	_fast(false)
	_bot = Callable()
	_idle()
	prints("lab acceptance: street fight", "done" if done else "NOT DONE",
		"lowest HP %.0f" % _lowest_hp, _saw)
	assert_bool(done).is_true()
	assert_bool(_wiped).is_false()
	assert_bool(_saw.get("bled", false)).override_failure_message("no bleed applied").is_true()
	assert_bool(_saw.get("bullets", false)).override_failure_message("no garlic bullet landed").is_true()
	assert_bool(_saw.has("stagger")).override_failure_message("the Heavy was never staggered").is_true()
	assert_bool(_saw.get("stagger", false)).override_failure_message("the stagger did not interrupt a wind-up").is_true()
	assert_bool(_saw.get("citizen_left_street", false)).is_false()
	assert_str(String(_p().active_hero_id())).is_equal("brute")
	# The rings and clouds went with their carriers.
	_p().refresh_garlic()
	assert_bool(_p().garlic.in_ring or _p().garlic.in_cloud).is_false()
	# Calm again after 3 s with no threat.
	await _physics(60 * 4)
	for c: Citizen in _citizens():
		assert_bool(c.is_scattering()).is_false()
		assert_bool(street.grow(1.0).has_point(c.global_position)).is_true()
	assert_bool(_gs.data.districts_visited.has(&"lab_street")).is_true()
	# Back to the Vampire for the rest of the run.
	await _swap_to(&"vampire")


func _step_5_patrol_leash() -> void:
	var panel: TuningPanel = _region().get_node("TuningPanel") as TuningPanel
	var patrol: EncounterCluster = panel.spawn_patrol()
	assert_object(patrol).is_not_null()
	await _physics(2)
	assert_bool(patrol.is_aggroed()).is_false()
	var lead: Enemy = patrol.members[0]
	# Wake it and land a claw on one member.
	_place(lead.global_position + Vector2(0, 150))
	assert_bool(await _until(func() -> bool: return patrol.is_aggroed(), 120)).is_true()
	_bot = func(pl: Player) -> void:
		var to: Vector2 = lead.global_position - pl.global_position
		_aim = to
		_move = to.normalized() if to.length() > 28.0 else Vector2.ZERO
		_attack = to.length() < 44.0
	assert_bool(await _until(func() -> bool: return lead.health.current < lead.health.max_hp, 240)).is_true()
	_bot = Callable()
	_idle()
	# Run west into the Lab Yard and wait there.
	_fast(true)
	assert_bool(await _walk_to(Vector2(lead.global_position.x, 600), 60)).is_true()
	assert_bool(await _walk_to(Vector2(420, 600), 60 * 12)).is_true()
	var leashed: bool = await _until(
		func() -> bool: return is_instance_valid(lead) and lead.is_returning(), 60 * 40)
	assert_bool(leashed).override_failure_message("the patrol never leashed").is_true()
	if not leashed:
		_fast(false)
		return
	assert_float(lead.global_position.distance_to(lead.home_point())) \
		.is_greater(Tuning.globals.leash_radius - 4.0)
	assert_bool(lead.is_targetable()).is_false()
	var home: bool = await _until(
		func() -> bool: return patrol.living_members().all(func(e: Enemy) -> bool: return not e.is_returning()),
		60 * 40)
	assert_bool(home).is_true()
	_fast(false)
	assert_float(lead.health.current).is_equal(lead.health.max_hp)
	assert_bool(lead.is_targetable()).is_true()
	assert_bool(patrol.is_aggroed()).is_false()
	assert_float(absf(lead.global_position.x - 1600.0)).is_less(2.0)
	var before: Vector2 = lead.global_position
	await _physics(30)
	assert_bool(lead.global_position.is_equal_approx(before)).override_failure_message("not patrolling").is_false()


func _step_6_carriages() -> void:
	var west: CarriageStop = _region().carriage_stop(WorldMap.LAB_WEST_STOP)
	var east: CarriageStop = _region().carriage_stop(WorldMap.LAB_EAST_STOP)
	await _talk(west.coachman())
	await _talk(east.coachman())
	assert_array(_gs.data.carriage_stops_unlocked) \
		.contains([WorldMap.LAB_WEST_STOP, WorldMap.LAB_EAST_STOP])
	_p().take_damage(10.0)
	var hp: float = _hp()
	var respawn: StringName = _gs.data.respawn_campfire
	# Lab East to Lab West.
	var menu: CarriageMenu = await _carriage_menu(east)
	assert_bool(menu.select_item("Lab West")).is_true()
	assert_bool(menu.choose()).is_true()
	await _frames(3)
	assert_vector(_p().global_position) \
		.is_equal(_region().spawn_marker(&"lab_west_stop").position_for(1))
	# Lab West to camp.
	menu = await _carriage_menu(_region().carriage_stop(WorldMap.LAB_WEST_STOP))
	assert_bool(menu.select_item("Camp")).is_true()
	assert_bool(menu.choose()).is_true()
	await _frames(3)
	assert_str(String(_router.current_scene_id)).is_equal(String(WorldMap.CAMP))
	# Camp back to Lab East.
	menu = await _carriage_menu(_region().carriage_stop(WorldMap.CAMP_STOP))
	assert_bool(menu.select_item("Lab East")).is_true()
	assert_bool(menu.choose()).is_true()
	await _frames(3)
	assert_str(String(_router.current_scene_id)).is_equal(String(WorldMap.LAB))
	assert_vector(_p().global_position) \
		.is_equal(_region().spawn_marker(&"lab_east_stop").position_for(1))
	assert_float(_hp()).is_equal(hp)
	assert_str(String(_gs.data.respawn_campfire)).is_equal(String(respawn))
	assert_array(_p().party_ids()).is_equal([&"vampire", &"brute"] as Array[StringName])


func _step_7_lift() -> void:
	var lift: TravelShortcut = _region().shortcuts()[0]
	assert_bool(lift.is_unlocked()).is_false()
	_place(lift.top_position() + Vector2(0, 8))
	await _physics(3)
	assert_bool(_p().try_interact()).is_true()
	assert_bool(_p().modal is ShortcutRide).is_true()
	assert_bool(lift.is_unlocked()).is_true()
	assert_bool(await _until(func() -> bool: return not _p().has_modal(), 60 * 5)).is_true()
	assert_vector(_p().global_position).is_equal(lift.bottom_position())
	await _physics(3)
	assert_bool(_p().try_interact()).is_true()
	assert_bool(_p().modal is ShortcutRide).is_true()
	assert_bool(await _until(func() -> bool: return not _p().has_modal(), 60 * 5)).is_true()
	assert_vector(_p().global_position).is_equal(lift.top_position())
	assert_bool(_gs.data.flag(lift.flag_id)).is_true()
	assert_bool(_gs.data.districts_visited.has(&"lab_heights")).is_true()


func _step_8_map() -> void:
	var post: MapPost = _region().carriage_stop(WorldMap.LAB_EAST_STOP).map_post()
	_place(post.global_position + Vector2(0, 16))
	var view: MapView = post.interact(_p())
	assert_object(view).is_not_null()
	assert_array(view.model.district_labels()) \
		.contains_exactly_in_any_order(["Lab Yard", "Lab Street", "Lab Heights"])
	assert_array(_marker_ids(view.model, MapModel.Kind.STOP)) \
		.contains_exactly_in_any_order([WorldMap.LAB_WEST_STOP, WorldMap.LAB_EAST_STOP])
	assert_array(_marker_ids(view.model, MapModel.Kind.CAMPFIRE)).is_equal([WorldMap.LAB_CAMPFIRE])
	assert_int(view.model.markers_of(MapModel.Kind.SHORTCUT).size()).is_equal(1)
	assert_int(view.model.markers_of(MapModel.Kind.TAX_OFFICE).size()).is_equal(1)
	assert_vector(view.you_are_here()).is_equal(_p().global_position)
	view.close()
	assert_bool(_p().has_modal()).is_false()


func _step_9_stamps_and_the_keep() -> void:
	var gate: TaxOfficeGate = _region().get_node("LabKeepGate") as TaxOfficeGate
	assert_bool(gate.is_open()).is_false()
	var panel: TuningPanel = _region().get_node("TuningPanel") as TuningPanel
	for i: int in 3:
		panel.add_stamp()
	assert_int(_gs.data.stamps.size()).is_equal(3)
	assert_array(_gs.data.key_items).contains([&"appointment_slip"])
	var lines: Array[String] = await _talk(_region().get_node("LabGateClerk") as Talkable)
	assert_str(lines[0]).contains("Three stamps")
	assert_bool(_gs.data.flag(&"appointment_kept")).is_true()
	assert_array(_gs.data.key_items).not_contains([&"appointment_slip"])
	await _physics(3)
	assert_bool(gate.is_open()).is_true()
	assert_bool(_wall_at(gate.global_position)).is_false()
	# Rest before the boss: the whole roster is healed.
	_p().party.active_slot().health.damage(20.0)
	_p().slot_for(&"brute").health.damage(40.0)
	var menu: CampfireMenu = _campfire_menu()
	menu.select_item("Rest")
	menu.choose()
	menu.choose()  # Wake at: the current phase (Slice 4 section 2)
	if _p().has_modal():
		_p().modal.call(&"close")
	assert_float(_p().slot_for(&"vampire").health.current).is_equal(_p().slot_for(&"vampire").health.max_hp)
	assert_float(_p().slot_for(&"brute").health.current).is_equal(_p().slot_for(&"brute").health.max_hp)
	assert_float(_p().slot_for(&"gunslinger").health.current) \
		.is_equal(_p().slot_for(&"gunslinger").health.max_hp)
	# Through the open gate to the Great Tally Works door, on foot.
	var door: RegionGate = _region().get_node("TallyWorksDoor") as RegionGate
	_place(gate.global_position + Vector2(0, 90))
	_fast(true)
	# Round the clerk, who stands before the gate and is solid.
	assert_bool(await _walk_to(gate.global_position + Vector2(36, 60), 60 * 2)).is_true()
	assert_bool(await _walk_to(gate.global_position + Vector2(0, 30), 60 * 2)).is_true()
	await _walk_to(Vector2(gate.global_position.x, door.global_position.y), 60 * 5)
	var arrived: bool = await _until(
		func() -> bool: return _router.current_scene_id == WorldMap.GREAT_TALLY_WORKS, 60)
	_fast(false)
	assert_bool(arrived).is_true()


func _step_10_the_tax_collector() -> void:
	var region: Region = _region()
	_boss = region.get_node("TaxCollector") as TaxCollector
	_arena = region.get_node("BossArena") as BossArena
	assert_object(_boss).is_not_null()
	assert_bool(_boss.dormant).is_true()
	_wiped = false
	_skill_hold = 0
	_lowest_hp = INF
	_saw = {}
	var start_ticks: int = _ticks
	_bot = _boss_bot
	_fast(true)
	var over: bool = await _until(
		func() -> bool: return _wiped or not is_instance_valid(_boss) or not _boss.alive, 5 * 60 * 60)
	_bot = Callable()
	_idle()
	var seconds: float = float(_ticks - start_ticks) * DT
	prints("lab acceptance: boss", "won" if over and not _wiped else "LOST",
		"in %.1f s" % seconds, "lowest HP %.0f" % _lowest_hp, _saw)
	assert_bool(over).is_true()
	assert_bool(_wiped).is_false()
	assert_bool(_saw.get("phase3", false)).is_true()
	assert_bool(_gs.has_key_item(BossArena.SEAL)).is_true()
	assert_bool(_gs.data.flag(BossArena.DEFEATED_FLAG)).is_true()
	await _physics(3)
	assert_bool(_arena.doors_locked()).is_false()
	# Out through the arena's door, on foot (the Core on the floor is swept
	# into the wallet on the way out).
	var exit: RegionGate = region.get_node("ExitGate") as RegionGate
	await _walk_to(exit.global_position, 60 * 10)
	# Since chunk 16 the arena's door opens into the Citadel's Keep; the run
	# goes back to the Lab from there (F1's Go to Lab, a placement).
	var back: bool = await _until(func() -> bool: return _router.current_scene_id == WorldMap.CITADEL, 120)
	_fast(false)
	assert_bool(back).is_true()
	assert_int(_gs.wallet().cores).is_equal(2)
	assert_vector(_p().global_position) \
		.is_equal(_region().spawn_marker(WorldMap.KEEP_TALLY_SPAWN).global_position)
	_router.go_to(WorldMap.LAB, &"lab_keep")


func _step_11_seal_and_bridge() -> void:
	var bridge: Drawbridge = _region().get_node("LabDrawbridge") as Drawbridge
	var keeper: Talkable = _region().get_node("LabBridgeKeeper") as Talkable
	assert_bool(bridge.is_blocking()).is_true()
	var lines: Array[String] = await _talk(keeper)
	assert_str(lines[0]).contains("Foreclosure Seal")
	assert_bool(_gs.has_key_item(BossArena.SEAL)).is_false()
	assert_bool(_gs.data.flag(Drawbridge.CITADEL_FLAG)).is_true()
	assert_bool(await _until(func() -> bool: return bridge.is_lowered(), 60 * 4)).is_true()
	assert_bool(bridge.notice_void()).is_true()
	# Over the bridge and the stub to the sign, on foot.
	var sign_post: Signpost = _region().get_node("BriarSign") as Signpost
	_place(bridge.global_position + Vector2(-90, 0))
	_fast(true)
	var reached: bool = await _walk_to(sign_post.global_position + Vector2(-40, 0), 60 * 8)
	_fast(false)
	assert_bool(reached).is_true()
	await _frames(2)
	assert_bool(sign_post.label_shown).is_true()


func _step_12_errands_and_continue() -> void:
	var fire: Campfire = _region().campfire(WorldMap.LAB_CAMPFIRE)
	_place(fire.global_position + Vector2(0, 24))
	var menu: CampfireMenu = _campfire_menu()
	menu.select_item("Ledger")
	menu.choose()
	menu.select_item(CampfireMenu.ERRANDS_PAGE)
	menu.choose()
	assert_array(menu.info_lines()).is_equal([QuestRules.NO_ERRANDS])
	menu.close()
	for q: StringName in [&"quest_lab_errand", &"quest_appointment", &"quest_bridge_seal"]:
		assert_bool(_gs.quests.state.is_done(q)).override_failure_message(String(q)).is_true()
	# Quit, then Continue.
	_gs.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	_region().propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
	var saved: Dictionary = SaveCodec.to_dict(_gs.data)
	assert_object(SaveCodec.to_dict(SaveStore.new(_dir).read().data)).is_equal(saved)
	_gs.end_game()
	_gs.queue_free()
	_gs = _new_game_state()
	assert_bool(_gs.continue_game()).is_true()
	_router.configure(_gs, _host)
	_router.start_game()
	assert_object(SaveCodec.to_dict(_gs.data)).is_equal(saved)
	assert_str(String(_router.current_scene_id)).is_equal(String(WorldMap.LAB))
	assert_array(_p().party_ids()).is_equal([&"vampire", &"brute"] as Array[StringName])
	assert_array(_gs.data.roster).contains([&"brute", &"gunslinger", &"vampire"])
	assert_int(_gs.data.stamps.size()).is_equal(3)
	assert_int(_gs.wallet().cores).is_equal(2)
	# The Keep counts too if a physics tick ran there on the way back.
	var lab_districts: Array[StringName] = _gs.data.districts_visited.filter(
		func(id: StringName) -> bool: return id != &"keep")
	assert_array(lab_districts) \
		.contains_exactly_in_any_order([&"lab_yard", &"lab_street", &"lab_heights"])
	assert_array(_gs.data.carriage_stops_unlocked) \
		.contains_exactly_in_any_order([WorldMap.CAMP_STOP, WorldMap.LAB_WEST_STOP, WorldMap.LAB_EAST_STOP])
	await _physics(3)
	var gate: TaxOfficeGate = _region().get_node("LabKeepGate") as TaxOfficeGate
	assert_bool(gate.is_open()).is_true()
	assert_bool(_wall_at(gate.global_position)).is_false()
	var bridge: Drawbridge = _region().get_node("LabDrawbridge") as Drawbridge
	assert_bool(bridge.is_lowered()).is_true()
	assert_bool(_wall_at(bridge.global_position)).is_false()
	assert_bool(_region().shortcuts()[0].is_unlocked()).is_true()
	# The arena holds only his ledger now.
	_router.go_to(WorldMap.GREAT_TALLY_WORKS, WorldMap.TALLY_WORKS_DOOR_SPAWN)
	await _physics(2)
	assert_object(_region().get_node_or_null("TaxCollector")).is_null()
	assert_bool((_region().get_node("Ledger") as BossLedger).shown).is_true()


# --- the street fight bot ---

## The Vampire takes the Walker, the Monk and the Shooter (claws, a bite
## when hurt), stepping out of the Heavy's slam circle; then the party swaps
## and the Brute charges his Shockwave and lets it go on the Heavy while it
## winds up, then punches it down.
func _street_bot(p: Player) -> void:
	var hero: StringName = p.active_hero_id()
	var slot: HeroSlot = p.party.active_slot()
	_lowest_hp = minf(_lowest_hp, slot.health.current)
	if p.garlic_effects().has(GarlicRules.EFFECT_BULLETS):
		_saw["bullets"] = true
	var street: Rect2 = _district(&"lab_street").world_rect().grow(1.0)
	var scattering: int = 0
	for c: Citizen in _citizens():
		if not street.has_point(c.global_position):
			_saw["citizen_left_street"] = true
		if c.is_scattering():
			scattering += 1
	_saw["max_scattering"] = maxi(int(_saw.get("max_scattering", 0)), scattering)
	for e: Enemy in _foes:
		if is_instance_valid(e) and e.alive and e.bleed_stacks() > 0:
			_saw["bled"] = true
	_move = Vector2.ZERO
	_attack = false
	_skill = false
	var pos: Vector2 = p.global_position
	var heavy_up: bool = is_instance_valid(_heavy) and _heavy.alive
	var others: Array[Enemy] = _alive(_foes.filter(func(e: Enemy) -> bool: return e != _heavy))
	if others.is_empty() and hero == &"vampire" and p.party.has_partner() and p.party.swap_cd.is_ready():
		_swap = true
		return
	var target: Enemy = null
	if hero == &"brute" and heavy_up:
		target = _heavy
	elif not others.is_empty():
		target = _nearest(pos, others)
	elif heavy_up:
		target = _heavy
	if target == null:
		return
	var to: Vector2 = target.global_position - pos
	var dist: float = to.length()
	_aim = to
	# The Brute lets the charged wave go on a winding-up Heavy.
	if hero == &"brute" and target == _heavy:
		var winding: bool = _heavy.heavy.state == HS.WINDUP
		if _skill_hold > 0:
			_skill_hold += 1
			if _skill_hold > 54 and winding and dist < 100.0:
				_skill_hold = 0
				_skill = false
				return
			_skill = true
			_move = to.normalized() * (1.0 if dist > 70.0 else 0.0)
			if winding and pos.distance_to(_heavy.slam_point()) < Tuning.enemy(&"heavy").slam_radius + 16.0 \
					and _skill_hold <= 54:
				_move = (pos - _heavy.slam_point()).normalized()
			return
		if not _saw.has("stagger") and slot.skill_cd.is_ready():
			_skill_hold = 1
			_skill = true
			return
	# Out of a Heavy slam circle.
	if heavy_up and _heavy.heavy.state == HS.WINDUP \
			and pos.distance_to(_heavy.slam_point()) < Tuning.enemy(&"heavy").slam_radius + 20.0:
		var away: Vector2 = pos - _heavy.slam_point()
		if away.length() < 1.0:
			away = to.orthogonal()
		_move = away.normalized()
		_dash = _heavy.heavy.windup_progress() > 0.6 and slot.dash.can_dash()
		return
	_move = to.normalized() if dist > 30.0 else Vector2.ZERO
	_attack = dist < 46.0
	if hero == &"vampire" and slot.skill_cd.is_ready() and dist < 56.0 \
			and slot.health.current < slot.health.max_hp - 10.0 and _skill_hold == 0:
		_skill_hold = 1
		_skill = true
	elif hero == &"vampire" and _skill_hold > 0:
		_skill_hold = 0


# --- the boss bot (the chunk 13 solo bot, for whichever hero is active) ---

func _boss_bot(p: Player) -> void:
	if not is_instance_valid(_boss) or not _boss.alive:
		return
	var hero: StringName = p.active_hero_id()
	var slot: HeroSlot = p.party.active_slot()
	_lowest_hp = minf(_lowest_hp, slot.health.current)
	if _boss.phases.phase >= 3:
		_saw["phase3"] = true
	if _arena.is_fighting():
		_saw["fought"] = true
	# A badly hurt hero tags out while the partner is in better shape.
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


func _fast(on: bool) -> void:
	if on:
		Engine.max_physics_steps_per_frame = 64
		Engine.physics_ticks_per_second = 60 * SPEED_UP
		Engine.time_scale = float(SPEED_UP)
	else:
		Engine.physics_ticks_per_second = _old_tps
		Engine.time_scale = _old_scale
		Engine.max_physics_steps_per_frame = _old_steps


# --- helpers ---

func _new_game_state() -> Node:
	var gs: Node = GAME_STATE.new()
	gs.configure(SaveStore.new(_dir))
	add_child(gs)
	return gs


func _region() -> Region:
	return _router.current_region()


func _p() -> Player:
	return _region().player(1)


func _hp() -> float:
	return _p().party.active_slot().health.current


func _place(at: Vector2) -> void:
	_p().global_position = at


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


## Walks player 1 straight at [param target] until within 6 px (at most
## [param limit] ticks). A walk through a door stops in the doorway: it
## ends (false) as soon as the scene changes.
func _walk_to(target: Vector2, limit: int) -> bool:
	var scene_id: StringName = _router.current_scene_id
	_bot = func(pl: Player) -> void:
		if _router.current_scene_id != scene_id:
			_idle()
			return
		var to: Vector2 = target - pl.global_position
		_aim = to
		_move = to.normalized() if to.length() > 4.0 else Vector2.ZERO
	var ok: bool = await _until(
		func() -> bool:
			return _router.current_scene_id != scene_id \
				or _p().global_position.distance_to(target) <= 6.0,
		limit)
	_bot = Callable()
	_idle()
	return ok and _router.current_scene_id == scene_id


func _swap_to(hero: StringName) -> void:
	if _p().active_hero_id() == hero:
		return
	await _until(func() -> bool: return _p().party.swap_cd.is_ready(), 60 * 3)
	_swap = true
	await _physics(2)
	assert_str(String(_p().active_hero_id())).is_equal(String(hero))


## Walks up to [param npc], interacts through the sensor and reads the
## conversation to its end. Returns the lines shown.
func _talk(npc: Talkable) -> Array[String]:
	_place(npc.global_position + Vector2(0, 24))
	await _physics(3)
	assert_bool(_p().try_interact()).override_failure_message(String(npc.npc_id)).is_true()
	var box: DialogueBox = _p().modal as DialogueBox
	assert_object(box).override_failure_message(String(npc.npc_id)).is_not_null()
	var lines: Array[String] = []
	if box == null:
		return lines
	box.auto_step = false
	if box.line != null:
		lines.append(box.full_text())
	box.line_shown.connect(func(_c: String, text: String) -> void: lines.append(text))
	var ended: Array[bool] = []
	box.finished.connect(func() -> void: ended.append(true))
	for i: int in 80:
		if not ended.is_empty():
			break
		box.press_dash()
		box.press_interact()
		await get_tree().process_frame
	assert_array(ended).override_failure_message(String(npc.npc_id)).has_size(1)
	return lines


func _carriage_menu(stop: CarriageStop) -> CarriageMenu:
	_place(stop.coachman().global_position + Vector2(0, 24))
	await _physics(3)
	assert_bool(_p().try_interact()).is_true()
	var menu: CarriageMenu = _p().modal as CarriageMenu
	assert_object(menu).is_not_null()
	return menu


func _campfire_menu() -> CampfireMenu:
	var fire: Campfire = _region().campfire(WorldMap.LAB_CAMPFIRE)
	_place(fire.global_position + Vector2(0, 24))
	fire.interact(_p())
	var menu: CampfireMenu = _p().modal as CampfireMenu
	assert_object(menu).is_not_null()
	return menu


func _district(id: StringName) -> District:
	for d: District in _region().districts():
		if d.district_id == id:
			return d
	return null


func _citizens() -> Array[Citizen]:
	var out: Array[Citizen] = []
	for node: Node in get_tree().get_nodes_in_group(&"citizens"):
		if node is Citizen and _region().is_ancestor_of(node):
			out.append(node as Citizen)
	return out


func _marker_ids(m: MapModel, kind: int) -> Array[StringName]:
	var out: Array[StringName] = []
	for mk: MapModel.Marker in m.markers_of(kind):
		out.append(mk.id)
	return out


func _alive(list: Array) -> Array[Enemy]:
	var out: Array[Enemy] = []
	for e: Variant in list:
		if is_instance_valid(e) and (e as Enemy).alive:
			out.append(e as Enemy)
	return out


func _all_dead(list: Array) -> bool:
	return _alive(list).is_empty()


func _nearest(pos: Vector2, list: Array[Enemy]) -> Enemy:
	var best: Enemy = null
	var best_d: float = INF
	for e: Enemy in list:
		var d: float = pos.distance_to(e.global_position)
		if d < best_d:
			best_d = d
			best = e
	return best


## True when a world body covers [param at].
func _wall_at(at: Vector2) -> bool:
	var q := PhysicsPointQueryParameters2D.new()
	q.position = at
	q.collision_mask = CollisionLayers.WORLD
	q.collide_with_bodies = true
	q.collide_with_areas = false
	return not _region().get_world_2d().direct_space_state.intersect_point(q).is_empty()
