extends GdUnitTestSuite
## Slice 3 chunk 19 (plan chunk 19 "every interior loads, has an exit back to
## the right door"), the slow half: from the Citadel, through every one of
## the 42 doors on foot (the player stepped onto the door's gate and the
## physics left to carry it), then out by the interior's own exit, landing at
## that door's spawn in the Citadel. About 42 scene changes each way, so it
## lives in test/slow. Also here: every interior loaded through the router
## with the party standing in it, every NPC's dialogue (keepers, the Customs
## Clerk, the Countess) under four save states for every active hero, and a
## real talk with a keeper through the interact sensor. The fast checks are
## in test/scene/citadel_interiors_test.gd.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
## The fast suite's lists of the doc's interiors (section 7).
const ROOMS: GDScript = preload("res://test/scene/citadel_interiors_test.gd")
const HEROES: Array[String] = ["brute", "gunslinger", "vampire"]
const HERO_NAMES: Array[String] = ["Brute", "Gunslinger", "Vampire"]

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	_dir = create_temp_dir("interiors_slow_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	_host = auto_free(Node2D.new())
	add_child(_host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, _host)
	add_child(_router)


func after_test() -> void:
	SaveStoreTestHelper.remove_tree(_dir)


func _region() -> Region:
	return _router.current_region()


func _p() -> Player:
	return _region().player(1)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## The spawn inside [param id] its city door leads to.
func _inside_spawn(id: StringName) -> StringName:
	return WorldMap.TALLY_WORKS_DOOR_SPAWN if id == WorldMap.GREAT_TALLY_WORKS else &"door"


func _all_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in ROOMS.STORY:
		out.append(id)
	for id: StringName in ROOMS.SHELLS:
		out.append(id)
	return out


func _talkables(root: Node) -> Array[Talkable]:
	var out: Array[Talkable] = []
	for node: Node in root.find_children("*", "", true, false):
		if node is Talkable:
			out.append(node as Talkable)
	return out


## Every line of [param title] in [param res] for [param ctx], as
## "Speaker: text"; at most 200 (a loop fails the test). At a choice the
## first response is taken (chunk 7: Pendleworth asks "Any luck?").
func _run(res: DialogueResource, title: String, ctx: DialogueContext) -> Array[String]:
	var out: Array[String] = []
	var line: DialogueLine = await DialogueBox.manager().get_next_dialogue_line(res, title, [ctx])
	while line != null and out.size() < 200:
		out.append("%s: %s" % [line.character, line.text])
		var next: String = line.next_id
		if not line.responses.is_empty():
			next = (line.responses[0] as DialogueResponse).next_id
		line = await DialogueBox.manager().get_next_dialogue_line(res, next, [ctx])
	assert_int(out.size()).override_failure_message("%s never ends" % title).is_less(200)
	return out


func _speakers(lines: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for l: String in lines:
		out.append(l.split(": ", true, 1)[0])
	return out


## Save states to run every dialogue under: a New Game, the Vampire rescue
## half way (stage 2, the clerk's ledger page), the alarm raised, and
## everything done (the Vampire recruited, the boss beaten, the bridge down).
func _states() -> Array[SaveData]:
	var fresh := SaveData.new()
	# Slice 4 chunk 6: Collateral at the Matron's stage, Ivy's scene, done.
	# Chunk 7: Pending Deceased at the windows (after a rejection), at
	# Window 1, done. Chunk 11: The Glorious Heritage Tour inside the Hall
	# of Smiles (its exhibit seen), inside the Guest Wing (not yet), done
	# with the truth kept. Chunk 14: The Skeleton in the Closet at the Gala
	# stage (dressed), at the reunion after the Delivery, done by the Dance.
	# Chunk 15: Overtime at the hatch, at the repairs, done with the Kettle
	# tune.
	var mid := SaveData.new()
	mid.quests[&"quest_vampire_rescue"] = {"stage": 2, "done": false}
	mid.quests[Collateral.QUEST] = {"stage": Collateral.WARD_STAGE, "done": false}
	mid.quests[PendingDeceased.QUEST] = {"stage": PendingDeceased.CHAIN_STAGE, "done": false}
	mid.set_counter(PendingDeceased.TICKET, 9813)
	mid.quests[HeritageTour.QUEST] = {"stage": HeritageTour.TOUR_STAGE, "done": false}
	mid.set_counter(HeritageTour.PLAQUES, 1)
	mid.set_counter(HeritageTour.EXHIBITS, 2)
	mid.quests[EnGarde.QUEST] = {"stage": EnGarde.BOUTS_STAGE, "done": false}
	mid.set_counter(EnGarde.BOUTS, 1)
	mid.quests[SkeletonCloset.QUEST] = {"stage": SkeletonCloset.GALA_STAGE, "done": false}
	mid.set_flag(SkeletonCloset.DRESSED, true)
	mid.quests[Overtime.QUEST] = {"stage": Overtime.HATCH_STAGE, "done": false}
	var alarm := SaveData.new()
	alarm.quests[&"quest_vampire_rescue"] = {"stage": 7, "done": false}
	alarm.quests[Collateral.QUEST] = {"stage": Collateral.WINDOW_STAGE, "done": false}
	alarm.quests[PendingDeceased.QUEST] = {"stage": PendingDeceased.FINAL_STAGE, "done": false}
	alarm.set_flag(&"gaol_alarm_raised", true)
	alarm.quests[HeritageTour.QUEST] = {"stage": HeritageTour.TOUR_STAGE, "done": false}
	alarm.set_counter(HeritageTour.PLAQUES, 2)
	alarm.set_counter(HeritageTour.EXHIBITS, 2)
	alarm.quests[EnGarde.QUEST] = {"stage": EnGarde.PARDON_STAGE, "done": false}
	alarm.set_flag(EnGarde.route_flag(EnGarde.CROWD), true)
	alarm.set_flag(EnGarde.PARDONED, true)
	alarm.quests[SkeletonCloset.QUEST] = {"stage": SkeletonCloset.REUNION_STAGE, "done": false}
	alarm.set_flag(SkeletonCloset.route_flag(SkeletonCloset.DELIVERY), true)
	alarm.set_flag(SkeletonCloset.AT_GALA, true)
	alarm.quests[Overtime.QUEST] = {"stage": Overtime.REPAIRS_STAGE, "done": false}
	alarm.set_counter(Overtime.REPAIRS, 1)
	var done := SaveData.new()
	done.quests[&"quest_vampire_rescue"] = {"stage": 9, "done": true}
	done.quests[Collateral.QUEST] = {"stage": Collateral.STAGE_COUNT, "done": true}
	done.quests[PendingDeceased.QUEST] = {"stage": PendingDeceased.STAGE_COUNT, "done": true}
	done.set_flag(Collateral.LEFT_FLAG, true)
	done.quests[HeritageTour.QUEST] = {"stage": HeritageTour.STAGE_COUNT, "done": true}
	done.set_counter(HeritageTour.PLAQUES, 4)
	done.set_counter(HeritageTour.EXHIBITS, 4)
	done.set_flag(QuestRules.choice_flag(HeritageTour.QUEST, HeritageTour.TRUTH), true)
	done.quests[EnGarde.QUEST] = {"stage": EnGarde.STAGE_COUNT, "done": true}
	done.set_flag(EnGarde.route_flag(EnGarde.DUEL), true)
	done.quests[SkeletonCloset.QUEST] = {"stage": SkeletonCloset.STAGE_COUNT, "done": true}
	done.set_flag(SkeletonCloset.route_flag(SkeletonCloset.DANCE), true)
	done.quests[Overtime.QUEST] = {"stage": Overtime.STAGE_COUNT, "done": true}
	done.set_flag(QuestRules.choice_flag(Overtime.QUEST, Overtime.KETTLE_TUNE), true)
	# Chunk 18: every shop gag spent, Off With His Head done (the Head Cook).
	for shop: StringName in ShopSecrets.GAG_SHOPS:
		done.set_flag(ShopSecrets.flag(shop), true)
	done.quests[OffWithHisHead.QUEST] = {"stage": OffWithHisHead.STAGE_COUNT, "done": true}
	done.set_flag(QuestRules.choice_flag(OffWithHisHead.QUEST, OffWithHisHead.CABBAGE_CAUSE), true)
	alarm.quests[OffWithHisHead.QUEST] = {"stage": OffWithHisHead.PROPS_STAGE, "done": false}
	done.roster.append(&"vampire")
	for f: StringName in [&"hero_vampire_recruited", &"falls_ledge_open",
			&"boss_tax_collector_defeated", &"bridge_citadel_lowered", &"appointment_kept"]:
		done.set_flag(f, true)
	return [fresh, mid, alarm, done]


func test_every_interior_loads_and_the_party_stands_inside_it() -> void:
	_gs.new_game()
	_router.start_game()
	var t0: int = Time.get_ticks_msec()
	for id: StringName in _all_ids():
		_router.go_to(id, _inside_spawn(id))
		var r: Region = _region()
		assert_str(String(r.region_id)).override_failure_message(String(id)).is_equal(String(id))
		assert_object(r.spawn_marker(_inside_spawn(id))).override_failure_message(String(id)).is_not_null()
		assert_vector(_p().global_position).is_equal(r.spawn_marker(_inside_spawn(id)).global_position)
		assert_bool(Rect2(Vector2.ZERO, r.world_size()).has_point(_p().global_position)).is_true()
		# Standing at the door no NPC is close enough to talk to by accident.
		for t: Talkable in _talkables(r):
			assert_float(t.global_position.distance_to(_p().global_position)) \
				.override_failure_message(String(id)).is_greater(t.prompt_radius)
	prints("chunk 19: 42 interiors loaded in", Time.get_ticks_msec() - t0, "ms")


# --- the NPCs ---


func test_every_npcs_dialogue_runs_to_its_end_for_every_active_hero() -> void:
	_gs.new_game()
	_router.start_game()
	var runs: int = 0
	for id: StringName in _all_ids():
		_router.go_to(id, _inside_spawn(id))
		# Who may speak in this room: its people and the heroes (the Matron
		# speaks up during Ivy's scene, chunk 6).
		var in_room: Array[String] = []
		for other: Talkable in _talkables(_region()):
			in_room.append(other.speaker_name)
		for t: Talkable in _talkables(_region()):
			var res: DialogueResource = t.dialogue_resource
			if res == null:
				res = load(t.dialogue_file) as DialogueResource
			assert_object(res).override_failure_message(String(id)).is_not_null()
			for data: SaveData in _states():
				# Slice 4 chunk 18: by day and by night.
				for phase: StringName in [DayPhase.DAY, DayPhase.NIGHT]:
					data.time_phase = phase
					for i: int in HEROES.size():
						var lines: Array[String] = await _run(res, t.start_title,
							DialogueContext.make(HEROES[i], data))
						assert_int(lines.size()).override_failure_message(
							"%s / %s: no lines" % [id, t.npc_id]).is_greater(0)
						for s: String in _speakers(lines):
							assert_bool(s == t.speaker_name or s in HERO_NAMES or s in in_room) \
								.override_failure_message("%s, %s, %s: %s speaks" % [id, phase, HEROES[i], s]).is_true()
						runs += 1
	# 51 NPCs (24 keepers, the clerk, the Countess; chunk 6: Ivy, the Matron,
	# the ledger; chunk 7: Pendleworth, Mrs. Higgle and four read clues;
	# chunk 9: the roster, the orderly, the helmet shelf, the Quartermaster;
	# chunk 11: each interior stop's exhibit, plaque and Dossie's twin;
	# chunk 13: Florian and Herald Trumpington; chunk 14: Mortimer, Lord
	# Pompington and the Duchess in the ballroom; chunk 15: the hatch in the
	# Great Tally Works; chunk 18: the nine shop gags and the Head Cook)
	# x 4 states x 2 phases x 3 heroes.
	assert_int(runs).is_equal(61 * 4 * 2 * 3)



func test_a_keeper_talks_through_the_interact_sensor_and_pays_nothing() -> void:
	_gs.new_game()
	_router.start_game()
	_router.go_to(&"madame_fortuna", &"door")
	var keeper: ShopKeeper = _region().get_node("ShopKeeper") as ShopKeeper
	var talked: Array[StringName] = []
	keeper.talked.connect(func(npc: StringName, _pl: Player) -> void: talked.append(npc))
	var cores: int = _gs.wallet().cores
	var shards: int = _gs.wallet().shards
	_p().global_position = keeper.global_position + Vector2(0, 40)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_bool(keeper.is_prompt_showing()).is_true()
	assert_bool(_p().try_interact()).is_true()
	var box: DialogueBox = _p().modal as DialogueBox
	assert_object(box).is_not_null()
	box.auto_step = false
	var speakers: Array[String] = []
	box.line_shown.connect(func(character: String, _text: String) -> void: speakers.append(character))
	var ended: Array[bool] = []
	box.finished.connect(func() -> void: ended.append(true))
	for i: int in 60:
		if not ended.is_empty():
			break
		box.press_dash()
		box.press_interact()
		await get_tree().process_frame
	assert_array(ended).has_size(1)
	assert_array(talked).is_equal([&"madame_fortuna_keeper"])
	assert_bool(speakers.has("Madame Fortuna")).is_true()
	assert_bool(speakers.has("Brute")).is_true()
	assert_int(_gs.wallet().cores).is_equal(cores)
	assert_int(_gs.wallet().shards).is_equal(shards)
	assert_bool(_p().has_modal()).is_false()


func test_every_door_walks_in_and_back_out_to_itself() -> void:
	_gs.new_game()
	# The gaol's door is behind the falls until the ledge is open (chunk 18).
	_gs.data.set_flag(FallsCurtain.LEDGE_FLAG, true)
	_gs.data.set_flag(VampireRescue.ARRIVED_FLAG, true)
	_router.start_game()
	_router.go_to(WorldMap.CITADEL, WorldMap.CITADEL_ENTRY_SPAWN)
	var doors: Dictionary = {}  # interior id -> door gate's node path
	for gate: RegionGate in _region().gates():
		if gate.target_scene != WorldMap.CAMP:
			doors[gate.target_scene] = _region().get_path_to(gate)
	assert_int(doors.size()).is_equal(42)
	for id: StringName in doors:
		await _frames(1)  # the physics space sees the new scene's bodies first
		var gate: RegionGate = _region().get_node(doors[id] as NodePath) as RegionGate
		var back_spawn: StringName = gate.target_spawn
		_p().global_position = gate.global_position
		await _frames(3)
		assert_str(String(_router.current_scene_id)).override_failure_message(
			"door to %s" % id).is_equal(String(id))
		var inside: Region = _region()
		assert_vector(_p().global_position).is_equal(inside.spawn_marker(back_spawn).global_position)
		await _frames(1)
		var exit: RegionGate = null
		# The way out to the Citadel (chunk 15: the Works also has the hatch
		# gate up into the bell train).
		for g: RegionGate in inside.gates():
			if g.target_scene == WorldMap.CITADEL:
				exit = g
		var out_spawn: StringName = exit.target_spawn  # the interior goes when we leave
		_p().global_position = exit.global_position
		await _frames(3)
		assert_str(String(_router.current_scene_id)).override_failure_message(
			"out of %s" % id).is_equal("citadel")
		var landed: SpawnMarker = _region().spawn_marker(out_spawn)
		assert_vector(_p().global_position).override_failure_message(String(id)) \
			.is_equal(landed.global_position)
		# Back by its own door, not some other one.
		var door_now: RegionGate = _region().get_node(doors[id] as NodePath) as RegionGate
		assert_float(landed.global_position.distance_to(door_now.global_position)) \
			.override_failure_message(String(id)).is_less(100.0)
