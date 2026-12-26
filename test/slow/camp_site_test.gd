extends GdUnitTestSuite
## The painted Campfire and the camp round it (user, 26 Dec 2026).

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")

var _dir: String
var _gs: Node
var _router: Node


func before_test() -> void:
	Tuning.load_all()
	_dir = create_temp_dir("camp_site_%d" % Time.get_ticks_usec())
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


func test_a_camp_has_a_solid_tent_and_the_hub_fire_has_none() -> void:
	assert_object(_fire(&"camp").get_node_or_null(^"CampSite")).is_null()
	var fire: Campfire = _fire(&"citadel_west_docks")
	var site: CampSite = fire.get_node(^"CampSite") as CampSite
	assert_int(site.get_child_count()).is_equal(3)
	var tent: ArtProp = site.get_node(^"CampTent") as ArtProp
	assert_object(tent.body).is_not_null()
	# Nobody arrives inside it, and the fire can be reached.
	var ground := Rect2(tent.position + tent.footprint.position, tent.footprint.size).grow(16.0)
	assert_bool(ground.has_point(Vector2.ZERO)).is_false()
	assert_bool(ground.has_point(Vector2(-50, 0))).is_false()
	assert_bool(ground.has_point(HoraceGiver.OFFSET)).is_false()


func test_a_new_camp_can_be_rested_at_and_is_where_a_wipe_returns() -> void:
	var fire: Campfire = _fire(&"citadel_bakers_row")
	var r: Region = Region.of(fire)
	fire.interact(r.player(1))
	assert_bool(_gs.data.campfires_discovered.has(&"citadel_bakers_row")).is_true()
	r.rest_at(fire)
	_router.go_to(WorldMap.CAMP, &"camp_fire")
	var back: Region = _router.respawn_after_wipe()
	assert_str(String(back.region_id)).is_equal("citadel")
	assert_vector(back.player(1).global_position).is_equal(Vector2(6200, 5850))
