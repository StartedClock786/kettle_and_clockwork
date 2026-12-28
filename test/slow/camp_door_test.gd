extends GdUnitTestSuite
## The painted Campfire and the kettle pads that lead to camp, where the only
## bonfire is (user, 26 Dec 2026).

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")

var _dir: String
var _gs: Node
var _router: Node


func before_test() -> void:
	Tuning.load_all()
	_dir = create_temp_dir("camp_door_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	var host: Node2D = auto_free(Node2D.new())
	add_child(host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, host)
	add_child(_router)
	_gs.new_game()


func after_test() -> void:
	ArtCatalog.reset()
	Tuning.load_all()
	SaveStoreTestHelper.remove_tree(_dir)


func _fire(id: StringName) -> Campfire:
	return (_router.travel_to_campfire(id) as Region).campfire(id)


func test_the_fire_is_painted_and_its_flame_burns() -> void:
	var fire: Campfire = _fire(&"camp")
	assert_bool(fire.base.is_shown()).is_true()
	assert_bool(fire.flame.is_shown()).is_true()
	assert_bool(fire.flame.is_playing()).is_true()
	assert_int(fire.flame.sprite_frames.get_frame_count(&"idle")).is_equal(6)


func test_only_the_flame_grows_with_the_level_and_its_foot_stays() -> void:
	var fire: Campfire = _fire(&"camp")
	var small: float = fire.flame.scale.x
	var stones: float = fire.base.scale.x
	_gs.data.campfire_level = 3
	fire._physics_process(0.0)
	assert_float(fire.flame.scale.x).is_equal_approx(small * fire.flame_scale(), 0.0001)
	assert_float(fire.base.scale.x).is_equal(stones)
	var e: Dictionary = ArtCatalog.entry(&"campfire_flame")
	var foot: float = (fire.flame.offset.y
		+ (int(e["feet"]) - int(e["height"]) / 2.0) * ArtCatalog.DETAIL) * fire.flame.scale.y
	assert_float(foot).is_equal_approx(Campfire.FLAME_FOOT.y, 0.01)


func test_the_placeholders_switch_and_back_keeps_the_fire_right() -> void:
	var fire: Campfire = _fire(&"camp")
	var offset: Vector2 = fire.base.offset
	ArtCatalog.set_placeholders(true)
	fire.base.set_art(&"campfire_base")
	fire.flame.set_art(&"campfire_flame")
	assert_bool(fire.flame.is_shown()).is_false()
	ArtCatalog.set_placeholders(false)
	fire.base.set_art(&"campfire_base")
	fire.flame.set_art(&"campfire_flame")
	assert_vector(fire.base.offset).is_equal(offset)
	assert_bool(fire.flame.is_playing()).is_true()


func test_it_lights_the_ground_only_at_night() -> void:
	var fire: Campfire = _fire(&"camp")
	fire._process(0.0)
	assert_bool(fire.light.enabled).is_false()
	_gs.set_phase(DayPhase.NIGHT)
	fire._process(0.0)
	assert_bool(fire.light.enabled).is_true()


func _back_door() -> CampDoor:
	return (_router.current_region() as Region).get_node(^"KettleDoor") as CampDoor


func test_the_citadel_has_kettles_and_no_campfire() -> void:
	var r: Region = _router.go_to(WorldMap.CITADEL, &"citadel_wharf_fire") as Region
	assert_array(r.campfires()).is_empty()
	assert_int(r.camp_doors().size()).is_equal(WorldMap.CAMP_DOORS.size())
	for door: CampDoor in r.camp_doors():
		assert_str(String(door.target_scene)).is_equal("camp")
		assert_object(r.spawn_marker(WorldMap.camp_door_spawn(door.door_id))).is_not_null()
		# A flat pad (user, 28 Dec 2026): nothing solid, and under the heroes.
		assert_bool(door.pad.picture.is_shown()).is_true()
		assert_object(door.pad.body).is_null()
		assert_int(door.pad.z_index).is_less(0)


func test_every_way_out_of_camp_is_where_the_party_came_in() -> void:
	_router.go_to(WorldMap.CAMP, &"camp_fire")
	assert_str(String(_back_door().target_spawn)).is_equal("camp_gate")
	for spawn: StringName in WorldMap.camp_exits():
		CampDoor.remember(_gs.data, spawn)
		var camp: Region = _router.go_to(WorldMap.CAMP, &"camp_fire") as Region
		for gate: RegionGate in camp.gates():
			assert_str(String(gate.target_spawn)).is_equal(String(spawn))
			assert_str(String(gate.target_scene)).is_equal(String(WorldMap.camp_exits()[spawn][0]))


func test_a_rest_in_camp_resets_every_region() -> void:
	_gs.clear_cluster(&"citadel", &"x", false)
	_gs.escape_runner(&"citadel")
	var fire: Campfire = _fire(&"camp")
	Region.of(fire).rest_at(fire)
	assert_bool(_gs.is_cluster_cleared(&"citadel", &"x")).is_false()
	assert_bool(_gs.is_runner_escaped(&"citadel")).is_false()


func test_horace_from_an_older_saves_campfire_waits_in_camp() -> void:
	_gs.data.set_flag(OverQuota.at_flag(&"citadel_garrison"), true)
	assert_object(HoraceGiver.sync(_fire(&"camp"))).is_not_null()


func test_an_older_save_resting_in_the_citadel_starts_in_camp() -> void:
	_gs.data.respawn_campfire = &"citadel_garrison"
	assert_str(String((_router.start_game() as Region).region_id)).is_equal("camp")
