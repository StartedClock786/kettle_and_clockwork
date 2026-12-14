extends GdUnitTestSuite
## Slice 4 chunk 1 (plan sections 2 and 4.1): day and night in play. The Rest
## menu's "Wake at" choice, nothing else changing the phase, PhaseOnly nodes,
## the night tint and hero lights, dark zones, night caches, the F1 and F2
## tools, and 2P sharing the phase. The Lab's night corner is the test bed.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	_dir = create_temp_dir("day_night_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	_host = auto_free(Node2D.new())
	add_child(_host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, _host)
	add_child(_router)


func after_test() -> void:
	Tuning.load_all()
	SaveStoreTestHelper.remove_tree(_dir)


func _region() -> Region:
	return _router.current_region()


func _lab(players: int = 1) -> Region:
	_gs.player_count = players
	_gs.new_game()
	_router.start_game()
	_router.go_to(WorldMap.LAB, WorldMap.LAB_START_SPAWN)
	return _region()


func _p1() -> Player:
	return _region().player(1)


func _on_disk() -> SaveData:
	return SaveStore.new(_dir).read().data


func _menu() -> CampfireMenu:
	var fire: Campfire = _region().campfire(WorldMap.LAB_CAMPFIRE)
	_p1().global_position = fire.global_position + Vector2(0, 24)
	fire.interact(_p1())
	return _p1().modal as CampfireMenu


func _rest(wake_row: String) -> void:
	var menu: CampfireMenu = _menu()
	assert_bool(menu.select_item("Rest")).is_true()
	menu.choose()
	assert_bool(menu.select_item(wake_row)).is_true()
	menu.choose()


func _corner(name: String) -> Node:
	return _region().get_node("NightCorner/" + name)


func _panel() -> TuningPanel:
	return _region().get_node("TuningPanel") as TuningPanel


# --- the Rest menu ---

func test_new_game_starts_at_day() -> void:
	_lab()
	assert_str(String(_region().phase())).is_equal("day")
	assert_str(String(_gs.data.time_phase)).is_equal("day")


func test_rest_asks_wake_at_with_the_current_phase_first() -> void:
	_lab()
	var menu: CampfireMenu = _menu()
	menu.select_item("Rest")
	menu.choose()
	assert_bool(menu.is_open()).is_true()
	assert_int(menu.page).is_equal(CampfireMenu.Page.WAKE)
	assert_str(menu._title.text).is_equal("Wake at")
	assert_array(menu.items()).is_equal(["Day", "Night"])
	assert_int(menu.selected).is_equal(0)


func test_interact_twice_is_a_normal_rest_and_keeps_the_phase() -> void:
	_lab()
	_p1().take_damage(30.0)
	var menu: CampfireMenu = _menu()
	menu.select_item("Rest")
	menu.choose()
	menu.choose()
	assert_bool(_p1().has_modal()).is_false()
	assert_float(_p1().party.active_slot().health.fraction()).is_equal(1.0)
	assert_str(String(_gs.data.respawn_campfire)).is_equal("lab")
	assert_str(String(_gs.data.time_phase)).is_equal("day")


func test_waking_at_night_switches_saves_and_then_offers_night_first() -> void:
	_lab()
	_rest("Night")
	assert_bool(_p1().has_modal()).is_false()
	assert_str(String(_gs.data.time_phase)).is_equal("night")
	assert_str(String(_on_disk().time_phase)).is_equal("night")
	var menu: CampfireMenu = _menu()
	menu.select_item("Rest")
	menu.choose()
	assert_array(menu.items()).is_equal(["Night", "Day"])
	menu.select_item("Day")
	menu.choose()
	assert_str(String(_gs.data.time_phase)).is_equal("day")
	assert_str(String(_on_disk().time_phase)).is_equal("day")


