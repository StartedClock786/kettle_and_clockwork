extends GdUnitTestSuite
## Slice 4 chunk 1 (plan sections 2 and 4.1): day and night in play. The Rest
## menu's "Wake at" choice, nothing else changing the phase, PhaseOnly nodes,
## the night tint and hero lights, dark zones, night caches, the F1 and F2
## tools, and 2P sharing the phase. The Lab's night corner is the test bed.
##
## Tests of 0.2 s or more (16 Dec 2026 timing) are in test/slow/day_night_slow_test.gd;
## tools/test.sh dev leaves that folder out.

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


# --- the Citadel: same fights in both phases (locked) ---

func _clusters_snapshot() -> Array:
	var out: Array = []
	for c: EncounterCluster in _region().clusters():
		var members: Array = []
		for e: Enemy in c.living_members():
			members.append([e.scene_file_path, e.global_position.round()])
		out.append([String(c.cluster_id()), c.is_patrol(), members])
	return out
