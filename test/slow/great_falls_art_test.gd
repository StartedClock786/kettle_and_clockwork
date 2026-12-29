extends GdUnitTestSuite
## Slice 5 chunk 5, task E: the painted Great Falls in the real Citadel. The
## pictures follow the falls' state and change nothing in play; they stay off the
## quay a hero can walk on; what hides a hero goes see-through; without art the
## plain shapes come back.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const QUEST: StringName = &"quest_vampire_rescue"

var _dir: String
var _gs: Node
var _router: Node


func before_test() -> void:
	_dir = create_temp_dir("falls_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	var host: Node2D = auto_free(Node2D.new())
	add_child(host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, host)
	add_child(_router)
	_gs.new_game()
	_router.start_game()


func after_test() -> void:
	ArtCatalog.reset()
	SaveStoreTestHelper.remove_tree(_dir)


func _load(stopped: bool, ledge: bool, stage: int = 3) -> FallsCurtain:
	_gs.data.set_flag(FallsCurtain.STOPPED_FLAG, stopped)
	_gs.data.set_flag(FallsCurtain.LEDGE_FLAG, ledge)
	_gs.data.quests[QUEST] = {"stage": stage, "done": false}
	_router.go_to(WorldMap.CITADEL, WorldMap.CITADEL_ENTRY_SPAWN)
	var falls: FallsCurtain = _router.current_region().get_node("FallsCurtain") as FallsCurtain
	falls.set_physics_process(false)
	return falls


func _hero_at(at: Vector2) -> void:
	var p: Player = _router.current_region().player(1)
	p.set_physics_process(false)
	p.global_position = at


func _above(layer: CanvasItem) -> float:
	return float((layer.material as ShaderMaterial).get_shader_parameter(&"above"))


func test_the_pictures_follow_the_falls() -> void:
	var falls: FallsCurtain = _load(false, false)
	var art: FallsArt = falls.art
	assert_bool(art.is_painted()).is_true()
	assert_int(falls.z_index).is_equal(0)
	assert_bool(falls.y_sort_enabled).is_true()
	assert_bool(art.water.visible and art.foam.visible).is_true()
	assert_bool(art.trickles[0].visible).is_false()
	assert_float(falls.door.self_modulate.a).is_equal(0.0)
	# The Miller pulls his brake: less water, then only trickles.
	_gs.data.set_flag(FallsCurtain.STOPPED_FLAG, true)
	falls.step(FallsCurtain.CHANGE_TIME / 2.0)
	art.refresh()
	assert_float((art.water.material as ShaderMaterial).get_shader_parameter(&"flow")) \
		.is_equal_approx(0.5, 0.01)
	assert_bool(falls.is_blocking()).is_true()
	falls.step(FallsCurtain.CHANGE_TIME)
	art.refresh()
	assert_bool(art.water.visible or art.foam.visible).is_false()
	for one: Sprite2D in art.trickles:
		assert_float(one.modulate.a).is_equal(1.0)
	assert_float(falls.door.self_modulate.a).is_equal(1.0)


func test_the_water_leaves_the_open_ledge_free() -> void:
	var falls: FallsCurtain = _load(false, true)
	falls.art.refresh()
	assert_bool(falls.art.water.visible).is_true()
	assert_float((falls.art.water.material as ShaderMaterial).get_shader_parameter(&"left")) \
		.is_equal_approx(FallsCurtain.LEDGE_WIDTH, 0.01)
	assert_float(falls.door.self_modulate.a).is_equal(1.0)


## The solid shape is the same with and without the pictures, nothing painted is
## solid in itself, and no rock lies over quay a hero can walk on: beside the
## alcove it is solid ground, painted or not.
func test_the_pictures_change_nothing_in_play() -> void:
	var falls: FallsCurtain = _load(false, false)
	assert_array(falls.art.find_children("*", "CollisionObject2D", true, false)).is_empty()
	assert_vector((falls.shape.shape as RectangleShape2D).size).is_equal(Vector2(224, 156))
	var solid: Array[Rect2] = [Rect2(-falls.size / 2.0, falls.size)]
	for side: CollisionShape2D in falls.flanks.get_children():
		solid.append(Rect2(side.position - (side.shape as RectangleShape2D).size / 2.0,
			(side.shape as RectangleShape2D).size))
	assert_int(solid.size()).is_equal(3)
	assert_int(falls.flanks.collision_layer).is_equal(CollisionLayers.WORLD)
	var image: Image = ArtCatalog.strip(FallsArt.ROCK, &"idle").get_image()
	var corner := Vector2(-image.get_width() / 4.0, -falls.size.y / 2.0 - FallsArt.ROCK_UP)
	for y: int in range(int(FallsArt.ROCK_UP) * 2 + 28, image.get_height() - 44, 6):
		for x: int in range(0, image.get_width(), 6):
			if image.get_pixel(x, y).a > 0.5:
				var at: Vector2 = corner + Vector2(x, y) / 2.0
				assert_bool(solid.any(func(r: Rect2) -> bool: return r.grow(16.0).has_point(at))) \
					.override_failure_message("open quay under the rock at %s" % at).is_true()
	ArtCatalog.set_placeholders(true)
	falls.art.refresh()
	assert_bool(falls.art.visible).is_false()
	assert_int(falls.z_index).is_equal(1)
	assert_bool(falls.is_blocking()).is_true()
	assert_float(falls.door.self_modulate.a).is_equal(1.0)
	ArtCatalog.set_placeholders(false)
	falls.art.refresh()
	assert_bool(falls.art.visible).is_true()


func test_the_rock_beside_the_alcove_stops_a_hero_and_the_way_in_stays_open() -> void:
	var falls: FallsCurtain = _load(true, false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var p: Player = _router.current_region().player(1)
	p.set_physics_process(false)
	for from: Vector2 in [Vector2(2940, 6380), Vector2(3460, 6380)]:
		p.global_position = from
		p.move_and_collide(Vector2(3200 - from.x, 0))
		assert_float(absf(p.global_position.x - 3200.0)).is_greater(200.0)
	p.global_position = Vector2(3130, 6520)
	assert_object(p.move_and_collide(Vector2(0, -160))).is_null()
	assert_bool(falls.is_passable()).is_true()


func test_what_hides_a_hero_goes_see_through() -> void:
	var falls: FallsCurtain = _load(false, true)
	var art: FallsArt = falls.art
	_hero_at(Vector2(3060, 6560))
	art.refresh()
	assert_float(_above(art.rock)).is_equal(1.0)
	assert_float(art.water.modulate.a).is_equal(1.0)
	# Up on Baker's Row: only the part that reaches up there.
	_hero_at(Vector2(3160, 6255))
	art.refresh()
	assert_float(_above(art.rock)).is_less(0.5)
	assert_float(_above(art.water)).is_less(0.5)
	assert_float(art.water.modulate.a).is_equal(1.0)
	assert_bool(art.figure.visible).is_false()
	# In the alcove, behind the water.
	_hero_at(Vector2(3112, 6400))
	art.refresh()
	assert_float(_above(art.rock)).is_equal(1.0)
	assert_float(art.water.modulate.a).is_equal_approx(Tuning.art.behind_alpha, 0.001)


func test_he_stands_behind_the_bars_until_the_cell_is_opened() -> void:
	var falls: FallsCurtain = _load(true, false, 6)
	var voice: FallsVoice = _router.current_region().get_node("FallsVoice") as FallsVoice
	await await_idle_frame()
	voice.tick(0.0)
	falls.art.refresh()
	assert_bool(voice.is_painted()).is_true()
	assert_bool(falls.art.figure.visible).is_true()
	assert_float(falls.art.figure.position.y).is_less(falls.art.bars[1].position.y)
	assert_bool(voice.body.self_modulate == Color.WHITE).is_true()
	_gs.data.quests[QUEST] = {"stage": 7, "done": false}
	voice.tick(0.0)
	falls.art.refresh()
	assert_bool(falls.art.figure.visible).is_false()


func test_the_little_fall_on_the_wall_is_painted_and_makes_way() -> void:
	_load(false, false)
	var fall: WallFall = _router.current_region().get_node("WharfProps/WallFall") as WallFall
	assert_bool(fall.is_painted()).is_true()
	ArtCatalog.set_placeholders(true)
	fall._process(0.0)
	assert_bool(fall.is_painted()).is_false()
