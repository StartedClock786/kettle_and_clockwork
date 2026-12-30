extends GdUnitTestSuite
## Slice 3 chunk 18 (plan chunk 18; Vampire Rescue Quest doc sections 3 to
## 10): the rescue in the real Citadel, Water Gaol and Customs House with a
## real GameState and router. The falls block the gaol door until the wheel
## stops (saved) and the ledge keeps it reachable after; the voice calls once
## by proximity and starts the quest; the Miller walks down, the falls dry
## and the alarm rings; the cell recruits her once and changes the party
## (1P inactive slot, 2P player 1, 25 HP the first time); the Garlic Keepers
## are withheld until she steps out, counted either way; the quay plays when
## they fall (or later, near the spot) and ends the quest; barks; the boss
## intro only with her in the party; the boss path does not need the quest;
## her camp spot.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const QUEST: StringName = &"quest_vampire_rescue"
const VAMPIRE: StringName = &"vampire"

var _dirs: Array[String] = []
var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	_dir = create_temp_dir("vampire_rescue_%d" % Time.get_ticks_usec())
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


func after_test() -> void:
	Tuning.load_all()


func _region() -> Region:
	return _router.current_region() as Region


func _p(index: int = 1) -> Player:
	return _region().player(index)


func _on_disk() -> SaveData:
	return SaveStore.new(_dir).read().data


## Puts the quest at stage index [param stage] (and the flags the earlier
## stages set), before a scene loads.
func _at_stage(stage: int) -> void:
	_gs.data.quests[QUEST] = {"stage": stage, "done": false}
	if stage >= 6:
		_gs.data.set_flag(&"mill_wheel_stopped", true)
		_gs.data.set_flag(&"gaol_alarm_raised", true)
	if stage >= 7:
		if not _gs.data.roster.has(VAMPIRE):
			_gs.data.roster.append(VAMPIRE)
		_gs.data.set_flag(&"hero_vampire_recruited", true)


## The Citadel at [param spawn], its quest nodes frozen (the tests step them).
func _citadel(spawn: StringName = WorldMap.CITADEL_ENTRY_SPAWN) -> Region:
	_router.go_to(WorldMap.CITADEL, spawn)
	for path: String in ["FallsCurtain", "FallsVoice", "Miller", "VampireRescue"]:
		_region().get_node(path).set_physics_process(false)
	return _region()


func _falls() -> FallsCurtain:
	return _region().get_node("FallsCurtain") as FallsCurtain


func _voice() -> FallsVoice:
	return _region().get_node("FallsVoice") as FallsVoice


func _miller() -> Miller:
	return _region().get_node("Miller") as Miller


func _rescue() -> VampireRescue:
	return _region().get_node("VampireRescue") as VampireRescue


func _door() -> RegionGate:
	return _region().get_node("Doors/WaterGaolDoor") as RegionGate


func _keepers() -> EncounterCluster:
	return _region().cluster(&"wharf_c2")


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## Talks to [param npc] as [param p] (player 1 by default) to the end.
## Returns the lines shown.
func _talk(npc: Talkable, p: Player = null) -> Array[String]:
	if p == null:
		p = _p()
	var box: DialogueBox = npc.interact(p)
	assert_object(box).override_failure_message("no box from %s" % npc.name).is_not_null()
	return await _drive(box)


func _drive(box: DialogueBox) -> Array[String]:
	box.auto_step = false
	var lines: Array[String] = []
	if box.line != null:
		lines.append(box.full_text())
	box.line_shown.connect(func(_c: String, text: String) -> void: lines.append(text))
	var ended: Array[bool] = []
	box.finished.connect(func() -> void: ended.append(true))
	for i: int in 120:
		if not ended.is_empty():
			break
		box.press_dash()
		box.press_interact()
		await get_tree().process_frame
	assert_array(ended).has_size(1)
	return lines


## True when a world body covers [param at].
func _wall_at(at: Vector2) -> bool:
	var q := PhysicsPointQueryParameters2D.new()
	q.position = at
	q.collision_mask = CollisionLayers.WORLD
	q.collide_with_bodies = true
	q.collide_with_areas = false
	return not _region().get_world_2d().direct_space_state.intersect_point(q).is_empty()


func _kill(e: Enemy, by: Player = null) -> void:
	e.last_hit_source = by
	e.health.damage(e.health.current)
	e.call(&"_die")


