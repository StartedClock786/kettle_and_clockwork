extends GdUnitTestSuite
## Slice 3 chunk 10 (plan section 4.9): in-scene shortcuts, on the Lab's lift
## with a real GameState. Locked from the bottom (a closed gate with a sign)
## until used from the top, which unlocks it (flag saved); once unlocked it
## rides both ways; a ride holds the rig modal for its ride time, moves it
## along the path, keeps HP, does not rest and does not move the respawn
## point. Time is stepped by hand through ShortcutRide.advance.
##
## Tests of 0.2 s or more (16 Dec 2026 timing) are in test/slow/shortcut_slow_test.gd;
## tools/test.sh dev leaves that folder out.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const FLAG: StringName = &"shortcut_lab_lift"

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D
var _lift_time: float


func before_test() -> void:
	_lift_time = Tuning.globals.lift_ride_time
	_dir = create_temp_dir("shortcut_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	_host = auto_free(Node2D.new())
	add_child(_host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, _host)
	add_child(_router)


func after_test() -> void:
	Tuning.globals.lift_ride_time = _lift_time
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


func _lift() -> TravelShortcut:
	var all: Array[TravelShortcut] = _region().shortcuts()
	assert_int(all.size()).is_equal(1)
	return all[0]


func _on_disk() -> SaveData:
	return SaveStore.new(_dir).read().data


## Steps [param ride] through [param seconds] in 1/60 s ticks.
func _ride_for(ride: ShortcutRide, seconds: float) -> void:
	var ticks: int = roundi(seconds * 60.0)
	for i: int in ticks:
		ride.advance(1.0 / 60.0)


# --- layout ---

func test_the_lab_lift_has_its_flag_and_an_end_at_each_end_of_its_path() -> void:
	_lab()
	var lift: TravelShortcut = _lift()
	assert_str(String(lift.flag_id)).is_equal(String(FLAG))
	assert_bool(WorldMap.SHORTCUT_FLAGS.has(FLAG)).is_true()
	assert_int(lift.kind).is_equal(TravelShortcut.Kind.LIFT)
	assert_vector(lift.top_end.global_position).is_equal(lift.top_position())
	assert_vector(lift.bottom_end.global_position).is_equal(lift.bottom_position())
	assert_float(lift.top_position().y).is_less(lift.bottom_position().y)
	assert_bool(lift.get_node("Path").visible).is_false()


func test_the_ends_are_interactable_points_of_interest() -> void:
	_lab()
	for end: ShortcutEnd in [_lift().top_end, _lift().bottom_end]:
		assert_bool(end.is_in_group(&"interactables")).is_true()
		assert_bool(end.is_in_group(&"poi")).is_true()
		assert_int(end.collision_layer).is_equal(CollisionLayers.TRIGGERS)


# --- 2P and F1 ---

func test_each_rig_rides_on_its_own() -> void:
	_gs.player_count = 2
	_lab()
	var lift: TravelShortcut = _lift()
	var ride: ShortcutRide = lift.use(lift.top_end, _p(2))
	assert_bool(_p(2).is_riding()).is_true()
	assert_bool(_p(1).has_modal()).is_false()
	_ride_for(ride, Tuning.globals.lift_ride_time)
	assert_vector(_p(2).global_position).is_equal(lift.bottom_position())
