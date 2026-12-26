extends GdUnitTestSuite
## Slow half of test/scene/slice3_two_player_test.gd: tests that took 0.2 s or more each
## in the 16 Dec 2026 timing. tools/test.sh dev leaves this folder out.
##
## Slice 3 chunk 20 (plan section 6, chunk 20), the fast parts of the
## acceptance (the main path, persistence and migration runs are in
## test/slow/slice3_acceptance_test.gd):
## - 2P-readiness: two rigs pick their own parties, open their own menus and
##   dialogue at the same time, and share the stamps, quests, key items and
##   the kill count; the Vampire's camp spot counts player 2's party too.
## - The Slice 1 and 2 single-player source scans, extended to the Slice 3
##   folders src/quests, src/npcs, src/boss and src/world.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	_dir = create_temp_dir("slice3_acc_fast_%d" % Time.get_ticks_usec())
	_host = auto_free(Node2D.new())
	add_child(_host)
	_gs = _new_game_state()
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, _host)
	add_child(_router)


func after_test() -> void:
	SaveStoreTestHelper.remove_tree(_dir)


func _new_game_state() -> Node:
	var gs: Node = auto_free(GAME_STATE.new())
	gs.configure(SaveStore.new(_dir))
	add_child(gs)
	return gs


func _region() -> Region:
	return _router.current_region()


func _p(index: int = 1) -> Player:
	return _region().player(index)


func _on_disk() -> SaveData:
	return SaveStore.new(_dir).read().data