# --- the falls and the gaol door ---

func test_the_falls_block_the_gaol_door_until_the_wheel_stops() -> void:
	_citadel()
	await _frames(2)
	var falls: FallsCurtain = _falls()
	assert_bool(falls.is_running()).is_true()
	assert_bool(falls.is_blocking()).is_true()
	assert_bool(_door().monitoring).is_false()
	assert_bool(_wall_at(_door().global_position)).is_true()
	# The door's own spawn (where you step out) is outside the water.
	assert_bool(_wall_at(_region().spawn_marker(&"water_gaol_door").global_position)).is_false()
	var dried: Array[bool] = []
	falls.dried.connect(func() -> void: dried.append(true))
	_gs.set_flag(&"mill_wheel_stopped")
	assert_bool(_on_disk().flag(&"mill_wheel_stopped")).is_true()
	# Thinning over 3 s, still blocking until dry.
	falls.step(FallsCurtain.CHANGE_TIME / 2.0)
	assert_float(falls.flow).is_equal_approx(0.5, 0.01)
	await _frames(1)
	assert_bool(falls.is_blocking()).is_true()
	assert_bool(_door().monitoring).is_false()
	for i: int in 100:
		falls.step(1.0 / 60.0)
	assert_bool(falls.is_dry()).is_true()
	assert_array(dried).has_size(1)
	await _frames(2)
	assert_bool(falls.is_blocking()).is_false()
	assert_bool(_door().monitoring).is_true()
	assert_bool(_wall_at(_door().global_position)).is_false()


func test_falls_loaded_stopped_are_dry_at_once() -> void:
	_gs.data.set_flag(&"mill_wheel_stopped", true)
	_citadel()
	await _frames(2)
	assert_bool(_falls().is_dry()).is_true()
	assert_bool(_falls().is_blocking()).is_false()
	assert_bool(_door().monitoring).is_true()


func test_the_ledge_keeps_the_gaol_reachable_with_the_falls_running() -> void:
	_gs.data.set_flag(&"falls_ledge_open", true)
	_citadel()
	await _frames(2)
	assert_bool(_falls().is_running()).is_true()
	assert_bool(_falls().is_passable()).is_true()
	assert_bool(_falls().is_blocking()).is_false()
	assert_bool(_door().monitoring).is_true()
	# Walk in along the ledge: the door takes the player to the gaol.
	_p().global_position = _door().global_position
	await _frames(3)
	assert_str(String(_router.current_scene_id)).is_equal("water_gaol")


# --- stage 1: the voice ---

func test_the_voice_calls_once_by_proximity_and_starts_the_quest() -> void:
	_citadel()
	var voice: FallsVoice = _voice()
	_p().global_position = voice.global_position + Vector2(0, FallsVoice.VOICE_RADIUS + 50)
	voice.tick(0.1)
	assert_bool(voice.called).is_false()
	assert_int(voice.stage()).is_equal(-1)
	_p().global_position = voice.global_position + Vector2(0, FallsVoice.VOICE_RADIUS - 50)
	voice.tick(0.1)
	assert_bool(voice.called).is_true()
	assert_str(voice.bubble.text).is_equal(FallsVoice.CALL_LINE)
	assert_int(voice.stage()).is_equal(0)
	assert_int(_on_disk().quests[QUEST]["stage"]).is_equal(0)
	assert_array(_gs.errand_lines()).contains(
		["Is It Tuesday?: A voice behind the great falls is asking for her tailor."])
	# Not again, in this visit or the next.
	voice.bubble.clear()
	voice.tick(0.1)
	assert_str(voice.bubble.text).is_empty()
	_citadel()
	_p().global_position = _voice().global_position + Vector2(0, 100)
	_voice().tick(0.1)
	assert_bool(_voice().called).is_false()
	assert_int(_voice().stage()).is_equal(0)


func test_the_first_talk_at_the_falls_completes_stage_one() -> void:
	_citadel()
	var voice: FallsVoice = _voice()
	_p().global_position = voice.global_position + Vector2(0, 30)
	voice.tick(0.1)
	var lines: Array[String] = await _talk(voice)
	assert_str(lines[0]).contains("Has my tailor sent you?")
	assert_int(voice.stage()).is_equal(1)
	assert_array(_gs.errand_lines()).contains(["Is It Tuesday?: Somebody upstream keeps the falls running. Try the mill on Baker's Row."])


