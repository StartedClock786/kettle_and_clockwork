extends GdUnitTestSuite
## Slice 3 chunk 10 (plan section 4.9): carriages in play, in the Lab and
## camp with a real GameState and router. Camp's stop is unlocked at New
## Game; the first talk with a coachman unlocks his stop (saved, once); after
## that Interact opens the travel menu on that rig only, listing the unlocked
## stops grouped by region; "(here)" does nothing; a trip lands at the stop's
## spawn in the right scene, keeps HP, does not rest or move the respawn
## point; the style changes only the look; a family's coachmen share one
## sprite and differ by first name.
##
## Tests of 0.2 s or more (16 Dec 2026 timing) are in test/slow/carriage_slow_test.gd;
## tools/test.sh dev leaves that folder out.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const CITADEL_STYLE: String = "res://src/data/carriage_style_citadel.tres"

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	_dir = create_temp_dir("carriage_%d" % Time.get_ticks_usec())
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


func _p(index: int = 1) -> Player:
	return _region().player(index)


func _lab() -> Region:
	_gs.new_game()
	_router.start_game()
	_router.go_to(WorldMap.LAB, WorldMap.LAB_START_SPAWN)
	return _region()


func _on_disk() -> SaveData:
	return SaveStore.new(_dir).read().data


func _stop(id: StringName) -> CarriageStop:
	return _region().carriage_stop(id)


## Talks to [param stop]'s coachman as [param player] to the end.
func _talk(stop: CarriageStop, player: Player = null) -> void:
	var who: Player = player if player != null else _p()
	var box: DialogueBox = stop.coachman().interact(who)
	assert_object(box).is_not_null()
	box.auto_step = false
	var ended: Array[bool] = []
	box.finished.connect(func() -> void: ended.append(true))
	for i: int in 60:
		if not ended.is_empty():
			break
		box.press_dash()
		box.press_interact()
		await get_tree().process_frame
	assert_array(ended).has_size(1)


func _menu(stop: CarriageStop, player: Player = null) -> CarriageMenu:
	var who: Player = player if player != null else _p()
	assert_object(stop.coachman().interact(who)).is_null()
	return who.modal as CarriageMenu


## Waits for the router's deferred trip.
func _settle() -> void:
	await get_tree().process_frame
	await get_tree().process_frame


# --- placement ---

func test_every_world_map_stop_is_in_its_scene_with_its_coachman_and_spawn() -> void:
	for id: StringName in WorldMap.CARRIAGE_STOPS:
		var info: Array = WorldMap.CARRIAGE_STOPS[id] as Array
		var scene: Region = auto_free(
			(load(WorldMap.scene_path(info[0] as StringName)) as PackedScene).instantiate()) as Region
		var found: CarriageStop = null
		for node: Node in scene.find_children("*", "Node2D", true, false):
			if node is CarriageStop and (node as CarriageStop).stop_id == id:
				found = node as CarriageStop
		assert_object(found).override_failure_message(String(id)).is_not_null()
		assert_object(found.coachman()).override_failure_message(String(id)).is_not_null()
		assert_object(found.spawn_marker()).override_failure_message(String(id)).is_not_null()
		assert_str(String(found.spawn_marker().spawn_id)).is_equal(String(info[1]))
		assert_str(String(found.region_id())).is_equal(String(info[0]))
		assert_str(found.display_name()).is_equal(String(info[2]))


func test_the_stop_is_not_unlocked_until_the_greeting_ends() -> void:
	_lab()
	var stop: CarriageStop = _stop(WorldMap.LAB_WEST_STOP)
	var box: DialogueBox = stop.coachman().interact(_p())
	assert_object(box).is_not_null()
	assert_bool(stop.is_unlocked()).is_false()
	box.auto_step = false


func test_after_unlocking_interact_opens_the_menu_not_the_greeting() -> void:
	_lab()
	var stop: CarriageStop = _stop(WorldMap.LAB_WEST_STOP)
	await _talk(stop)
	var menu: CarriageMenu = _menu(stop)
	assert_object(menu).is_not_null()
	assert_bool(stop.coachman().is_talking()).is_false()


func test_the_prompt_reads_talk_then_travel() -> void:
	_lab()
	var c: Coachman = _stop(WorldMap.LAB_WEST_STOP).coachman()
	assert_str(c.prompt_text()).is_equal(Talkable.PROMPT)
	await _talk(_stop(WorldMap.LAB_WEST_STOP))
	assert_str(c.prompt_text()).is_equal(Coachman.TRAVEL_PROMPT)


