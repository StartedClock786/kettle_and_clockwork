extends GdUnitTestSuite
## Slice 3 chunk 14 (plan section 4.12): the Seal and the Bridge-Keeper in
## play, in the Lab with a real GameState. Without the Seal the drawbridge
## stays up and blocks the moat; holding the Seal (from the boss or F1), a
## talk with the Bridge-Keeper takes it, the flag is saved, the notice is
## stamped VOID and the bridge lowers over 2 s, then is walkable for good;
## after Continue it is down at once. Past it, a 20-tile stub ends at the
## Whispering Briar sign.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const TICK: float = 1.0 / 60.0

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	_dir = create_temp_dir("bridge_%d" % Time.get_ticks_usec())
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


func _p1() -> Player:
	return _region().player(1)


func _lab() -> Region:
	_gs.new_game()
	_router.start_game()
	_router.go_to(WorldMap.LAB, WorldMap.LAB_START_SPAWN)
	return _region()


func _on_disk() -> SaveData:
	return SaveStore.new(_dir).read().data


func _bridge() -> Drawbridge:
	return _region().get_node("LabDrawbridge") as Drawbridge


func _keeper() -> BridgeKeeper:
	return _region().get_node("LabBridgeKeeper") as BridgeKeeper


## Talks to the Bridge-Keeper as [param p] (player 1 by default) to the end.
## Returns the lines shown.
func _talk(p: Player = null) -> Array[String]:
	if p == null:
		p = _p1()
	p.global_position = _keeper().global_position + Vector2(0, 24)
	var box: DialogueBox = _keeper().interact(p)
	assert_object(box).is_not_null()
	box.auto_step = false
	var lines: Array[String] = []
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


## Walks player 1 east from just west of the moat for [param ticks] ticks;
## returns where it ends up.
func _walk_east(ticks: int) -> Vector2:
	var p: Player = _p1()
	p.global_position = _bridge().global_position + Vector2(-90, 0)
	for i: int in ticks:
		p.step(TICK, Vector2.RIGHT, Vector2.ZERO, false)
	return p.global_position


## Steps the bridge until it is down (at most 3 s of ticks).
func _lower_fully() -> int:
	var ticks: int = 0
	while not _bridge().is_lowered() and ticks < 180:
		_bridge().step(TICK)
		ticks += 1
	return ticks


func _errands() -> Array[String]:
	_region().campfire(WorldMap.LAB_CAMPFIRE).interact(_p1())
	var menu: CampfireMenu = _p1().modal as CampfireMenu
	menu.select_item("Ledger")
	menu.choose()
	menu.select_item(CampfireMenu.ERRANDS_PAGE)
	menu.choose()
	var lines: Array[String] = menu.info_lines()
	menu.close()
	return lines


# --- the Lab's pieces ---

func test_the_bridge_spans_the_only_gap_in_the_lab_moat() -> void:
	var lab: Region = _lab()
	var bridge: Drawbridge = _bridge()
	assert_str(String(bridge.lowered_flag)).is_equal("bridge_citadel_lowered")
	assert_bool(bridge.is_in_group(&"poi")).is_true()
	# The gap the bridge spans: tiles x 59 to 61, y 29 to 30, all floor.
	var tile: float = float(Region.TILE)
	var span := Rect2(bridge.global_position - bridge.size / 2.0, bridge.size)
	assert_object(span).is_equal(Rect2(59 * tile, 29 * tile, 3 * tile, 2 * tile))
	for x: int in range(59, 62):
		for y: int in range(1, 39):
			var in_gap: bool = y == 29 or y == 30
			assert_bool(lab.is_interior_wall(Vector2i(x, y))) \
					.override_failure_message("%d,%d" % [x, y]).is_equal(not in_gap)


