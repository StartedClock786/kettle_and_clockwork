extends GdUnitTestSuite
## Slice 4 chunk 15 (plan sections 4.1, 4.5, 4.8 quest 10, chunk 15 tests):
## *Overtime* in the real Great Tally Works and bell train scenes, with a
## real GameState. Covered: the hatch behind the gears is painted shut (its
## gate off and hidden) until its stage, reading it then opens it, and the
## gate works from the repairs stage on; the gates and spawns either side;
## the bell train is an interior; its three Clockwork Sentries stand only
## while the repairs stage runs (quest enemies, dormant), never wake when a
## player comes close, and all wake when a gear is touched (a refused touch
## too) or one is hit; the three repairs are Engineers only (F1 Pretend
## active), once each, in any order; the third rings the bells; Pettibone
## runs the quest's lines only while it applies.
##
## Nodes' own processing is off where it matters; the test drives ticks.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const DT: float = 1.0 / 60.0
const O := QuestStageDef.Objective

var _dir: String
var _gs: Node
var _region: Region


func before_test() -> void:
	_dir = create_temp_dir("overtime_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	_gs.new_game()
	_gs.data.set_flag(QuestGate.BOSS_FLAG, true)
	_gs.data.set_flag(QuestGate.standin_flag(&"engineer"), true)


func after_test() -> void:
	_gs.pretend_hero = &""
	SaveStoreTestHelper.remove_tree(_dir)
	Tuning.load_all()


# --- helpers ---

## The quest at stage index [param n] (4 = done; -1 not started).
func _stage(n: int) -> void:
	if n < 0:
		_gs.data.quests.erase(Overtime.QUEST)
		return
	_gs.data.quests[Overtime.QUEST] = {"stage": n, "done": n >= Overtime.STAGE_COUNT}


func _load(scene_id: StringName, n: int) -> Region:
	_stage(n)
	var r: Region = (load(WorldMap.scene_path(scene_id)) as PackedScene).instantiate() as Region
	r.game_state = _gs
	add_child(r)
	auto_free(r)
	_region = r
	for p: Player in r.players():
		p.set_physics_process(false)
	return r


func _works(n: int) -> Region:
	var r: Region = _load(WorldMap.GREAT_TALLY_WORKS, n)
	_hatch().set_physics_process(false)
	return r


func _train(n: int) -> Region:
	var r: Region = _load(WorldMap.BELL_TRAIN, n)
	for s: ClockworkSentry in _bells().sentries():
		s.set_physics_process(false)
	return r


func _hatch() -> TallyHatch:
	return _region.get_node("TallyHatch") as TallyHatch


func _gate() -> RegionGate:
	return _region.get_node("BellTrainGate") as RegionGate


func _bells() -> BellTrain:
	return _region.get_node("BellTrain") as BellTrain


func _repair(i: int) -> BellRepair:
	return _region.get_node(["DriveWheel", "Escapement", "HammerLine"][i]) as BellRepair


func _p() -> Player:
	return _region.player(1)


func _pretend(hero: StringName) -> void:
	_gs.pretend_hero = hero
	_gs.quests.gate.pretend_hero = hero


func _quest_stage() -> int:
	return QuestState.new(_gs.data.quests).stage(Overtime.QUEST)


# --- the hatch ---

func test_the_hatch_is_shut_and_its_gate_off_before_its_stage_is_over() -> void:
	for n: int in [-1, Overtime.OFFER_STAGE, Overtime.HATCH_STAGE]:
		_works(n)
		await get_tree().physics_frame
		assert_bool(_hatch().open).is_false()
		assert_bool(_hatch().is_in_group(&"interactables")).is_true()
		assert_bool(_gate().monitoring).is_false()
		assert_bool(_gate().visible).is_false()
		_region.free()


func test_the_hatch_is_open_and_its_gate_works_from_the_repairs_stage_on() -> void:
	for n: int in [Overtime.REPAIRS_STAGE, Overtime.RETURN_STAGE, Overtime.STAGE_COUNT]:
		_works(n)
		await get_tree().physics_frame
		assert_bool(_hatch().open).is_true()
		assert_bool(_hatch().is_in_group(&"interactables")).is_false()
		assert_object(_hatch().interact(_p())).is_null()
		assert_bool(_gate().monitoring).is_true()
		assert_bool(_gate().visible).is_true()
		_region.free()


func test_reading_the_hatch_at_its_stage_opens_it() -> void:
	_works(Overtime.HATCH_STAGE)
	var h: TallyHatch = _hatch()
	assert_str(h.prompt_text()).is_equal("Read")
	assert_str(String(h.npc_id)).is_equal("tally_hatch")
	assert_str(h.start_title).is_equal("hatch")
	h.call(&"_on_finished", _p())
	assert_int(_quest_stage()).is_equal(Overtime.REPAIRS_STAGE)
	h.refresh()
	await get_tree().physics_frame
	assert_bool(h.open).is_true()
	assert_bool(_gate().monitoring).is_true()


func test_reading_the_hatch_before_its_stage_does_nothing() -> void:
	_works(-1)
	_hatch().call(&"_on_finished", _p())
	assert_int(_quest_stage()).is_equal(-1)
	assert_bool(Overtime.hatch_open(_gs.data)).is_false()


func test_the_gates_and_spawns_either_side_of_the_hatch() -> void:
	_works(Overtime.REPAIRS_STAGE)
	assert_str(String(_gate().target_scene)).is_equal(String(WorldMap.BELL_TRAIN))
	assert_str(String(_gate().target_spawn)).is_equal(String(WorldMap.BELL_TRAIN_DOOR_SPAWN))
	assert_object(_region.spawn_marker(WorldMap.TALLY_HATCH_SPAWN)).is_not_null()
	# The hatch spawn is clear of the gate (no bounce back).
	var spawn: Vector2 = _region.spawn_marker(WorldMap.TALLY_HATCH_SPAWN).global_position
	assert_float(spawn.y - _gate().global_position.y).is_greater(64.0)
	_region.free()
	_train(Overtime.REPAIRS_STAGE)
	var exit: RegionGate = _region.get_node("ExitGate") as RegionGate
	assert_str(String(exit.target_scene)).is_equal(String(WorldMap.GREAT_TALLY_WORKS))
	assert_str(String(exit.target_spawn)).is_equal(String(WorldMap.TALLY_HATCH_SPAWN))
	assert_object(_region.spawn_marker(WorldMap.BELL_TRAIN_DOOR_SPAWN)).is_not_null()


func test_the_bell_train_is_an_interior() -> void:
	assert_bool(WorldMap.is_interior(WorldMap.BELL_TRAIN)).is_true()
	assert_str(WorldMap.scene_name(WorldMap.BELL_TRAIN)).is_equal("The Bell Train")
	assert_bool(WorldMap.is_interior(WorldMap.GREAT_TALLY_WORKS)).is_true()
	assert_bool(WorldMap.is_interior(WorldMap.CITADEL)).is_false()


# --- the Sentries ---

func test_the_sentries_stand_only_while_the_repairs_stage_runs() -> void:
	for n: int in [-1, Overtime.HATCH_STAGE, Overtime.RETURN_STAGE, Overtime.STAGE_COUNT]:
		_train(n)
		assert_array(_bells().sentries()).is_empty()
		_region.free()
	_train(Overtime.REPAIRS_STAGE)
	var sentries: Array[ClockworkSentry] = _bells().sentries()
	assert_array(sentries).has_size(3)
	for s: ClockworkSentry in sentries:
		assert_bool(s.dormant).is_true()
		assert_bool(s.quest_enemy).is_true()
		assert_bool(s.counts_for_loot).is_false()
		assert_str(String(s.quest_id)).is_equal(String(Overtime.QUEST))
		assert_int(s.quest_stage).is_equal(Overtime.REPAIRS_STAGE)
		assert_bool(s.wake_on_approach).is_false()


func test_a_player_close_to_a_sentry_does_not_wake_it() -> void:
	_train(Overtime.REPAIRS_STAGE)
	for s: ClockworkSentry in _bells().sentries():
		_p().global_position = s.station + Vector2(30, 0)
		for i: int in 60:
			s.step(DT)
		assert_bool(s.dormant).is_true()


func test_touching_a_gear_wakes_every_sentry_even_when_refused() -> void:
	_train(Overtime.REPAIRS_STAGE)
	var r: BellRepair = _repair(Overtime.ESCAPEMENT)
	_p().global_position = r.global_position + Vector2(0, 30)
	assert_bool(r.interact(_p())).is_false()
	assert_str(r.last_stamp.text).is_equal(BellRepair.REFUSED_TEXT)
	assert_int(_bells().gear_touches).is_equal(1)
	for s: ClockworkSentry in _bells().sentries():
		assert_bool(s.dormant).is_false()
		assert_object(s.wake_stamp).is_not_null()
		assert_str(s.wake_stamp.text).is_equal(ClockworkSentry.WAKE_TEXT)
	assert_int(_gs.data.counter(Overtime.REPAIRS)).is_equal(0)
	assert_bool(r.is_done()).is_false()


func test_a_hit_wakes_only_that_sentry() -> void:
	_train(Overtime.REPAIRS_STAGE)
	var sentries: Array[ClockworkSentry] = _bells().sentries()
	var hb: Hitbox = auto_free(HeroKit.make_hitbox("TestHit"))
	hb.source = _p()
	hb.source_id = &"brute"
	hb.damage = 1.0
	sentries[0].receive_hit(hb)
	assert_bool(sentries[0].dormant).is_false()
	assert_bool(sentries[1].dormant).is_true()
	assert_bool(sentries[2].dormant).is_true()


func test_a_fallen_sentry_is_not_placed_again_in_that_scene() -> void:
	_train(Overtime.REPAIRS_STAGE)
	var s: ClockworkSentry = _bells().sentries()[0]
	s.call(&"_die")
	await get_tree().process_frame
	assert_array(_bells().sentries()).has_size(2)


# --- the repairs ---

func test_the_repairs_are_open_only_while_their_stage_runs() -> void:
	for n: int in [-1, Overtime.HATCH_STAGE, Overtime.RETURN_STAGE, Overtime.STAGE_COUNT]:
		_train(n)
		for i: int in 3:
			var r: BellRepair = _repair(i)
			r.refresh()
			assert_bool(r.is_open()).is_false()
			assert_bool(r.is_in_group(&"interactables")).is_false()
			assert_bool(r.interact(_p())).is_false()
		assert_int(_bells().gear_touches).is_equal(0)
		_region.free()


func test_the_prompt_shows_only_to_the_engineer_nearby() -> void:
	_train(Overtime.REPAIRS_STAGE)
	var r: BellRepair = _repair(Overtime.DRIVE_WHEEL)
	_p().global_position = r.global_position + Vector2(0, 30)
	r.refresh()
	assert_bool(r.is_in_group(&"interactables")).is_true()
	assert_bool(r.is_prompt_showing()).is_false()
	_pretend(&"engineer")
	r.refresh()
	assert_bool(r.is_prompt_showing()).is_true()
	assert_str(r.prompt_text()).is_equal("Repair the Drive Wheel")
	_p().global_position = r.global_position + Vector2(0, 90)
	r.refresh()
	assert_bool(r.is_prompt_showing()).is_false()


func test_the_engineer_makes_each_repair_once_and_the_third_rings_the_bells() -> void:
	_train(Overtime.REPAIRS_STAGE)
	_pretend(&"engineer")
	var order: Array[int] = [Overtime.HAMMER_LINE, Overtime.DRIVE_WHEEL, Overtime.ESCAPEMENT]
	for k: int in order.size():
		var r: BellRepair = _repair(order[k])
		_p().global_position = r.global_position + Vector2(0, 30)
		assert_bool(r.interact(_p())).is_true()
		assert_str(r.last_stamp.text).is_equal(BellRepair.DONE_TEXTS[order[k]])
		assert_bool(r.is_done()).is_true()
		assert_bool(r.is_in_group(&"interactables")).is_false()
		assert_bool(r.interact(_p())).is_false()
		assert_int(_gs.data.counter(Overtime.REPAIRS)).is_equal(k + 1)
		assert_bool(_bells().rang).is_equal(k == 2)
	assert_int(_quest_stage()).is_equal(Overtime.RETURN_STAGE)
	assert_str(_bells().last_stamp.text).is_equal(BellTrain.RING_TEXT)
	var bong: bool = false
	for node: Node in _region.get_children():
		if node is WorldStamp and (node as WorldStamp).text == BellTrain.BONG:
			bong = true
	assert_bool(bong).is_true()
	# Saved at once.
	var saved: SaveData = (_gs.store as SaveStore).read().data
	assert_int(saved.counter(Overtime.REPAIRS)).is_equal(3)
	assert_int(saved.counter(Overtime.REPAIR_MASK)).is_equal(7)


func test_the_sentries_go_when_the_repairs_stage_is_over() -> void:
	_train(Overtime.REPAIRS_STAGE)
	_pretend(&"engineer")
	assert_array(_bells().sentries()).has_size(3)
	for i: int in 3:
		_repair(i).interact(_p())
	await get_tree().process_frame
	assert_array(_bells().sentries()).is_empty()


func test_a_bell_train_loaded_after_the_repairs_draws_them_done() -> void:
	_train(Overtime.STAGE_COUNT)
	for i: int in 3:
		assert_bool(_repair(i).is_done()).is_true()
	assert_bool(_bells().rang).is_false()


# --- Pettibone ---

func test_pettibone_runs_the_quest_lines_only_while_they_apply() -> void:
	var crier: Crier = auto_free(Crier.new())
	var ctx := DialogueContext.make("brute", _gs.data)
	_gs.wire_dialogue(ctx)
	assert_array(crier.override_talk(ctx)).is_equal([Overtime.DIALOGUE, "pettibone"])
	# Without the Engineer: his own croak.
	_gs.data.set_flag(QuestGate.standin_flag(&"engineer"), false)
	assert_array(crier.override_talk(ctx)).is_empty()
	# Started: the quest's lines whatever.
	_stage(Overtime.REPAIRS_STAGE)
	assert_array(crier.override_talk(ctx)).is_equal([Overtime.DIALOGUE, "pettibone"])
	# Done: his own (he snores).
	_stage(Overtime.STAGE_COUNT)
	_gs.data.set_flag(QuestGate.standin_flag(&"engineer"), true)
	assert_array(crier.override_talk(ctx)).is_empty()


func test_the_spawner_sets_its_enemy_props() -> void:
	_stage(Overtime.REPAIRS_STAGE)
	var sp := QuestEnemySpawner.new()
	sp.enemy_scene = "res://scenes/clockwork_sentry.tscn"
	sp.quest_id = Overtime.QUEST
	sp.stage = Overtime.REPAIRS_STAGE
	sp.enemy_props = {"wake_on_approach": false, "wake_radius": 50.0}
	var r := Region.new()
	r.cols = 10
	r.rows = 10
	r.game_state = _gs
	var ground := TileMapLayer.new()
	ground.name = "Ground"
	r.add_child(ground)
	r.add_child(sp)
	add_child(r)
	auto_free(r)
	var s: ClockworkSentry = sp.refresh() as ClockworkSentry
	assert_object(s).is_not_null()
	assert_bool(s.wake_on_approach).is_false()
	assert_float(s.wake_radius).is_equal(50.0)
