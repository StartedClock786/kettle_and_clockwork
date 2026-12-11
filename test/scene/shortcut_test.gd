extends GdUnitTestSuite
## Slice 3 chunk 10 (plan section 4.9): in-scene shortcuts, on the Lab's lift
## with a real GameState. Locked from the bottom (a closed gate with a sign)
## until used from the top, which unlocks it (flag saved); once unlocked it
## rides both ways; a ride holds the rig modal for its ride time, moves it
## along the path, keeps HP, does not rest and does not move the respawn
## point. Time is stepped by hand through ShortcutRide.advance.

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


# --- locked from below ---

func test_a_new_game_has_it_locked_with_a_closed_gate_at_the_bottom() -> void:
	_lab()
	assert_bool(_lift().is_unlocked()).is_false()
	assert_bool(_lift().bottom_end.is_closed_gate()).is_true()
	assert_bool(_lift().top_end.is_closed_gate()).is_false()


func test_the_bottom_of_a_locked_shortcut_only_reads_the_sign() -> void:
	_lab()
	var lift: TravelShortcut = _lift()
	var read: Array[Player] = []
	lift.sign_read.connect(func(p: Player) -> void: read.append(p))
	var at: Vector2 = _p().global_position
	assert_object(lift.use(lift.bottom_end, _p())).is_null()
	assert_array(read).has_size(1)
	assert_bool(_p().has_modal()).is_false()
	assert_vector(_p().global_position).is_equal(at)
	assert_bool(lift.is_unlocked()).is_false()
	assert_bool(_p().speech_bubble.visible).is_true()


func test_using_it_from_the_top_unlocks_it_saved_and_rides_down() -> void:
	_lab()
	var lift: TravelShortcut = _lift()
	var ride: ShortcutRide = lift.use(lift.top_end, _p())
	assert_object(ride).is_not_null()
	assert_bool(lift.is_unlocked()).is_true()
	assert_bool(_gs.data.flag(FLAG)).is_true()
	assert_bool(_on_disk().flag(FLAG)).is_true()
	assert_bool(lift.bottom_end.is_closed_gate()).is_false()
	assert_vector(_p().global_position).is_equal(lift.top_position())
	_ride_for(ride, Tuning.globals.lift_ride_time)
	assert_vector(_p().global_position).is_equal(lift.bottom_position())
	assert_bool(_p().has_modal()).is_false()


func test_once_unlocked_it_rides_up_from_the_bottom() -> void:
	_lab()
	var lift: TravelShortcut = _lift()
	_ride_for(lift.use(lift.top_end, _p()), Tuning.globals.lift_ride_time)
	var ride: ShortcutRide = lift.use(lift.bottom_end, _p())
	assert_object(ride).is_not_null()
	_ride_for(ride, Tuning.globals.lift_ride_time)
	assert_vector(_p().global_position).is_equal(lift.top_position())
	assert_bool(_p().has_modal()).is_false()


func test_an_unlock_survives_continue() -> void:
	_lab()
	_ride_for(_lift().use(_lift().top_end, _p()), Tuning.globals.lift_ride_time)
	assert_bool(_gs.continue_game()).is_true()
	_router.start_game()
	_router.go_to(WorldMap.LAB, WorldMap.LAB_START_SPAWN)
	assert_bool(_lift().is_unlocked()).is_true()
	assert_object(_lift().use(_lift().bottom_end, _p())).is_not_null()


# --- the ride ---

func test_the_ride_holds_the_rig_modal_for_its_ride_time() -> void:
	_lab()
	Tuning.globals.lift_ride_time = 2.0
	var lift: TravelShortcut = _lift()
	var ride: ShortcutRide = lift.use(lift.top_end, _p())
	assert_float(ride.duration).is_equal(2.0)
	assert_object(_p().modal).is_same(ride)
	_ride_for(ride, 1.0)
	assert_bool(_p().has_modal()).is_true()
	assert_vector(_p().global_position).is_equal_approx(lift.point_at(0.5), Vector2(0.5, 0.5))
	_ride_for(ride, 0.95)
	assert_bool(_p().has_modal()).is_true()
	_ride_for(ride, 0.05)
	assert_bool(_p().has_modal()).is_false()


func test_input_does_nothing_while_riding() -> void:
	_lab()
	var lift: TravelShortcut = _lift()
	var ride: ShortcutRide = lift.use(lift.top_end, _p())
	_ride_for(ride, 0.5)
	var at: Vector2 = _p().global_position
	# The player's own tick runs with no input while a modal is open.
	_p().step(1.0 / 60.0, Vector2.ZERO, Vector2.ZERO, false)
	assert_vector(_p().global_position).is_equal(at)
	ride.handle_input("p1")
	assert_object(_p().modal).is_same(ride)