func test_past_the_moat_a_twenty_tile_stub_ends_at_the_briar_sign() -> void:
	var lab: Region = _lab()
	# The stub: tiles x 62 to 81 (20 tiles) on rows 28 to 31; walls above and
	# below it, the border wall at its end.
	for x: int in range(62, 82):
		for y: int in range(1, 39):
			var in_stub: bool = y >= 28 and y <= 31
			assert_bool(lab.is_interior_wall(Vector2i(x, y))) \
					.override_failure_message("%d,%d" % [x, y]).is_equal(not in_stub)
	assert_int(lab.cols).is_equal(83)
	var sign_post: Signpost = lab.get_node("BriarSign") as Signpost
	assert_str(sign_post.text).is_equal("WHISPERING BRIAR — Closed for audit. Reopening soon.")
	var cell := Vector2i(int(sign_post.global_position.x) / Region.TILE,
		int(sign_post.global_position.y) / Region.TILE)
	assert_int(cell.x).is_greater_equal(78)
	assert_bool(lab.is_interior_wall(cell)).is_false()


func test_the_keeper_stands_by_the_raised_bridge_on_the_near_side() -> void:
	_lab()
	var keeper: BridgeKeeper = _keeper()
	assert_str(String(keeper.npc_id)).is_equal("bridge_keeper")
	assert_str(keeper.speaker_name).is_equal("Bridge-Keeper")
	assert_bool(keeper.is_in_group(&"talkables")).is_true()
	assert_bool(keeper.is_in_group(&"poi")).is_true()
	assert_float(keeper.global_position.x).is_less(_bridge().global_position.x - _bridge().size.x / 2.0)
	assert_float(keeper.global_position.distance_to(_bridge().global_position)).is_less(128.0)
	assert_bool(_bridge().is_lowered()).is_false()
	assert_bool(_bridge().is_blocking()).is_true()
	assert_bool(_bridge().notice_void()).is_false()


# --- without the Seal ---

func test_without_the_seal_the_bridge_stays_up_and_blocks() -> void:
	_lab()
	await get_tree().physics_frame
	assert_bool(_wall_at(_bridge().global_position)).is_true()
	var lines: Array[String] = await _talk()
	assert_str(lines[0]).contains("foreclosed")
	assert_bool(_gs.data.flag(Drawbridge.CITADEL_FLAG)).is_false()
	for i: int in 3:
		await get_tree().physics_frame
	assert_bool(_bridge().is_lowering()).is_false()
	assert_bool(_bridge().is_blocking()).is_true()
	assert_bool(_wall_at(_bridge().global_position)).is_true()
	# Walking at it, the party stops at the water's edge.
	var at: Vector2 = _walk_east(90)
	assert_float(at.x).is_less(_bridge().global_position.x - _bridge().size.x / 2.0)
	# The quest does not start from a talk alone.
	assert_int(_gs.quests.state.stage(BridgeKeeper.QUEST)).is_equal(-1)


# --- with the Seal ---

func test_the_seal_from_the_boss_is_the_one_the_keeper_takes() -> void:
	assert_str(String(BossArena.SEAL)).is_equal("foreclosure_seal")
	var def: QuestDef = (load("res://src/data/quest_catalog.tres") as QuestCatalog).quest(BridgeKeeper.QUEST)
	assert_array(Array(def.stages[1].take_items)).is_equal([BossArena.SEAL])
	assert_array(Array(def.stages[1].set_flags)).is_equal([Drawbridge.CITADEL_FLAG])


func test_holding_the_seal_puts_the_keeper_on_the_errands_page() -> void:
	_lab()
	var panel: TuningPanel = _region().get_node("TuningPanel") as TuningPanel
	assert_bool(panel.give_seal()).is_true()
	var lines: Array[String] = _errands()
	assert_bool(lines.has("The Foreclosed Bridge: Take the Foreclosure Seal to the Bridge-Keeper at Floodgate Wharf.")) \
			.override_failure_message(str(lines)).is_true()