func test_the_greeting_is_spoken_by_his_first_name() -> void:
	_lab()
	var c: Coachman = _stop(WorldMap.LAB_WEST_STOP).coachman()
	var box: DialogueBox = c.interact(_p())
	box.auto_step = false
	var speakers: Array[String] = []
	box.line_shown.connect(func(character: String, _text: String) -> void:
		speakers.append(character))
	for i: int in 3:
		await get_tree().process_frame
	box.press_dash()
	box.press_interact()
	await get_tree().process_frame
	assert_array(speakers).is_not_empty()
	assert_str(speakers[0]).is_equal("Alpha")
	assert_str(c.greeting_text()).contains("Alpha Testwick")


# --- the menu ---

func test_the_menu_lists_only_unlocked_stops_grouped_by_region() -> void:
	_lab()
	await _talk(_stop(WorldMap.LAB_WEST_STOP))
	var menu: CarriageMenu = _menu(_stop(WorldMap.LAB_WEST_STOP))
	assert_array(menu.headings()).is_equal(["Camp", "Lab"])
	assert_array(menu.items()).is_equal(["Camp", "Lab West (here)"])


func test_the_menu_opens_in_the_players_hud_and_holds_him() -> void:
	_lab()
	_gs.unlock_carriage_stop(WorldMap.LAB_WEST_STOP)
	var menu: CarriageMenu = _menu(_stop(WorldMap.LAB_WEST_STOP))
	assert_object(menu.get_parent()).is_same(_p().get_node("HUD"))
	assert_bool(_p().has_modal()).is_true()
	menu.back()
	assert_bool(_p().has_modal()).is_false()


func test_travel_within_the_same_scene_moves_the_party_and_keeps_the_scene() -> void:
	var lab: Region = _lab()
	_gs.unlock_all_carriage_stops()
	_p().take_damage(25.0)
	var hp: float = _p().party.active_slot().health.current
	var menu: CarriageMenu = _menu(_stop(WorldMap.LAB_WEST_STOP))
	menu.select_item("Lab East")
	menu.choose()
	await _settle()
	assert_object(_region()).is_same(lab)
	var marker: SpawnMarker = lab.spawn_marker(&"lab_east_stop")
	assert_vector(_p().global_position).is_equal(marker.position_for(1))
	assert_float(_p().party.active_slot().health.current).is_equal(hp)
	# The region takes gates and trips again.
	var again: CarriageMenu = _menu(_stop(WorldMap.LAB_EAST_STOP))
	again.select_item("Lab West")
	assert_bool(again.choose()).is_true()


func test_a_locked_stop_cannot_be_travelled_to() -> void:
	_lab()
	assert_bool(_region().travel_by_carriage(WorldMap.CAMP_STOP, WorldMap.LAB_EAST_STOP)).is_false()
	assert_bool(_region().travel_by_carriage(WorldMap.CAMP_STOP, WorldMap.CAMP_STOP)).is_false()


func test_a_familys_coachmen_share_a_sprite_and_differ_by_first_name() -> void:
	_lab()
	var a: Coachman = _stop(WorldMap.LAB_WEST_STOP).coachman()
	var b: Coachman = _stop(WorldMap.LAB_EAST_STOP).coachman()
	assert_str(a.family).is_equal(b.family)
	assert_str(String(a.sprite_key())).is_equal(String(b.sprite_key()))
	assert_object(Coachman.family_color(a.family)).is_equal(Coachman.family_color(b.family))
	assert_str(a.first_name).is_not_equal(b.first_name)
	assert_str(a.speaker_name).is_not_equal(b.speaker_name)
	assert_str(String(a.npc_id)).is_not_equal(String(b.npc_id))


func test_another_family_has_another_sprite() -> void:
	assert_str(String(_coachman("Whipple", "Primus").sprite_key())).is_not_equal(
		String(_coachman("Testwick", "Alpha").sprite_key()))
	assert_object(Coachman.family_color("Whipple")).is_not_equal(Coachman.family_color("Testwick"))


func _coachman(family: String, first: String) -> Coachman:
	var c: Coachman = auto_free(Coachman.new())
	c.family = family
	c.first_name = first
	return c


func test_f1_unlocks_every_carriage_stop_and_saves() -> void:
	var lab: Region = _lab()
	(lab.get_node("TuningPanel") as TuningPanel).unlock_all_carriage_stops()
	for id: StringName in WorldMap.CARRIAGE_STOPS:
		assert_bool(_gs.is_stop_unlocked(id)).override_failure_message(String(id)).is_true()
		assert_array(_on_disk().carriage_stops_unlocked).contains([id])