func _physics(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## Talks to [param npc] as [param p] to the end. Returns the lines shown.
func _talk(npc: Talkable, p: Player) -> Array[String]:
	p.global_position = npc.global_position + Vector2(0, 30)
	var box: DialogueBox = npc.interact(p)
	assert_object(box).override_failure_message("no box from %s" % npc.name).is_not_null()
	if box == null:
		return []
	# The box opens on the rig that talked, and only there.
	assert_object(box.get_parent()).is_same(p.get_node("HUD"))
	for other: Player in _region().players():
		if other != p:
			assert_bool(other.modal is DialogueBox).is_false()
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


func _kill(e: Enemy, by: Player) -> void:
	e.last_hit_source = by
	e.health.damage(e.health.current)
	e.call(&"_die")


# --- 2P-readiness ---

func _citadel_2p() -> Region:
	_gs.player_count = 2
	_gs.new_game()
	_router.start_game()
	_router.go_to(WorldMap.CITADEL, WorldMap.CITADEL_ENTRY_SPAWN)
	return _region()


func test_two_rigs_pick_their_own_parties_and_open_their_own_menus_and_dialogue() -> void:
	var r: Region = _citadel_2p()
	assert_int(r.players().size()).is_equal(2)
	# Player 2 at camp's bonfire, on the Party page, while player 1 has
	# the coachman's travel menu: each on its own rig, at the same time.
	r = _router.go_to(WorldMap.CAMP, &"camp_fire") as Region
	var fire: Campfire = r.campfire(&"camp")
	_p(2).global_position = fire.global_position + Vector2(0, 24)
	fire.interact(_p(2))
	var menu: CampfireMenu = _p(2).modal as CampfireMenu
	assert_object(menu).is_not_null()
	assert_object(menu.get_parent()).is_same(_p(2).get_node("HUD"))
	var coachman: Coachman = r.carriage_stop(&"camp").coachman()
	_p(1).global_position = coachman.global_position + Vector2(0, 30)
	coachman.interact(_p(1))
	var travel: CarriageMenu = _p(1).modal as CarriageMenu
	assert_object(travel).is_not_null()
	assert_object(travel.get_parent()).is_same(_p(1).get_node("HUD"))
	assert_object(_p(2).modal).is_same(menu)
	# Player 2 puts the Gunslinger in front; player 1's party is untouched.
	menu.select_item("Party")
	menu.choose()
	menu.select(menu.pending.recruited.find(&"gunslinger"))
	menu.choose()
	menu.back()
	assert_array(_p(2).party_ids()).is_equal([&"gunslinger", &"brute"] as Array[StringName])
	assert_array(_p(1).party_ids()).is_equal([&"brute", &"gunslinger"] as Array[StringName])
	assert_array(_gs.party_for(2)).is_equal([&"gunslinger", &"brute"] as Array[StringName])
	assert_array(_gs.data.party).is_equal([&"brute", &"gunslinger"] as Array[StringName])
	assert_object(_p(1).modal).is_same(travel)
	menu.close()
	travel.close()
	# In the city player 1 talks to Primus.
	r = _router.go_to(WorldMap.CITADEL, WorldMap.CITADEL_ENTRY_SPAWN) as Region
	var primus: Coachman = r.carriage_stop(&"citadel_wharf").coachman()
	_p(1).global_position = primus.global_position + Vector2(0, 30)
	var box: DialogueBox = primus.interact(_p(1))
	assert_object(box).is_not_null()
	assert_object(box.get_parent()).is_same(_p(1).get_node("HUD"))
	assert_object(_p(1).modal).is_same(box)
	# Player 2 talks to Edmund (Slice 4: the notaries are gone) while player
	# 1's box is still open: two boxes, one on each rig.
	var edmund: Talkable = r.get_node("Edmund") as Talkable
	_p(2).global_position = edmund.global_position + Vector2(0, 30)
	var box2: DialogueBox = edmund.interact(_p(2))
	assert_object(box2).is_not_null()
	assert_object(box2.get_parent()).is_same(_p(2).get_node("HUD"))
	assert_object(_p(1).modal).is_same(box)
	assert_object(_p(2).modal).is_same(box2)
	await _drive(box2)
	await _drive(box)
	assert_bool(_p(1).has_modal()).is_false()
	assert_int(_gs.quests.state.stage(Collateral.QUEST)).is_equal(Collateral.WARD_STAGE)
	assert_bool(_gs.has_key_item(Collateral.LOAF)).is_true()
	# The unlock is the save's: player 2 now gets player 1's travel menu.
	_p(2).global_position = primus.global_position + Vector2(0, 30)
	primus.interact(_p(2))
	assert_bool(_p(2).modal is CarriageMenu).is_true()
	assert_object((_p(2).modal as Node).get_parent()).is_same(_p(2).get_node("HUD"))
	assert_bool(_p(1).has_modal()).is_false()


func test_two_rigs_share_the_stamps_quests_key_items_and_kill_count() -> void:
	var r: Region = _citadel_2p()
	# Each player gets one stamp a different way (Slice 4: the notaries are
	# gone): player 1 starts Off With His Head, player 2 stages the show;
	# player 1 takes F1's +1 Stamp.
	await _talk(r.get_node("Dimble") as Talkable, _p(1))
	for item: StringName in OffWithHisHead.PROPS:
		_gs.give_key_item(item)
	var show: ScaffoldShow = r.get_node("ScaffoldShow") as ScaffoldShow
	for action: StringName in ClipboardWatch.ACTIONS:
		var spot: ScaffoldSpot = show.spot(action)
		_p(2).global_position = spot.global_position + Vector2(0, 12)
		assert_int(spot.interact(_p(2))).is_equal(ClipboardWatch.Result.DONE)
	var panel: TuningPanel = r.get_node("TuningPanel") as TuningPanel
	panel.add_stamp()
	assert_array(_gs.data.stamps).contains_exactly_in_any_order(
		[&"off_with_his_head", &"debug_1"])
	assert_bool(_gs.has_key_item(&"appointment_slip")).is_true()
	assert_int(_gs.quests.state.stage(&"quest_appointment")).is_equal(1)
	# Player 1 fills in Dimble's certificate.
	await _talk(r.get_node("Dimble") as Talkable, _p(1))
	assert_bool(_gs.quests.state.is_done(OffWithHisHead.QUEST)).is_true()
	# Player 2 asks the clerk: he sees the shared slip with two stamps.
	var lines: Array[String] = await _talk(r.get_node("GateClerk") as Talkable, _p(2))
	assert_str(lines[0]).contains("Two stamps")
	# Player 1 finishes the slip; player 2 hands it over.
	panel.add_stamp()
	lines = await _talk(r.get_node("GateClerk") as Talkable, _p(2))
	assert_str(lines[0]).contains("Three stamps")
	assert_bool(_gs.data.flag(&"appointment_kept")).is_true()
	assert_bool(_gs.has_key_item(&"appointment_slip")).is_false()
	assert_bool(_gs.quests.state.is_done(&"quest_appointment")).is_true()
	assert_array(_gs.errand_lines()).is_equal([QuestRules.NO_ERRANDS])
	# One kill each counts once in the region's shared kill count.
	var members: Array[Enemy] = r.cluster(&"wharf_c3").living_members()
	var before: int = _gs.region(WorldMap.CITADEL).kill_count
	_kill(members[0], _p(1))
	_kill(members[1], _p(2))
	assert_int(_gs.region(WorldMap.CITADEL).kill_count).is_equal(before + 2)
	var disk: SaveData = _on_disk()
	assert_int(disk.stamps.size()).is_equal(3)
	assert_bool(disk.flag(&"appointment_kept")).is_true()
	assert_array(disk.key_items).is_empty()


# --- source scans: no single-player assumption in the Slice 3 folders ---

const SLICE3_FOLDERS: Array[String] = ["res://src/quests", "res://src/npcs", "res://src/boss", "res://src/world"]

## The Slice 1 and 2 single-player scans (slice1_acceptance_test.gd,
## slice2_acceptance_test.gd).
const SINGLE_PLAYER_PATTERNS: Array[String] = [
	"get_first_node_in_group",
	"get_nodes_in_group\\(\\s*&?\"players\"\\s*\\)\\s*(\\[|\\.front\\(|\\.back\\(|\\.pick_random\\()",
	"\"p[12]_",
]


static func _scripts(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for sub: String in DirAccess.get_directories_at(dir):
		out.append_array(_scripts(dir.path_join(sub)))
	for file: String in DirAccess.get_files_at(dir):
		if file.ends_with(".gd"):
			out.append(dir.path_join(file))
	return out


## The file without comments (GDScript strings in this project never hold "#").
static func _code(text: String) -> String:
	var lines: PackedStringArray = text.split("\n")
	for i: int in lines.size():
		var hash_at: int = lines[i].find("#")
		if hash_at >= 0:
			lines[i] = lines[i].substr(0, hash_at)
	return "\n".join(lines)


func _single_player_offenders(files: PackedStringArray) -> Array[String]:
	var offenders: Array[String] = []
	for pattern: String in SINGLE_PLAYER_PATTERNS:
		var regex := RegEx.create_from_string(pattern)
		for path: String in files:
			if regex.search(_code(FileAccess.get_file_as_string(path))) != null:
				offenders.append("%s: %s" % [path, pattern])
	return offenders