func test_with_the_seal_the_keeper_takes_it_and_the_bridge_lowers() -> void:
	_lab()
	_gs.give_key_item(BossArena.SEAL)
	# Stepped by hand from here, so the ticks can be counted.
	_bridge().set_physics_process(false)
	var started: Array[bool] = []
	var down: Array[bool] = []
	_bridge().lowering_started.connect(func() -> void: started.append(true))
	_bridge().lowered.connect(func() -> void: down.append(true))
	var lines: Array[String] = await _talk()
	assert_str(lines[0]).contains("Foreclosure Seal")
	# The Seal is gone and the flag is saved.
	assert_bool(_gs.has_key_item(BossArena.SEAL)).is_false()
	assert_bool(_gs.data.flag(Drawbridge.CITADEL_FLAG)).is_true()
	assert_bool(_gs.quests.state.is_done(BridgeKeeper.QUEST)).is_true()
	var disk: SaveData = _on_disk()
	assert_bool(disk.flag(Drawbridge.CITADEL_FLAG)).is_true()
	assert_array(disk.key_items).not_contains([BossArena.SEAL])
	# The notice is stamped VOID and it starts down, still blocking.
	_bridge().step(TICK)
	assert_array(started).has_size(1)
	assert_bool(_bridge().notice_void()).is_true()
	assert_bool(_bridge().is_lowering()).is_true()
	assert_bool(_bridge().is_blocking()).is_true()
	# About 2 s later it is down and walkable.
	var ticks: int = 1 + _lower_fully()
	assert_int(ticks).is_between(119, 121)
	assert_array(down).has_size(1)
	assert_bool(_bridge().is_lowered()).is_true()
	assert_bool(_bridge().is_blocking()).is_false()
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_bool(_wall_at(_bridge().global_position)).is_false()
	var at: Vector2 = _walk_east(90)
	assert_float(at.x).is_greater(_bridge().global_position.x + _bridge().size.x / 2.0)
	# For good: the keeper only chats now, and the bridge stays down.
	var after: Array[String] = await _talk()
	assert_str(after[0]).contains("stays down")
	assert_bool(_bridge().is_lowered()).is_true()
	assert_array(down).has_size(1)


func test_the_bridge_lowers_on_its_own_physics_ticks() -> void:
	_lab()
	_gs.give_key_item(BossArena.SEAL)
	await _talk()
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_bool(_bridge().is_lowering()).is_true()
	assert_float(_bridge().progress()).is_greater(0.0)
	assert_float(_bridge().progress()).is_less(0.5)


func test_after_continue_the_bridge_is_already_down() -> void:
	_lab()
	_gs.give_key_item(BossArena.SEAL)
	await _talk()
	assert_bool(_gs.continue_game()).is_true()
	_router.start_game()
	_router.go_to(WorldMap.LAB, WorldMap.LAB_START_SPAWN)
	var bridge: Drawbridge = _bridge()
	assert_bool(bridge.is_lowered()).is_true()
	assert_bool(bridge.is_lowering()).is_false()
	assert_bool(bridge.is_blocking()).is_false()
	assert_bool(bridge.notice_void()).is_true()
	await get_tree().physics_frame
	assert_bool(_wall_at(bridge.global_position)).is_false()
	assert_bool(_gs.has_key_item(BossArena.SEAL)).is_false()


func test_a_seal_held_before_the_quest_existed_still_lowers_the_bridge() -> void:
	# A save that got the Seal before chunk 14 holds it with the quest
	# unstarted: his dialogue starts the quest, the talk completes it.
	_lab()
	_gs.data.key_items.append(BossArena.SEAL)
	assert_int(_gs.quests.state.stage(BridgeKeeper.QUEST)).is_equal(-1)
	await _talk()
	assert_bool(_gs.has_key_item(BossArena.SEAL)).is_false()
	assert_bool(_gs.data.flag(Drawbridge.CITADEL_FLAG)).is_true()
	assert_bool(_gs.quests.state.is_done(BridgeKeeper.QUEST)).is_true()


func test_any_player_can_hand_over_the_seal() -> void:
	# 2P-readiness: the Seal is in the one shared save; the box opens on the
	# rig that talked.
	_gs.player_count = 2
	_lab()
	_gs.give_key_item(BossArena.SEAL)
	var p2: Player = _region().player(2)
	assert_object(p2).is_not_null()
	await _talk(p2)
	assert_bool(_p1().has_modal()).is_false()
	assert_bool(_gs.data.flag(Drawbridge.CITADEL_FLAG)).is_true()
	_lower_fully()
	assert_bool(_bridge().is_lowered()).is_true()