func test_back_from_wake_at_returns_to_the_main_page_without_resting() -> void:
	_lab()
	_p1().take_damage(30.0)
	var menu: CampfireMenu = _menu()
	menu.select_item("Rest")
	menu.choose()
	menu.back()
	assert_int(menu.page).is_equal(CampfireMenu.Page.MAIN)
	assert_bool(menu.is_open()).is_true()
	assert_float(_p1().party.active_slot().health.fraction()).is_less(1.0)
	menu.back()
	assert_bool(_p1().has_modal()).is_false()


func test_the_phase_change_emits_once() -> void:
	_lab()
	var seen: Array[StringName] = []
	_gs.phase_changed.connect(func(p: StringName) -> void: seen.append(p))
	_rest("Day")
	assert_array(seen).is_empty()
	_rest("Night")
	assert_array(seen).is_equal([&"night"])


# --- nothing else changes the phase ---

func test_a_wipe_keeps_the_phase_and_rests_at_the_last_campfire() -> void:
	_lab()
	_rest("Night")
	_router.respawn_after_wipe()
	assert_str(String(_gs.data.time_phase)).is_equal("night")
	assert_str(String(_region().region_id)).is_equal("lab")
	_rest("Day")
	_router.respawn_after_wipe()
	assert_str(String(_gs.data.time_phase)).is_equal("day")


func test_scene_changes_carriages_and_shortcuts_keep_the_phase() -> void:
	_lab()
	_rest("Night")
	_gs.unlock_all_carriage_stops()
	_router.travel_to_stop(WorldMap.LAB_EAST_STOP)
	assert_str(String(_gs.data.time_phase)).is_equal("night")
	_router.travel_to_stop(WorldMap.LAB_WEST_STOP)
	assert_str(String(_gs.data.time_phase)).is_equal("night")
	var lift: TravelShortcut = _region().shortcuts()[0]
	var ride: ShortcutRide = lift.start_ride(_p1(), true)
	ride.advance(ride.duration + 1.0)
	assert_str(String(_gs.data.time_phase)).is_equal("night")
	_router.go_to(WorldMap.CAMP, &"camp_fire")
	assert_str(String(_region().phase())).is_equal("night")
	_router.go_to(WorldMap.LAB, WorldMap.LAB_START_SPAWN)
	assert_str(String(_region().phase())).is_equal("night")


func test_quit_and_continue_keeps_the_phase() -> void:
	_lab()
	_rest("Night")
	_gs.end_game()
	assert_bool(_gs.continue_game()).is_true()
	_router.start_game()
	assert_str(String(_region().phase())).is_equal("night")
	assert_bool(_region().night_look.color == _region().ambient()).is_true()


func test_new_game_after_a_night_save_starts_at_day() -> void:
	_lab()
	_rest("Night")
	_gs.new_game()
	_router.start_game()
	assert_str(String(_region().phase())).is_equal("day")


# --- the night look ---

func test_outdoors_at_night_the_region_is_tinted_and_heroes_carry_a_light() -> void:
	var lab: Region = _lab()
	var light: HeroLight = lab.hero_light(_p1())
	assert_object(lab.night_look.color).is_equal(Color.WHITE)
	assert_bool(light.enabled).is_false()
	_rest("Night")
	lab.night_look.refresh()
	light.refresh()
	assert_object(lab.night_look.color).is_equal(Color(0.42, 0.45, 0.62, 1))
	assert_bool(light.enabled).is_true()
	assert_float(light.radius()).is_equal_approx(220.0, 0.01)
	# F1 tuning shows at once.
	Tuning.day_night.hero_light_radius = 300.0
	light.refresh()
	assert_float(light.radius()).is_equal_approx(300.0, 0.01)


func test_interiors_are_unchanged_at_night() -> void:
	_lab()
	_rest("Night")
	_router.go_to(&"leaky_ledger", &"door")
	var room: Region = _region()
	assert_bool(room.is_outdoor()).is_false()
	room.night_look.refresh()
	assert_object(room.night_look.color).is_equal(Color.WHITE)
	var light: HeroLight = room.hero_light(room.player(1))
	light.refresh()
	assert_bool(light.enabled).is_false()


