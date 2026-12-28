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
## solid, and the rock covers no more than a hero's own width of open quay.
func test_the_pictures_change_nothing_in_play() -> void:
	var falls: FallsCurtain = _load(false, false)
	assert_array(falls.art.find_children("*", "CollisionObject2D", true, false)).is_empty()
	assert_vector((falls.shape.shape as RectangleShape2D).size).is_equal(Vector2(224, 156))
	var over: float = (falls.art._rock_width() - falls.size.x) / 2.0
	assert_float(over).is_less_equal(24.0)
	ArtCatalog.set_placeholders(true)
	falls.art.refresh()
	assert_bool(falls.art.visible).is_false()
	assert_int(falls.z_index).is_equal(1)
	assert_bool(falls.is_blocking()).is_true()
	assert_float(falls.door.self_modulate.a).is_equal(1.0)
	ArtCatalog.set_placeholders(false)
	falls.art.refresh()
	assert_bool(falls.art.visible).is_true()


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
