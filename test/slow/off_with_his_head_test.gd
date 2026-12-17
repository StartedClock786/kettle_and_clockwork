extends GdUnitTestSuite
## Slice 4 chunk 8 (plan section 4.8 quest 3, section 4.9 "Clockwork
## Sentry", section 2 "Guarded props" and "Quest enemies"): *Off With His
## Head (Allegedly)* in the real Citadel with a real GameState and router.
##
## - Dimble beside the scaffold by day only; the show on the Scaffold
##   landmark by day only, its four spots left to right; no notary left.
## - The cabbage and the jam at their guards' cluster spots, shown only
##   while the props stage runs, guarded until the cluster is cleared.
## - The Clockwork Sentry stands only while the props stage runs, dormant
##   until a player comes within 200 px of its station, never leashes,
##   counts for nothing, stays after a rest while its stage runs, and gives
##   the trapdoor key when it falls (and is not placed again).
## - The show: an action while Crackwell reads her clipboard is done (saved),
##   one while she looks up is caught ("Again, from the top.", saved as 0),
##   a spot out of order is "not yet"; the fourth completes it: QUOTA MET,
##   the slip's stamp and Crackwell's slip line (or only "Splendid. Next
##   week, twelve." on a full slip), the props used up, Dimble fainted.
## - The stage gag: the Brute (or the Vampire, through Pretend active) on
##   the stage pressing E skips her next look-up, once per show; the
##   Gunslinger has none; off the stage nothing.
## - Night hides Dimble and the show without a reload.
## - Dimble's certificate talk pays the Core, and the show is restored
##   exactly after a quit and Continue at every stage.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const O := QuestStageDef.Objective
const R := ClipboardWatch.Result
const QUEST: StringName = OffWithHisHead.QUEST
const DT: float = 1.0 / 60.0
const DIMBLE_SPOT := Vector2(3250, 4440)
const SCAFFOLD := Vector2(3400, 4400)
const STATION := Vector2(3300, 1050)

var _dirs: Array[String] = []
var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	_dir = create_temp_dir("off_with_his_head_%d" % Time.get_ticks_usec())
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


func after_test() -> void:
	Tuning.load_all()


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


func _citadel() -> Region:
	_router.go_to(WorldMap.CITADEL, WorldMap.CITADEL_ENTRY_SPAWN)
	var show: ScaffoldShow = _show()
	if show != null:
		show.auto_step = false
	return _region()


func _dimble() -> Dimble:
	return _region().get_node_or_null("Dimble") as Dimble


func _show() -> ScaffoldShow:
	return _region().get_node_or_null("ScaffoldShow") as ScaffoldShow


func _spawner() -> QuestEnemySpawner:
	return _region().get_node_or_null("TrapdoorSentry") as QuestEnemySpawner


func _prop(node_name: String) -> QuestProp:
	return _region().get_node_or_null(node_name) as QuestProp


## Starts the quest (Dimble's first talk, as a TALK event).
func _start() -> void:
	_gs.quest_event(O.TALK, OffWithHisHead.DIMBLE)
	assert_int(_stage()).is_equal(OffWithHisHead.PROPS_STAGE)


## Starts the quest and hands over the three props: the show runs.
func _to_show() -> void:
	_start()
	for item: StringName in OffWithHisHead.PROPS:
		_gs.give_key_item(item)
	assert_int(_stage()).is_equal(OffWithHisHead.SHOW_STAGE)


## Interact at [param action]'s spot as [param p], standing on it.
func _act(action: StringName, p: Player = null) -> R:
	var who: Player = p if p != null else _p()
	var spot: ScaffoldSpot = _show().spot(action)
	who.global_position = spot.global_position + Vector2(0, 12)
	return spot.interact(who)


func _kill(e: Enemy, by: Player) -> void:
	e.last_hit_source = by
	e.health.damage(e.health.current)
	e.call(&"_die")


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


# --- placement ---