func test_every_rig_gets_a_light_and_two_players_share_the_phase() -> void:
	var lab: Region = _lab(2)
	assert_int(lab.players().size()).is_equal(2)
	_rest("Night")
	for p: Player in lab.players():
		var light: HeroLight = p.get_node_or_null(^"HeroLight") as HeroLight
		assert_object(light).is_not_null()
		light.refresh()
		assert_bool(light.enabled).is_true()
	# Player 2 rests: the save-wide phase is theirs too.
	var fire: Campfire = lab.campfire(WorldMap.LAB_CAMPFIRE)
	fire.interact(lab.player(2))
	var menu: CampfireMenu = lab.player(2).modal as CampfireMenu
	menu.select_item("Rest")
	menu.choose()
	assert_array(menu.items()).is_equal(["Night", "Day"])
	menu.select_item("Day")
	menu.choose()
	assert_str(String(lab.phase())).is_equal("day")
	for p: Player in lab.players():
		var light: HeroLight = p.get_node(^"HeroLight") as HeroLight
		light.refresh()
		assert_bool(light.enabled).is_false()


# --- PhaseOnly ---

func test_phase_only_nodes_show_and_hide_without_a_reload() -> void:
	var lab: Region = _lab()
	var watchman: Talkable = _corner("Watchman") as Talkable
	var porter: Talkable = _corner("Porter") as Talkable
	assert_bool(watchman.visible).is_false()
	assert_int(watchman.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
	assert_bool(porter.visible).is_true()
	assert_bool(porter.can_process()).is_true()
	_rest("Night")
	assert_object(_region()).is_same(lab)
	assert_bool(watchman.visible).is_true()
	assert_bool(watchman.can_process()).is_true()
	assert_bool(porter.visible).is_false()
	assert_bool(porter.can_process()).is_false()
	_panel().set_day()
	assert_bool(watchman.visible).is_false()
	assert_bool(porter.visible).is_true()


func test_phase_only_hides_from_the_interact_sensor() -> void:
	_lab()
	var watchman: Talkable = _corner("Watchman") as Talkable
	_p1().global_position = watchman.global_position + Vector2(0, 20)
	for i: int in 3:
		await get_tree().physics_frame
	assert_bool(_p1().try_interact()).is_false()
	_panel().set_night()
	for i: int in 3:
		await get_tree().physics_frame
	assert_bool(_p1().try_interact()).is_true()
	assert_object(watchman.box).is_not_null()


func test_the_watchman_speaks_by_phase() -> void:
	var res: DialogueResource = load("res://dialogue/lab_night.dialogue") as DialogueResource
	var data := SaveData.new()
	data.time_phase = &"night"
	var ctx: DialogueContext = DialogueContext.make("brute", data)
	var line: DialogueLine = await DialogueBox.manager().get_next_dialogue_line(res, "watchman", [ctx])
	assert_str(line.text).contains("Lamps out")
	data.time_phase = &"day"
	line = await DialogueBox.manager().get_next_dialogue_line(res, "watchman", [ctx])
	assert_str(line.text).contains("only work nights")


# --- caches and dark zones ---

func test_a_night_cache_is_shut_by_day_and_a_day_cache_at_night() -> void:
	_lab()
	var night_cache: CacheSpot = _corner("NightCache") as CacheSpot
	var day_cache: CacheSpot = _corner("DayCache") as CacheSpot
	assert_bool(night_cache.shut).is_true()
	assert_bool(night_cache.is_open_in(&"day")).is_false()
	assert_bool(day_cache.shut).is_false()
	_rest("Night")
	assert_bool(night_cache.shut).is_false()
	assert_bool(night_cache.is_open_in(&"night")).is_true()
	assert_bool(day_cache.shut).is_true()


func test_a_catalogued_cache_takes_its_phase_from_the_catalog() -> void:
	var spot := CacheSpot.new()
	spot.cache_id = &"screen_0_10"  # a night receipt (section 4.2)
	spot.phase = CacheDef.Phase.DAY
	add_child(spot)
	assert_int(spot.cache_phase()).is_equal(CacheDef.Phase.NIGHT)
	spot.apply_phase(&"day")
	assert_bool(spot.shut).is_true()
	spot.free()


func test_the_dark_alley_is_dark_day_and_night_until_lit() -> void:
	var lab: Region = _lab()
	var alley: DarkZone = _corner("DarkAlley") as DarkZone
	alley.refresh()
	assert_bool(alley.is_dark()).is_true()
	assert_float(alley.multiply.r).is_equal_approx(0.08, 0.0001)
	_rest("Night")
	alley.refresh()
	assert_bool(alley.is_dark()).is_true()
	# Under the night tint the place still ends up at the dark zone tint.
	assert_float(lab.ambient().r * alley.multiply.r).is_equal_approx(0.08, 0.0001)
	_gs.set_flag(&"lab_alley_lit")
	alley.refresh()
	assert_bool(alley.is_dark()).is_false()


func test_a_dark_street_is_dark_only_at_night() -> void:
	var lab: Region = _lab()
	var street := DarkZone.new()
	street.night_only = true
	street.lit_flag = &"test_street_lit"
	lab.add_child(street)
	assert_bool(street.is_dark()).is_false()
	_panel().set_night()
	street.refresh()
	assert_bool(street.is_dark()).is_true()
	assert_float(lab.ambient().b * street.multiply.b).is_equal_approx(0.32, 0.0001)
	_gs.set_flag(&"test_street_lit")
	street.refresh()
	assert_bool(street.is_dark()).is_false()
	street.free()


# --- F1 and F2 ---

func test_f1_set_night_and_set_day_change_the_phase_and_save() -> void:
	_lab()
	assert_object(_panel().set_night_button).is_not_null()
	assert_bool(_panel().set_night()).is_true()
	assert_str(String(_on_disk().time_phase)).is_equal("night")
	assert_bool(_panel().set_night()).is_false()
	assert_bool(_panel().set_day()).is_true()
	assert_str(String(_on_disk().time_phase)).is_equal("day")


func test_f2_shows_the_phase() -> void:
	_lab()
	var overlay: DebugOverlay = _region().get_node("DebugOverlay") as DebugOverlay
	assert_array(overlay.lines()).contains(["Phase: Day"])
	_panel().set_night()
	assert_array(overlay.lines()).contains(["Phase: Night"])


# --- the Citadel: same fights in both phases (locked) ---

func _clusters_snapshot() -> Array:
	var out: Array = []
	for c: EncounterCluster in _region().clusters():
		var members: Array = []
		for e: Enemy in c.living_members():
			members.append([e.scene_file_path, e.global_position.round()])
		out.append([String(c.cluster_id()), c.is_patrol(), members])
	return out


func test_citadel_clusters_and_patrols_are_identical_by_day_and_by_night() -> void:
	_gs.new_game()
	_router.start_game()
	_router.go_to(WorldMap.CITADEL, WorldMap.CITADEL_ENTRY_SPAWN)
	var by_day: Array = _clusters_snapshot()
	assert_int(by_day.size()).is_greater(0)
	# Live switch, no reload.
	(_region().get_node("TuningPanel") as TuningPanel).set_night()
	assert_array(_clusters_snapshot()).is_equal(by_day)
	# A fresh load at night.
	_router.go_to(WorldMap.CAMP, &"camp_fire")
	_router.go_to(WorldMap.CITADEL, WorldMap.CITADEL_ENTRY_SPAWN)
	assert_str(String(_region().phase())).is_equal("night")
	assert_array(_clusters_snapshot()).is_equal(by_day)
	assert_object(_region().night_look).is_not_null()
	assert_object(_region().night_look.color).is_equal(Color(0.42, 0.45, 0.62, 1))
