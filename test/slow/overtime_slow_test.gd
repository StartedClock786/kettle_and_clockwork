extends GdUnitTestSuite
## Slice 4 chunk 15 (plan sections 4.1, 4.4, 4.8 quest 10, chunk 15 tests):
## *Overtime* in the real scenes, through the scene router and real talks
## (each test loads the Citadel, so they live in test/slow).
##
## - The whole quest: Pettibone on the Grand Stair (his croak before the
##   Engineer; the offer once the stand-in is recruited), up to the Great
##   Tally Works, the hatch, through its gate into the bell train, the
##   three repairs with the pretend Engineer (the first touch wakes the
##   Sentries), back down and out, Pettibone again: the Kettle tune, 1 Core.
##   Then he sleeps on his bench and the Tally's bells call the phase.
## - Quit and continue mid-repairs: the bell train loads with the repairs
##   made still made, the others open and the three Sentries back, dormant.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	_dir = create_temp_dir("overtime_slow_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	_host = auto_free(Node2D.new())
	add_child(_host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, _host)
	add_child(_router)


func after_test() -> void:
	_gs.pretend_hero = &""
	SaveStoreTestHelper.remove_tree(_dir)
	Tuning.load_all()


func _region() -> Region:
	return _router.current_region()


func _p() -> Player:
	return _region().player(1)


func _crier() -> Crier:
	return _region().get_node("Pettibone") as Crier


## Talks with [param who] to the end through the real dialogue box, taking
## response [param pick] at a choice. Returns every line seen.
func _talk(who: Talkable, pick: int = 0) -> Array[String]:
	_p().global_position = who.global_position + Vector2(0, 24)
	var box: DialogueBox = who.interact(_p())
	assert_object(box).is_not_null()
	var seen: Array[String] = []
	var guard: int = 0
	while is_instance_valid(box) and box.is_open() and guard < 400:
		guard += 1
		if box.is_loading() or box.line == null:
			await get_tree().process_frame
			continue
		var l: String = "%s: %s" % [box.line.character, box.line.text]
		if seen.is_empty() or seen[-1] != l:
			seen.append(l)
		if box.is_choosing():
			box.select(pick)
		box.press_interact()
		await get_tree().process_frame
	assert_bool(is_instance_valid(box) and box.is_open()).is_false()
	await get_tree().process_frame
	return seen


func _stage() -> int:
	return QuestState.new(_gs.data.quests).stage(Overtime.QUEST)


func _go(scene: StringName, spawn: StringName) -> Region:
	_router.go_to(scene, spawn)
	await get_tree().process_frame
	await get_tree().physics_frame
	return _region()


func _new_game_after_the_boss() -> void:
	_gs.new_game()
	_gs.data.set_flag(QuestGate.BOSS_FLAG, true)
	_router.start_game()