func test_dimble_and_the_show_stand_at_the_scaffold_by_day_only() -> void:
	_citadel()
	var d: Dimble = _dimble()
	assert_object(d).is_not_null()
	assert_vector(d.global_position).is_equal(DIMBLE_SPOT)
	assert_str(String(d.npc_id)).is_equal("dimble")
	assert_str(d.speaker_name).is_equal("Dimble")
	assert_bool(d.is_in_group(&"poi")).is_true()
	var district: District = null
	for node: Node in _region().get_node("Districts").get_children():
		if (node as District).rect.has_point(d.global_position):
			district = node as District
	assert_str(String(district.district_id)).is_equal("garrison_steps")
	var landmark: Node2D = _region().get_node("Landmarks/Scaffold") as Node2D
	assert_vector(landmark.global_position).is_equal(SCAFFOLD)
	assert_float(d.global_position.distance_to(SCAFFOLD)).is_less(200.0)
	var show: ScaffoldShow = _show()
	assert_vector(show.global_position).is_equal(SCAFFOLD)
	# The four spots along the front of the platform, in the show's order.
	var xs: Array[float] = []
	for action: StringName in ClipboardWatch.ACTIONS:
		var spot: ScaffoldSpot = show.spot(action)
		assert_object(spot).override_failure_message(String(action)).is_not_null()
		assert_str(String(spot.action)).is_equal(String(action))
		assert_bool(spot.is_in_group(&"poi")).is_false()
		xs.append(spot.global_position.x)
	for i: int in 3:
		assert_float(xs[i + 1] - xs[i]).is_equal_approx(56.0, 0.01)
	# Day: there. Night: gone, without a reload. Day again: back.
	for node: Node in [d, show]:
		var po: PhaseOnly = PhaseOnly.of(node)
		assert_object(po).is_not_null()
		assert_int(po.when).is_equal(DayPhase.Show.DAY)
		assert_bool((node as CanvasItem).visible).is_true()
	_gs.set_phase(DayPhase.NIGHT)
	assert_bool(d.visible).is_false()
	assert_bool(show.visible).is_false()
	assert_int(d.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
	assert_int(show.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
	_gs.set_phase(DayPhase.DAY)
	assert_bool(d.visible).is_true()
	assert_bool(show.visible).is_true()


func test_no_notary_is_left_in_the_citadel() -> void:
	var r: Region = _citadel()
	for n: String in ["NotaryBakersRow", "NotaryBureauTerrace", "NotaryGildedHeights"]:
		assert_object(r.get_node_or_null(n)).override_failure_message(n).is_null()
	assert_array(get_tree().get_nodes_in_group(&"temporary_stand_in")).is_empty()


# --- the props ---

func test_the_props_lie_at_their_guards_and_show_only_while_stage_1_runs() -> void:
	var r: Region = _citadel()
	var cabbage: QuestProp = _prop("CabbageProp")
	var jam: QuestProp = _prop("JamProp")
	for row: Array in [[cabbage, &"cabbage", &"outer_ward_c2", "outer_ward"],
			[jam, &"raspberry_jam", &"garrison_c3", "garrison_steps"]]:
		var prop: QuestProp = row[0]
		assert_str(String(prop.item_id)).is_equal(String(row[1]))
		assert_str(String(prop.guard_cluster)).is_equal(String(row[2]))
		assert_str(String(prop.quest_id)).is_equal(String(QUEST))
		assert_int(prop.stage).is_equal(OffWithHisHead.PROPS_STAGE)
		var cluster: EncounterCluster = r.cluster(row[2])
		assert_object(cluster).is_not_null()
		assert_float(prop.global_position.distance_to(cluster.global_position)).is_less(1.0)
		assert_bool(prop.is_showing()).is_false()
	_start()
	assert_bool(cabbage.is_showing()).is_true()
	assert_bool(jam.is_showing()).is_true()
	# Guarded until the cluster is cleared since the last rest.
	assert_int(cabbage.interact(_p())).is_equal(PropRules.Pick.GUARDED)
	assert_str(cabbage.last_stamp.text).is_equal("GUARDED")
	assert_bool(_gs.has_key_item(OffWithHisHead.CABBAGE)).is_false()
	_gs.clear_cluster(WorldMap.CITADEL, &"outer_ward_c2")
	assert_int(cabbage.interact(_p())).is_equal(PropRules.Pick.TAKEN)
	assert_bool(_on_disk().key_items.has(OffWithHisHead.CABBAGE)).is_true()
	assert_bool(cabbage.is_showing()).is_false()
	assert_int(jam.interact(_p())).is_equal(PropRules.Pick.GUARDED)
	_gs.clear_cluster(WorldMap.CITADEL, &"garrison_c3")
	assert_int(jam.interact(_p())).is_equal(PropRules.Pick.TAKEN)
	assert_int(_stage()).is_equal(OffWithHisHead.PROPS_STAGE)


# --- the Clockwork Sentry ---

func test_the_sentry_stands_only_while_stage_1_runs_and_gives_the_key() -> void:
	var r: Region = _citadel()
	var spawner: QuestEnemySpawner = _spawner()
	assert_vector(spawner.global_position).is_equal(STATION)
	assert_object(spawner.refresh()).is_null()
	_start()
	var s: ClockworkSentry = spawner.refresh() as ClockworkSentry
	assert_object(s).is_not_null()
	assert_bool(s.quest_enemy).is_true()
	assert_bool(s.counts_for_loot).is_false()
	assert_str(String(s.quest_id)).is_equal(String(QUEST))
	assert_int(s.quest_stage).is_equal(OffWithHisHead.PROPS_STAGE)
	assert_str(String(s.enemy_id)).is_equal("shielded")
	assert_vector(s.global_position).is_equal(STATION)
	assert_bool(s.dormant).is_true()
	assert_bool(s.has_home).is_false()
	# A player beyond 200 px of the station: it sleeps on.
	_p().global_position = STATION + Vector2(0, 260)
	s.process_tick(DT)
	assert_bool(s.dormant).is_true()
	# Within 200 px: it wakes and says so.
	_p().global_position = STATION + Vector2(0, 190)
	s.process_tick(DT)
	assert_bool(s.dormant).is_false()
	assert_str(s.wake_stamp.text).is_equal(ClockworkSentry.WAKE_TEXT)
	# Dragged far from its station, it never leashes.
	s.global_position = STATION + Vector2(2000, 0)
	assert_bool(s.check_leash()).is_false()
	assert_bool(s.is_returning()).is_false()
	# A rest while its stage runs keeps it.
	assert_int(r.clear_quest_enemies()).is_equal(0)
	assert_bool(is_instance_valid(s) and not s.is_queued_for_deletion()).is_true()
	# It falls: the key, stamped where it fell; the kill count does not move.
	var kills: int = _gs.region(WorldMap.CITADEL).kill_count
	_kill(s, _p())
	assert_bool(_gs.has_key_item(OffWithHisHead.KEY)).is_true()
	assert_bool(_on_disk().key_items.has(OffWithHisHead.KEY)).is_true()
	assert_str(spawner.last_stamp.text).is_equal("TRAPDOOR KEY")
	assert_int(_gs.region(WorldMap.CITADEL).kill_count).is_equal(kills)
	# Not placed again.
	await get_tree().physics_frame
	assert_object(spawner.refresh()).is_null()
	assert_bool(spawner.wants_enemy()).is_false()


func test_a_sentry_hit_while_dormant_wakes() -> void:
	_citadel()
	_start()
	var s: ClockworkSentry = _spawner().refresh() as ClockworkSentry
	var hb := Hitbox.new()
	hb.damage = 1.0
	hb.source = _p()
	hb.source_id = &"brute"
	add_child(hb)
	s.receive_hit(hb)
	assert_bool(s.dormant).is_false()
	hb.queue_free()


func test_the_sentry_is_gone_once_the_props_stage_is_over() -> void:
	_citadel()
	_start()
	var s: Enemy = _spawner().refresh()
	assert_object(s).is_not_null()
	_gs.give_key_item(OffWithHisHead.CABBAGE)
	_gs.give_key_item(OffWithHisHead.JAM)
	_gs.give_key_item(OffWithHisHead.KEY)
	assert_int(_stage()).is_equal(OffWithHisHead.SHOW_STAGE)
	assert_object(_spawner().refresh()).is_null()
	assert_bool(s.is_queued_for_deletion()).is_true()


# --- the show ---

func test_the_spots_open_only_while_the_show_runs() -> void:
	_citadel()
	var show: ScaffoldShow = _show()
	for stage: int in [-1, OffWithHisHead.PROPS_STAGE]:
		if stage == OffWithHisHead.PROPS_STAGE:
			_start()
		assert_bool(show.is_running()).is_false()
		for action: StringName in ClipboardWatch.ACTIONS:
			show.spot(action).refresh()
			assert_bool(show.spot(action).is_in_group(&"interactables")).is_false()
			assert_int(_act(action)).is_equal(R.UNKNOWN)
	for item: StringName in OffWithHisHead.PROPS:
		_gs.give_key_item(item)
	assert_bool(show.is_running()).is_true()
	assert_bool(show.crackwell_here()).is_true()
	for action: StringName in ClipboardWatch.ACTIONS:
		show.spot(action).refresh()
		assert_bool(show.spot(action).is_in_group(&"interactables")).is_true()


func test_through_the_sensor_a_player_reaches_the_trapdoor() -> void:
	_citadel()
	_to_show()
	var spot: ScaffoldSpot = _show().spot(ClipboardWatch.TRAPDOOR)
	_p().global_position = spot.global_position + Vector2(0, 36)
	await get_tree().physics_frame
	await get_tree().physics_frame
	# A load this heavy runs several physics ticks in one frame: wait for
	# process frames too, so the spot has refreshed itself.
	await get_tree().process_frame
	await get_tree().process_frame
	assert_bool(_p().try_interact()).is_true()
	assert_int(_gs.data.counter(OffWithHisHead.SHOW_ACTIONS)).is_equal(1)


func test_done_caught_and_not_yet_are_saved_and_stamped() -> void:
	_citadel()
	_to_show()
	var show: ScaffoldShow = _show()
	assert_bool(show.looking_up()).is_false()
	assert_int(_act(ClipboardWatch.TRAPDOOR)).is_equal(R.DONE)
	assert_str(show.last_stamp.text).is_equal("TRAPDOOR OPEN")
	assert_int(_on_disk().counter(OffWithHisHead.SHOW_ACTIONS)).is_equal(1)
	assert_int(_act(ClipboardWatch.JAM)).is_equal(R.NOT_YET)
	assert_str(show.last_stamp.text).is_equal("NOT YET")
	assert_int(_act(ClipboardWatch.FENNICK)).is_equal(R.DONE)
	assert_int(_on_disk().counter(OffWithHisHead.SHOW_ACTIONS)).is_equal(2)
	# She looks up after 3.0 s.
	for i: int in 180:
		show.tick(DT)
	assert_bool(show.looking_up()).is_true()
	assert_int(_act(ClipboardWatch.CABBAGE)).is_equal(R.CAUGHT)
	assert_str(show.last_stamp.text).is_equal("AGAIN, FROM THE TOP.")
	assert_str(show.bubble.text).is_equal("Again, from the top.")
	assert_int(_on_disk().counter(OffWithHisHead.SHOW_ACTIONS)).is_equal(0)
	assert_int(_stage()).is_equal(OffWithHisHead.SHOW_STAGE)
	# From the top: the cycle starts again with her eyes down.
	assert_bool(show.looking_up()).is_false()
	assert_str(String(show.watch.next_action())).is_equal("trapdoor")


func test_the_fourth_action_stamps_quota_met_and_dimble_faints() -> void:
	_citadel()
	_to_show()
	var show: ScaffoldShow = _show()
	var cores: int = _gs.wallet().cores
	for action: StringName in ClipboardWatch.ACTIONS:
		assert_int(_act(action)).is_equal(R.DONE)
	assert_int(_stage()).is_equal(OffWithHisHead.CERTIFICATE_STAGE)
	assert_str(show.last_stamp.text).is_equal(ScaffoldShow.QUOTA_MET)
	assert_str(show.bubble.text).is_equal(ScaffoldShow.SLIP_LINE)
	var disk: SaveData = _on_disk()
	assert_array(disk.stamps).is_equal([&"off_with_his_head"] as Array[StringName])
	for item: StringName in OffWithHisHead.PROPS:
		assert_bool(disk.key_items.has(item)).is_false()
	assert_int(_gs.wallet().cores).is_equal(cores)
	assert_bool(_dimble().is_fainted()).is_true()
	assert_bool(show.is_running()).is_false()
	assert_bool(show.crackwell_here()).is_false()
	for action: StringName in ClipboardWatch.ACTIONS:
		show.spot(action).refresh()
		assert_bool(show.spot(action).is_in_group(&"interactables")).is_false()


func test_a_full_slip_hears_only_splendid() -> void:
	_citadel()
	var panel: TuningPanel = _region().get_node("TuningPanel") as TuningPanel
	for i: int in 3:
		panel.add_stamp()
	_to_show()
	for action: StringName in ClipboardWatch.ACTIONS:
		_act(action)
	assert_str(_show().bubble.text).is_equal(ScaffoldShow.FINALE_LINE)
	assert_array(_gs.data.stamps).is_equal([&"debug_1", &"debug_2", &"debug_3"] as Array[StringName])
	assert_int(_stage()).is_equal(OffWithHisHead.CERTIFICATE_STAGE)


func test_the_cycle_follows_the_tuning_panel() -> void:
	_citadel()
	_to_show()
	var panel: TuningPanel = _region().get_node("TuningPanel") as TuningPanel
	assert_bool(panel.set_value("quest_minigames/clip_down:0", 1.0)).is_true()
	assert_bool(panel.set_value("quest_minigames/clip_up", 0.5)).is_true()
	var show: ScaffoldShow = _show()
	for i: int in 60:
		show.tick(DT)
	assert_bool(show.looking_up()).is_true()
	for i: int in 30:
		show.tick(DT)
	assert_bool(show.looking_up()).is_false()


# --- the stage gag ---

## Player 1 presses E (the skill button) for one tick, and lets go.
func _press_e() -> void:
	_p().step(DT, Vector2.ZERO, Vector2.ZERO, false, false, false, true)
	_p().step(DT, Vector2.ZERO, Vector2.ZERO, false, false, false, false)


func test_the_brute_on_the_stage_skips_her_next_look_up_once() -> void:
	_citadel()
	_to_show()
	var show: ScaffoldShow = _show()
	show.tick(DT)  # hears the players
	assert_str(String(_p().active_hero_id())).is_equal("brute")
	_p().global_position = SCAFFOLD + Vector2(0, 30)
	_press_e()
	assert_bool(show.watch.gag_used).is_true()
	assert_str(show.last_stamp.text).is_equal("THE CROWD LOOKS AWAY")
	# Once per show.
	show.last_stamp = null
	_press_e()
	assert_object(show.last_stamp).is_null()
	# Her first look-up is skipped: still down after 3.0 s, up after 2.5 more.
	for i: int in 180:
		show.tick(DT)
	assert_bool(show.looking_up()).is_false()
	assert_int(_act(ClipboardWatch.TRAPDOOR)).is_equal(R.DONE)
	for i: int in 150:
		show.tick(DT)
	assert_bool(show.looking_up()).is_true()


func test_the_vampire_gags_and_the_gunslinger_and_the_crowd_off_stage_do_not() -> void:
	_citadel()
	_to_show()
	var show: ScaffoldShow = _show()
	show.tick(DT)
	# Off the stage: nothing.
	_p().global_position = SCAFFOLD + Vector2(0, ScaffoldShow.STAGE_RADIUS + 40)
	_press_e()
	assert_bool(show.watch.gag_used).is_false()
	_p().global_position = SCAFFOLD + Vector2(0, 30)
	_gs.quests.gate.pretend_hero = &"gunslinger"
	_press_e()
	assert_bool(show.watch.gag_used).is_false()
	_gs.quests.gate.pretend_hero = &"vampire"
	_press_e()
	assert_bool(show.watch.gag_used).is_true()
	assert_str(show.last_stamp.text).is_equal("THE CROWD WEEPS")
	_gs.quests.gate.pretend_hero = &""


func test_no_gag_before_the_show() -> void:
	_citadel()
	_start()
	var show: ScaffoldShow = _show()
	show.tick(DT)
	_p().global_position = SCAFFOLD + Vector2(0, 30)
	_press_e()
	assert_bool(show.try_gag(_p())).is_false()
	assert_object(show.last_stamp).is_null()


func test_no_show_at_night() -> void:
	_citadel()
	_to_show()
	_gs.set_phase(DayPhase.NIGHT)
	var show: ScaffoldShow = _show()
	assert_bool(show.is_running()).is_false()
	assert_int(_act(ClipboardWatch.TRAPDOOR)).is_equal(R.UNKNOWN)
	assert_int(_gs.data.counter(OffWithHisHead.SHOW_ACTIONS)).is_equal(0)
	_gs.set_phase(DayPhase.DAY)
	assert_int(_act(ClipboardWatch.TRAPDOOR)).is_equal(R.DONE)


# --- Dimble ---

func test_dimbles_talks_start_and_end_it() -> void:
	_citadel()
	var lines: Array[String] = await _talk(_dimble())
	assert_bool(lines.any(func(l: String) -> bool: return l.contains("Nobody checks the basket"))).is_true()
	assert_int(_stage()).is_equal(OffWithHisHead.PROPS_STAGE)
	for item: StringName in OffWithHisHead.PROPS:
		_gs.give_key_item(item)
	for action: StringName in ClipboardWatch.ACTIONS:
		_act(action)
	var cores: int = _gs.wallet().cores
	var end: Array[String] = await _talk(_dimble(), 1)
	assert_bool(end.any(func(l: String) -> bool: return l.contains("\"Natural Causes.\""))).is_true()
	assert_bool(_gs.quests.state.is_done(QUEST)).is_true()
	assert_int(_gs.wallet().cores).is_equal(cores + 1)
	assert_int(_on_disk().wallet.cores).is_equal(cores + 1)
	assert_str(String(OffWithHisHead.cause(_gs.data))).is_equal("natural_causes")
	assert_bool(_dimble().is_fainted()).is_false()
	assert_array(_gs.errand_lines()).not_contains(["Off With His Head (Allegedly): " \
		+ _gs.quests.def(QUEST).stages[3].short_text])


# --- quit and continue ---

func _continue() -> void:
	_gs.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	var saved: Dictionary = SaveCodec.to_dict(_gs.data)
	assert_object(SaveCodec.to_dict(_on_disk())).is_equal(saved)
	assert_bool(_gs.continue_game()).is_true()
	_router.start_game()
	_citadel()
	assert_object(SaveCodec.to_dict(_gs.data)).is_equal(saved)


func test_quit_and_continue_at_every_stage_restores_it() -> void:
	_citadel()
	_continue()
	assert_int(_stage()).is_equal(-1)
	assert_object(_spawner().refresh()).is_null()
	# Props stage, the cabbage held: the Sentry stands again, the jam shows.
	_start()
	_gs.clear_cluster(WorldMap.CITADEL, &"outer_ward_c2")
	_prop("CabbageProp").interact(_p())
	_continue()
	assert_int(_stage()).is_equal(OffWithHisHead.PROPS_STAGE)
	assert_bool(_gs.has_key_item(OffWithHisHead.CABBAGE)).is_true()
	assert_bool(_prop("CabbageProp").is_showing()).is_false()
	assert_bool(_prop("JamProp").is_showing()).is_true()
	assert_object(_spawner().refresh()).is_not_null()
	# The show, two actions done: it carries on from the cabbage.
	_gs.give_key_item(OffWithHisHead.JAM)
	_gs.give_key_item(OffWithHisHead.KEY)
	_act(ClipboardWatch.TRAPDOOR)
	_act(ClipboardWatch.FENNICK)
	_continue()
	assert_int(_stage()).is_equal(OffWithHisHead.SHOW_STAGE)
	assert_object(_spawner().refresh()).is_null()
	_show().tick(DT)
	assert_str(String(_show().watch.next_action())).is_equal("cabbage")
	assert_int(_act(ClipboardWatch.TRAPDOOR)).is_equal(R.NOT_YET)
	assert_int(_act(ClipboardWatch.CABBAGE)).is_equal(R.DONE)
	assert_int(_act(ClipboardWatch.JAM)).is_equal(R.DONE)
	# Dimble fainted.
	_continue()
	assert_int(_stage()).is_equal(OffWithHisHead.CERTIFICATE_STAGE)
	assert_bool(_dimble().is_fainted()).is_true()
	assert_bool(_show().is_running()).is_false()
	await _talk(_dimble(), 2)
	_continue()
	assert_bool(_gs.quests.state.is_done(QUEST)).is_true()
	assert_str(String(OffWithHisHead.cause(_gs.data))).is_equal("paperwork")
	assert_int(_gs.wallet().cores).is_equal(1)
	assert_array(_gs.data.stamps).is_equal([&"off_with_his_head"] as Array[StringName])