func test_the_hum_needs_eight_seconds_near_after_stage_four() -> void:
	_at_stage(4)
	_citadel()
	var voice: FallsVoice = _voice()
	_p().global_position = voice.global_position + Vector2(0, 100)
	for i: int in 7:
		voice.tick(1.0)
	assert_bool(voice.hummed).is_false()
	# Leaving starts the count over.
	_p().global_position = voice.global_position + Vector2(0, 900)
	voice.tick(1.0)
	_p().global_position = voice.global_position + Vector2(0, 100)
	for i: int in 7:
		voice.tick(1.0)
	assert_bool(voice.hummed).is_false()
	voice.tick(1.0)
	assert_bool(voice.hummed).is_true()
	assert_str(voice.bubble.text).is_equal(FallsVoice.HUM_LINE)


# --- stages 2 to 6: the Miller, the Customs House, the falls stopping ---

func test_the_miller_and_the_customs_house_through_real_talks() -> void:
	_at_stage(1)
	_citadel()
	var miller: Miller = _miller()
	_p().global_position = miller.global_position + Vector2(0, 30)
	var lines: Array[String] = await _talk(miller)
	assert_str(lines[0]).contains("Stop the wheel? Can't.")
	assert_int(_voice().stage()).is_equal(2)
	# The Customs House door is on the quay and has the clerk inside.
	var door: RegionGate = _region().get_node("Doors/CustomsHouseDoor") as RegionGate
	assert_vector(door.global_position).is_equal(Vector2(3900, 6950))
	assert_str(String(door.target_scene)).is_equal("customs_house")
	_router.go_to(&"customs_house", &"door")
	var clerk: CustomsClerk = _region().get_node("CustomsClerk") as CustomsClerk
	_p().global_position = clerk.global_position + Vector2(0, 30)
	lines = await _talk(clerk)
	assert_bool(lines.has("...Huh. The Crown owes her the Crown.")).is_true()
	assert_int(_gs.data.quests[QUEST]["stage"]).is_equal(3)


func test_the_miller_walks_down_listens_and_pulls_the_brake() -> void:
	_at_stage(4)
	_citadel()
	var miller: Miller = _miller()
	_p().global_position = miller.global_position + Vector2(0, 30)
	var lines: Array[String] = await _talk(miller)
	assert_str(lines[-1]).is_equal("Show me.")
	assert_int(_voice().stage()).is_equal(5)
	assert_array(_gs.errand_lines()).contains(["Is It Tuesday?: Go to the great falls on the Wharf and watch."])
	var home: Vector2 = miller.home
	assert_vector(home).is_equal(Vector2(3360, 6110))
	miller.tick(1.0 / 60.0)
	assert_bool(miller.is_walking()).is_true()
	assert_object(miller.interact(_p())).is_null()
	# Down the Mill-race Steps to the foot of the falls: the voice hums.
	var guard: int = 0
	while miller.walk == Miller.Walk.DOWN and guard < 5000:
		miller.tick(1.0 / 60.0)
		guard += 1
	assert_int(miller.walk).is_equal(Miller.Walk.LISTEN)
	assert_vector(miller.global_position).is_equal(miller.walk_path[miller.walk_path.size() - 1])
	assert_bool(_voice().hummed).is_true()
	assert_bool(_gs.data.flag(&"mill_wheel_stopped")).is_false()
	while miller.walk != Miller.Walk.UP and guard < 5000:
		miller.tick(1.0 / 60.0)
		guard += 1
	assert_str(miller.bubble.text).is_equal(Miller.LINE)
	while miller.is_walking() and guard < 10000:
		miller.tick(1.0 / 60.0)
		guard += 1
	assert_vector(miller.global_position).is_equal(home)
	# The brake: the flag, stage 6 done, the alarm raised, all saved.
	assert_bool(_on_disk().flag(&"mill_wheel_stopped")).is_true()
	assert_bool(_on_disk().flag(&"gaol_alarm_raised")).is_true()
	assert_int(_on_disk().quests[QUEST]["stage"]).is_equal(6)
	assert_bool(miller.should_walk()).is_false()
	# The bell rings over the player; the falls dry and she looks up.
	_rescue().tick(0.0)
	assert_object(_rescue().last_bell).is_not_null()
	assert_str(_rescue().last_bell.text).is_equal(VampireRescue.BELL_TEXT)
	for i: int in 200:
		_falls().step(1.0 / 60.0)
	assert_bool(_falls().is_dry()).is_true()
	assert_str(_voice().bubble.text).is_equal(FallsVoice.TUESDAY_LINE)