func test_a_rider_cannot_be_hurt_and_keeps_hp() -> void:
	_lab()
	_p().take_damage(20.0)
	var hp: float = _p().party.active_slot().health.current
	var lift: TravelShortcut = _lift()
	var ride: ShortcutRide = lift.use(lift.top_end, _p())
	assert_bool(_p().is_invulnerable()).is_true()
	var hit: Hitbox = auto_free(Hitbox.new())
	hit.damage = 15.0
	hit.source_id = &"walker"
	_p().receive_hit(hit)
	_ride_for(ride, Tuning.globals.lift_ride_time)
	assert_float(_p().party.active_slot().health.current).is_equal(hp)
	assert_bool(_p().is_riding()).is_false()


func test_a_ride_neither_rests_nor_moves_the_respawn_point() -> void:
	_lab()
	_region().rest_at(_region().campfire(WorldMap.LAB_CAMPFIRE))
	_p().take_damage(10.0)
	var hp: float = _p().party.active_slot().health.current
	var spawn: Vector2 = _p().spawn_position
	_ride_for(_lift().use(_lift().top_end, _p()), Tuning.globals.lift_ride_time)
	assert_float(_p().party.active_slot().health.current).is_equal(hp)
	assert_vector(_p().spawn_position).is_equal(spawn)
	assert_str(String(_gs.data.respawn_campfire)).is_equal(String(WorldMap.LAB_CAMPFIRE))


func test_a_ride_changes_no_scene() -> void:
	var lab: Region = _lab()
	var changed: Array[Node] = []
	_router.scene_changed.connect(func(s: Node) -> void: changed.append(s))
	_ride_for(_lift().use(_lift().top_end, _p()), Tuning.globals.lift_ride_time)
	assert_array(changed).is_empty()
	assert_object(_region()).is_same(lab)
	assert_bool(_p().wipe_fade.is_playing()).is_false()


func test_a_funicular_takes_the_funicular_ride_time() -> void:
	_lab()
	var lift: TravelShortcut = _lift()
	lift.kind = TravelShortcut.Kind.FUNICULAR
	var ride: ShortcutRide = lift.use(lift.top_end, _p())
	assert_float(ride.duration).is_equal(Tuning.globals.funicular_ride_time)
	ride.close()


func test_closing_a_ride_lets_the_rig_go_at_the_far_end() -> void:
	_lab()
	var lift: TravelShortcut = _lift()
	var ride: ShortcutRide = lift.use(lift.top_end, _p())
	_ride_for(ride, 0.5)
	ride.close()
	assert_vector(_p().global_position).is_equal(lift.bottom_position())
	assert_bool(_p().has_modal()).is_false()
	assert_array(lift.rides).is_empty()


func test_a_busy_rig_cannot_ride() -> void:
	_lab()
	CampfireMenu.open_for(_p(), _region().campfire(WorldMap.LAB_CAMPFIRE))
	assert_object(_lift().use(_lift().top_end, _p())).is_null()
	assert_bool(_lift().is_unlocked()).is_false()


func test_the_ride_runs_on_physics_ticks() -> void:
	_lab()
	Tuning.globals.lift_ride_time = 0.1
	var lift: TravelShortcut = _lift()
	lift.use(lift.top_end, _p())
	for i: int in 20:
		await get_tree().physics_frame
	assert_bool(_p().has_modal()).is_false()
	assert_vector(_p().global_position).is_equal(lift.bottom_position())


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


func test_f1_unlocks_every_shortcut_and_saves() -> void:
	var lab: Region = _lab()
	(lab.get_node("TuningPanel") as TuningPanel).unlock_all_shortcuts()
	assert_bool(_lift().is_unlocked()).is_true()
	for id: StringName in WorldMap.SHORTCUT_FLAGS:
		assert_bool(_on_disk().flag(id)).override_failure_message(String(id)).is_true()
	assert_object(_lift().use(_lift().bottom_end, _p())).is_not_null()


func test_interact_through_the_sensor_at_the_top_starts_a_ride() -> void:
	_lab()
	var lift: TravelShortcut = _lift()
	_p().global_position = lift.top_position() + Vector2(0, 12)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_bool(_p().try_interact()).is_true()
	assert_bool(_p().is_riding()).is_true()
	(_p().modal as ShortcutRide).close()