func test_the_whole_quest_through_the_real_scenes() -> void:
	_new_game_after_the_boss()
	await _go(WorldMap.CITADEL, WorldMap.CITADEL_ENTRY_SPAWN)
	var c: Crier = _crier()
	c.auto_step = false
	c.refresh()
	assert_bool(c.shown).is_true()
	# Before the Engineer: he only croaks the hours.
	var croak: Array[String] = await _talk(c)
	assert_str(croak[0]).starts_with("Pettibone: Daaay")
	assert_int(_stage()).is_equal(-1)
	# The stand-in Engineer: the offer starts it.
	_gs.data.set_flag(QuestGate.standin_flag(&"engineer"), true)
	var offer: Array[String] = await _talk(c)
	assert_bool(offer.any(func(l: String) -> bool: return l.contains("Lovely bells"))).is_true()
	assert_int(_stage()).is_equal(Overtime.HATCH_STAGE)
	# Up to the Works: the hatch, shut until read.
	await _go(WorldMap.GREAT_TALLY_WORKS, WorldMap.TALLY_WORKS_DOOR_SPAWN)
	var hatch: TallyHatch = _region().get_node("TallyHatch") as TallyHatch
	var gate: RegionGate = _region().get_node("BellTrainGate") as RegionGate
	assert_bool(gate.monitoring).is_false()
	await _talk(hatch)
	assert_int(_stage()).is_equal(Overtime.REPAIRS_STAGE)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_bool(hatch.open).is_true()
	assert_bool(gate.monitoring).is_true()
	# Through the gate into the bell train.
	gate.entered_by.emit(_p())
	for i: int in 4:
		await get_tree().process_frame
	assert_str(String(_region().region_id)).is_equal("bell_train")
	var bells: BellTrain = _region().get_node("BellTrain") as BellTrain
	var sentries: Array[ClockworkSentry] = bells.sentries()
	assert_array(sentries).has_size(3)
	for s: ClockworkSentry in sentries:
		s.set_physics_process(false)
		assert_bool(s.dormant).is_true()
	# The pretend Engineer makes the three repairs; the first touch wakes them.
	_gs.pretend_hero = &"engineer"
	_gs.quests.gate.pretend_hero = &"engineer"
	for n: String in ["Escapement", "HammerLine", "DriveWheel"]:
		var r: BellRepair = _region().get_node(n) as BellRepair
		_p().global_position = r.global_position + Vector2(0, 30)
		assert_bool(r.interact(_p())).is_true()
		for s: ClockworkSentry in sentries:
			if is_instance_valid(s):
				assert_bool(s.dormant).is_false()
	assert_int(_stage()).is_equal(Overtime.RETURN_STAGE)
	assert_bool(bells.rang).is_true()
	_gs.pretend_hero = &""
	_gs.quests.gate.pretend_hero = &""
	# Back down through the Works, out, and to Pettibone.
	(_region().get_node("ExitGate") as RegionGate).entered_by.emit(_p())
	for i: int in 4:
		await get_tree().process_frame
	assert_str(String(_region().region_id)).is_equal("great_tally_works")
	assert_vector(_p().global_position).is_equal(
		_region().spawn_marker(WorldMap.TALLY_HATCH_SPAWN).global_position)
	await _go(WorldMap.CITADEL, WorldMap.CITADEL_ENTRY_SPAWN)
	c = _crier()
	c.auto_step = false
	var cores: int = _gs.data.wallet.cores
	var end: Array[String] = await _talk(c, 1)
	assert_bool(end.any(func(l: String) -> bool: return l.contains("camp song"))).is_true()
	assert_bool(QuestState.new(_gs.data.quests).is_done(Overtime.QUEST)).is_true()
	assert_int(_gs.data.wallet.cores).is_equal(cores + 1)
	assert_str(String(Overtime.chime(_gs.data))).is_equal("kettle")
	# He sleeps on his bench; the bells call the phase.
	c.refresh()
	assert_bool(c.asleep).is_true()
	assert_vector(c.global_position).is_equal(c.bench)
	_gs.set_phase(DayPhase.NIGHT)
	assert_int(c.bongs).is_equal(1)
	assert_int(c.calls).is_equal(0)


func test_quit_and_continue_mid_repairs_keeps_what_was_made() -> void:
	_new_game_after_the_boss()
	_gs.data.set_flag(QuestGate.standin_flag(&"engineer"), true)
	_gs.data.quests[Overtime.QUEST] = {"stage": Overtime.REPAIRS_STAGE, "done": false}
	await _go(WorldMap.BELL_TRAIN, WorldMap.BELL_TRAIN_DOOR_SPAWN)
	_gs.pretend_hero = &"engineer"
	_gs.quests.gate.pretend_hero = &"engineer"
	var r: BellRepair = _region().get_node("Escapement") as BellRepair
	_p().global_position = r.global_position + Vector2(0, 30)
	assert_bool(r.interact(_p())).is_true()
	# Quit and continue from the save.
	var gs2: Node = auto_free(GAME_STATE.new())
	gs2.configure(SaveStore.new(_dir))
	add_child(gs2)
	assert_bool(gs2.continue_game()).is_true()
	var data: SaveData = gs2.data
	assert_int(QuestState.new(data.quests).stage(Overtime.QUEST)).is_equal(Overtime.REPAIRS_STAGE)
	assert_int(data.counter(Overtime.REPAIRS)).is_equal(1)
	assert_bool(Overtime.is_repaired(data, Overtime.ESCAPEMENT)).is_true()
	assert_bool(Overtime.is_repaired(data, Overtime.DRIVE_WHEEL)).is_false()
	# The room loaded again from that save.
	_gs.data = data
	_gs.quests = gs2.quests
	await _go(WorldMap.GREAT_TALLY_WORKS, WorldMap.TALLY_WORKS_DOOR_SPAWN)
	await _go(WorldMap.BELL_TRAIN, WorldMap.BELL_TRAIN_DOOR_SPAWN)
	assert_bool((_region().get_node("Escapement") as BellRepair).is_done()).is_true()
	assert_bool((_region().get_node("DriveWheel") as BellRepair).is_open()).is_true()
	var sentries: Array[ClockworkSentry] = (_region().get_node("BellTrain") as BellTrain).sentries()
	assert_array(sentries).has_size(3)
	for s: ClockworkSentry in sentries:
		assert_bool(s.dormant).is_true()