func test_a_quit_while_the_miller_walks_walks_him_again() -> void:
	_at_stage(5)
	_citadel()
	_miller().tick(1.0 / 60.0)
	assert_bool(_miller().is_walking()).is_true()


# --- stage 7: the cell ---

func test_the_gaol_holds_the_cell_and_the_customs_house_the_clerk() -> void:
	_router.go_to(&"water_gaol", &"door")
	var cell: CellVampire = _region().get_node("CellVampire") as CellVampire
	assert_object(cell).is_not_null()
	assert_object(_region().get_node("GaolCellDecor") as GaolCellDecor).is_not_null()
	assert_bool(cell.is_present()).is_true()
	# After the quest the cell is empty but for its calendar.
	_gs.data.quests[QUEST] = {"stage": 9, "done": true}
	_router.go_to(&"water_gaol", &"door")
	cell = _region().get_node("CellVampire") as CellVampire
	assert_bool(cell.is_present()).is_false()
	assert_object(cell.interact(_p())).is_null()
	assert_object(_region().get_node("GaolCellDecor")).is_not_null()


func test_the_cell_recruits_him_he_takes_the_inactive_slot_starved() -> void:
	_at_stage(6)
	_router.go_to(&"water_gaol", &"door")
	assert_array(_p().party_ids()).is_equal([&"brute", &"gunslinger"])
	var cell: CellVampire = _region().get_node("CellVampire") as CellVampire
	_p().global_position = cell.global_position + Vector2(0, 30)
	var lines: Array[String] = await _talk(cell)
	assert_str(lines[0]).contains("not one of you thought to bring tea")
	await get_tree().process_frame
	assert_bool(_gs.data.roster.has(VAMPIRE)).is_true()
	assert_int(_gs.data.quests[QUEST]["stage"]).is_equal(7)
	# 1P: she takes the inactive slot and is active; the Brute is her partner.
	assert_array(_p().party_ids()).is_equal([VAMPIRE, &"brute"])
	assert_str(String(_p().active_hero_id())).is_equal("vampire")
	assert_float(_p().slot_for(VAMPIRE).health.current).is_equal(CellVampire.STARVED_HP)
	assert_bool(_p().slot_for(VAMPIRE).skill_cd.is_ready()).is_true()
	assert_array(_on_disk().party).is_equal([VAMPIRE, &"brute"])
	assert_bool(_on_disk().roster.has(VAMPIRE)).is_true()
	# She appears on the Campfire Party page's roster.
	assert_array(_gs.roster_state(1).recruited).contains([VAMPIRE])
	# She is gone from the cell; the starved HP walks out with her.
	assert_bool(cell.is_present()).is_false()
	_router.go_to(WorldMap.CITADEL, &"water_gaol_door")
	assert_float(_p().slot_for(VAMPIRE).health.current).is_equal(CellVampire.STARVED_HP)
	# Only the first time: a rest heals her.
	_p().rest()
	assert_float(_p().slot_for(VAMPIRE).health.current).is_equal(_p().slot_for(VAMPIRE).health.max_hp)


func test_with_the_gunslinger_active_she_becomes_his_partner() -> void:
	_at_stage(6)
	_gs.set_party(1, [&"gunslinger", &"brute"] as Array[StringName])
	_router.go_to(&"water_gaol", &"door")
	var cell: CellVampire = _region().get_node("CellVampire") as CellVampire
	_p().global_position = cell.global_position + Vector2(0, 30)
	await _talk(cell)
	await get_tree().process_frame
	assert_array(_p().party_ids()).is_equal([VAMPIRE, &"gunslinger"])


func test_2p_he_replaces_player_ones_active_hero_and_player_two_keeps_theirs() -> void:
	_gs.player_count = 2
	_at_stage(6)
	_router.go_to(&"water_gaol", &"door")
	var p2_before: Array[StringName] = _p(2).party_ids()
	var cell: CellVampire = _region().get_node("CellVampire") as CellVampire
	_p(2).global_position = cell.global_position + Vector2(0, 30)
	await _talk(cell, _p(2))
	await get_tree().process_frame
	# Player 1's active Brute is replaced; the Gunslinger stays as partner.
	assert_array(_p().party_ids()).is_equal([VAMPIRE, &"gunslinger"])
	assert_array(_p(2).party_ids()).is_equal(p2_before)


func test_an_f1_recruit_before_the_cell_changes_no_party() -> void:
	_at_stage(6)
	_gs.recruit_hero(VAMPIRE)
	_router.go_to(&"water_gaol", &"door")
	var cell: CellVampire = _region().get_node("CellVampire") as CellVampire
	assert_bool(cell.is_present()).is_true()
	_p().global_position = cell.global_position + Vector2(0, 30)
	await _talk(cell)
	await get_tree().process_frame
	assert_int(_gs.data.quests[QUEST]["stage"]).is_equal(7)
	assert_array(_p().party_ids()).is_equal([&"brute", &"gunslinger"])
	assert_int(_gs.data.roster.count(VAMPIRE)).is_equal(1)


# --- stage 8: the Garlic Keepers ---

func test_the_keepers_are_withheld_but_counted_until_he_steps_out() -> void:
	_gs.recruit_hero(VAMPIRE)
	_gs.set_party(1, [VAMPIRE, &"brute"] as Array[StringName])
	_citadel()
	var c: EncounterCluster = _keepers()
	assert_bool(c.withheld).is_true()
	assert_bool(c.visible).is_false()
	assert_int(c.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
	assert_int(c.members.size()).is_equal(5)
	var enemies: Array[Node] = get_tree().get_nodes_in_group(&"enemies")
	for e: Enemy in c.members:
		assert_bool(enemies.has(e)).is_false()
	# No ring acts: the Vampire standing in one is untouched.
	var ringed: Enemy = c.members[0]
	_p().global_position = ringed.global_position
	_p().refresh_garlic()
	assert_bool(_p().garlic.in_ring).is_false()
	# Nobody near wakes them, by physics or by hand.
	await _frames(3)
	c.step()
	assert_bool(c.is_aggroed()).is_false()
	# The alarm alone does not bring them; the opened cell and the alarm do.
	_gs.data.set_flag(&"gaol_alarm_raised", true)
	_rescue().tick(0.0)
	assert_bool(c.withheld).is_true()


func test_the_keepers_arrive_awake_at_home_when_he_steps_out() -> void:
	_at_stage(7)
	_gs.set_party(1, [VAMPIRE, &"brute"] as Array[StringName])
	_citadel(&"water_gaol_door")
	_rescue().tick(0.0)
	var c: EncounterCluster = _keepers()
	assert_bool(c.withheld).is_false()
	assert_bool(c.visible).is_true()
	assert_bool(c.is_aggroed()).is_true()
	assert_bool(_on_disk().flag(VampireRescue.ARRIVED_FLAG)).is_true()
	var enemies: Array[Node] = get_tree().get_nodes_in_group(&"enemies")
	for e: Enemy in c.members:
		assert_bool(enemies.has(e)).is_true()
		assert_bool(e.dormant).is_false()
		assert_float(e.global_position.distance_to(Vector2(3200, 6800))).is_less(160.0)
	# A later visit: a normal cluster from the start, dormant at home.
	_citadel()
	assert_bool(_keepers().withheld).is_false()
	assert_bool(_keepers().is_aggroed()).is_false()


func test_barks_while_he_fights_the_keepers_once_each() -> void:
	_at_stage(7)
	_gs.set_party(1, [VAMPIRE, &"brute"] as Array[StringName])
	_citadel(&"water_gaol_door")
	var rescue: VampireRescue = _rescue()
	rescue.tick(0.0)
	var p: Player = _p()
	# Inside a garlic ring: her partner.
	p.global_position = _keepers().members[0].global_position
	p.refresh_garlic()
	assert_bool(p.garlic.in_ring).is_true()
	rescue.tick(0.0)
	assert_str(p.speech_bubble.text).is_equal("Brute: Yellow circle bad for you!")
	p.speech_bubble.clear()
	rescue.tick(0.0)
	assert_str(p.speech_bubble.text).is_empty()
	# Hurt with the bite ready: "Ah. Lunch."
	p.global_position = Vector2(4400, 7200)
	p.refresh_garlic()
	p.party.active_slot().health.current = 20.0
	rescue.tick(0.0)
	assert_str(p.speech_bubble.text).is_equal("Ah. Lunch.")
	# A garlic bullet.
	p.garlic.bleed_block_remaining = 3.0
	rescue.tick(0.0)
	assert_str(p.speech_bubble.text).is_equal("Garlic? Bullets? Who raised these people?")
	# The first bite: her partner again.
	(p.active_kit() as VampireKit).bit.emit(_keepers().members[1], 16.0, 8.0)
	assert_str(p.speech_bubble.text).is_equal("Brute: ...Okay.")
	assert_array(rescue.barks_said(p)).contains([&"ring", &"lunch", &"bullet", &"bite"])


func test_no_barks_without_him_in_the_party() -> void:
	_at_stage(7)
	_citadel(&"water_gaol_door")
	var p: Player = _p()
	p.global_position = _keepers().members[0].global_position
	p.refresh_garlic()
	_rescue().tick(0.0)
	_rescue().tick(0.0)
	assert_str(p.speech_bubble.text).is_empty()


# --- stage 9: the quay ---

func test_the_keepers_fall_and_the_quay_ends_the_quest() -> void:
	_at_stage(7)
	_gs.set_party(1, [VAMPIRE, &"brute"] as Array[StringName])
	_citadel(&"water_gaol_door")
	var rescue: VampireRescue = _rescue()
	rescue.tick(0.0)
	for e: Enemy in _keepers().living_members():
		_kill(e, _p())
	assert_int(_gs.data.quests[QUEST]["stage"]).is_equal(8)
	rescue.tick(0.0)
	assert_bool(rescue.is_quay_playing()).is_true()
	assert_bool(_p().has_modal()).is_true()
	var guard: int = 0
	while rescue.quay_walk != null and guard < 1000:
		rescue.quay_walk.advance(0.1)
		guard += 1
	assert_vector(_p().global_position).is_equal(rescue.global_position)
	assert_object(rescue.quay_box).is_not_null()
	var lines: Array[String] = await _drive(rescue.quay_box)
	assert_str(lines[0]).is_equal("I lent them enough for a town hall.")
	assert_bool(lines.has("...Big town hall.")).is_true()
	# The quest is done; the wheel turns again; the ledge stays open.
	var disk: SaveData = _on_disk()
	assert_bool(disk.quests[QUEST]["done"]).is_true()
	assert_bool(disk.flag(&"vampire_quay_seen")).is_true()
	assert_bool(disk.flag(&"mill_wheel_stopped")).is_false()
	assert_bool(disk.flag(&"falls_ledge_open")).is_true()
	assert_array(_gs.errand_lines()).is_equal(["No errands."])
	for i: int in 200:
		_falls().step(1.0 / 60.0)
	assert_bool(_falls().is_running()).is_true()
	assert_bool(_falls().is_passable()).is_true()
	await _frames(2)
	# Not for the Vampire: running water. For the partner it is.
	assert_str(String(_p().active_hero_id())).is_equal("vampire")
	assert_bool(_door().monitoring).is_false()
	assert_bool(_p().request_swap()).is_true()
	_falls().step(0.0)
	await _frames(2)
	assert_bool(_door().monitoring).is_true()
	# Behind the falls is empty now.
	assert_bool(_voice().is_present()).is_false()


func test_the_quay_waits_for_him_in_a_party_near_the_spot() -> void:
	_at_stage(8)
	_gs.data.set_flag(VampireRescue.ARRIVED_FLAG, true)
	_citadel()
	var rescue: VampireRescue = _rescue()
	_p().global_position = rescue.global_position + Vector2(0, 100)
	rescue.tick(0.0)
	assert_bool(rescue.is_quay_playing()).is_false()  # she is not in the party
	_p().change_party([VAMPIRE, &"brute"] as Array[StringName])
	_p().global_position = rescue.global_position + Vector2(0, VampireRescue.QUAY_RADIUS + 100)
	rescue.tick(0.0)
	assert_bool(rescue.is_quay_playing()).is_false()  # too far
	_p().global_position = rescue.global_position + Vector2(0, VampireRescue.QUAY_RADIUS - 50)
	rescue.tick(0.0)
	assert_bool(rescue.is_quay_playing()).is_true()


func test_a_wipe_during_the_keepers_keeps_him_and_a_later_clear_still_plays_the_quay() -> void:
	_at_stage(7)
	_gs.set_party(1, [VAMPIRE, &"brute"] as Array[StringName])
	_citadel(&"water_gaol_door")
	_rescue().tick(0.0)
	_kill(_keepers().living_members()[0], _p())
	# The wipe's rest resets the Keepers to their home; she stays recruited.
	_region().reset_encounters()
	assert_int(_keepers().living_members().size()).is_equal(5)
	assert_bool(_keepers().withheld).is_false()
	assert_bool(_gs.data.roster.has(VAMPIRE)).is_true()
	assert_int(_gs.data.quests[QUEST]["stage"]).is_equal(7)
	# Back later: clearing them still plays the quay.
	_citadel()
	_keepers().aggro()
	for e: Enemy in _keepers().living_members():
		_kill(e, _p())
	_rescue().tick(0.0)
	assert_bool(_rescue().is_quay_playing()).is_true()


# --- the boss and camp (section 5) ---

func test_the_boss_intro_plays_only_with_him_in_the_party() -> void:
	_router.go_to(WorldMap.GREAT_TALLY_WORKS, WorldMap.TALLY_WORKS_DOOR_SPAWN)
	var arena: BossArena = _region().get_node("BossArena") as BossArena
	arena._setup()
	arena.start_fight()
	assert_object(arena.intro).is_null()
	_gs.recruit_hero(VAMPIRE)
	_gs.set_party(1, [VAMPIRE, &"brute"] as Array[StringName])
	_router.go_to(WorldMap.GREAT_TALLY_WORKS, WorldMap.TALLY_WORKS_DOOR_SPAWN)
	arena = _region().get_node("BossArena") as BossArena
	arena._setup()
	arena.start_fight()
	assert_object(arena.intro).is_not_null()
	var boss_bubble: SpeechBubble = arena.boss.get_node("SpeechBubble") as SpeechBubble
	assert_str(boss_bubble.text).is_equal(BossArena.INTRO_LINES[0])
	arena.intro.step(BossArena.INTRO_LINE_TIME)
	assert_str(_p().speech_bubble.text).is_equal(BossArena.INTRO_LINES[1])
	arena.intro.step(BossArena.INTRO_LINE_TIME)
	assert_str(boss_bubble.text).is_equal(BossArena.INTRO_LINES[2])
	# The fight itself runs meanwhile.
	assert_bool(arena.is_fighting()).is_true()


func test_the_boss_path_does_not_need_the_quest() -> void:
	_router.go_to(WorldMap.GREAT_TALLY_WORKS, WorldMap.TALLY_WORKS_DOOR_SPAWN)
	var arena: BossArena = _region().get_node("BossArena") as BossArena
	arena._setup()
	arena.start_fight()
	_kill(arena.boss, _p())
	assert_bool(_gs.has_key_item(BossArena.SEAL)).is_true()
	assert_bool(_gs.data.flag(BossArena.DEFEATED_FLAG)).is_true()
	assert_bool(_gs.data.quests.has(QUEST)).is_false()
	assert_bool(_gs.data.roster.has(VAMPIRE)).is_false()


func test_his_camp_spot_and_the_one_time_rent_line() -> void:
	_router.go_to(WorldMap.CAMP, &"camp_fire")
	var spot: VampireCampSpot = _region().get_node("VampireCampSpot") as VampireCampSpot
	spot.tick()
	assert_bool(spot.is_shown()).is_false()
	assert_bool(spot.bubble.is_showing()).is_false()
	_gs.recruit_hero(VAMPIRE)
	spot.tick()
	assert_bool(spot.is_shown()).is_true()
	assert_bool(spot.is_seated()).is_true()  # benched
	assert_str(spot.bubble.text).is_equal(VampireCampSpot.INTRO_LINE)
	assert_bool(_on_disk().flag(VampireCampSpot.INTRO_FLAG)).is_true()
	spot.bubble.clear()
	spot.tick()
	assert_bool(spot.bubble.is_showing()).is_false()
	_p().change_party([VAMPIRE, &"brute"] as Array[StringName])
	assert_bool(spot.is_seated()).is_false()
