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
	assert_object(p.move_and_collide(Vector2(0, 6400 - 6520))).is_null()  # past the door at y 6420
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


## Bug of 31 Dec 2026: he went through the bars and up into the rock over the cell,
## until only his hat showed.
func test_behind_the_falls_nobody_walks_into_the_rock_over_the_cell() -> void:
	var falls: FallsCurtain = _load(false, true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var p: Player = _router.current_region().player(1)
	p.set_physics_process(false)
	var top: float = falls.alcove().position.y
	for x: float in [3104.0, 3117.0, 3140.0, 3240.0, 3262.0, 3296.0]:
		p.global_position = Vector2(x, 6450)
		for i: int in 40:
			BodyMotion.move(p, Vector2(0, -4))
		# In front of the bars, his head under the stone over them.
		assert_float(p.global_position.y).is_greater(top + FallsArt.CELL_LINE)
		assert_float(p.global_position.y).is_less(6400.0)
	for spot: CacheSpot in get_tree().get_nodes_in_group(&"cache_spots"):
		if spot.cache_id == &"behind_the_falls":
			assert_float(spot.global_position.y).is_greater(falls.art.cell.global_position.y)
			assert_bool(falls.alcove().has_point(spot.global_position)).is_true()


func test_he_stands_behind_the_bars_until_the_cell_is_opened() -> void:
	var falls: FallsCurtain = _load(true, false, 6)
	var voice: FallsVoice = _router.current_region().get_node("FallsVoice") as FallsVoice
	await await_idle_frame()
	voice.tick(0.0)
	falls.art.refresh()
	assert_bool(voice.is_painted()).is_true()
	assert_bool(falls.art.figure.visible).is_true()
	assert_float(falls.art.figure.position.y).is_less(falls.art.bars[0].position.y)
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


## The river parts above the cell: its two arms always fall into the pool, so it
## never stands there without a source while the middle is dry (user, 29 Dec 2026).
func test_the_arms_and_the_pool_keep_their_water_when_the_middle_stops() -> void:
	for stopped: bool in [false, true]:
		var falls: FallsCurtain = _load(stopped, false)
		falls.art.refresh()
		var river: RiverArt = _router.current_region().get_node("Rivers") as RiverArt
		assert_float((river.material as ShaderMaterial).get_shader_parameter(&"falls_flow")) \
			.is_equal(0.0 if stopped else 1.0)
		assert_bool(falls.art.water.visible).is_equal(not stopped)
		assert_int(falls.art.arms.size()).is_equal(2)
		for arm: Sprite2D in falls.art.arms + falls.art.arm_foams:
			assert_bool(arm.is_visible_in_tree()).is_true()
			assert_float(arm.modulate.a).is_equal(1.0)
		# They fall beside the way into the cell, onto solid rock, and into the pool.
		for x: float in [-138.0, 138.0]:
			var foot: Vector2 = falls.global_position + Vector2(x, 0)
			assert_bool(FallsCurtain.FLANKS.any(func(r: Rect2) -> bool: return r.has_point(Vector2(x, 0)))).is_true()
			assert_float(RiverCourse.inside(Vector2(foot.x, 6455))).is_greater(0.0)
		for at: Vector2 in [Vector2(3200, 6490), Vector2(3090, 6470), Vector2(3200, 6560), Vector2(3400, 6760)]:
			assert_bool(river.is_wet(at)).override_failure_message(str(at)).is_true()
		# The ground beside it stays dry, also where the Miller comes to stand.
		for at: Vector2 in [Vector2(3060, 6540), Vector2(2990, 6480), Vector2(3410, 6480), Vector2(3320, 6550)]:
			assert_bool(river.is_wet(at)).override_failure_message(str(at)).is_false()


## The boulder always parts the river; its foot shows when the mill's water no
## longer covers it. It makes way for a hero behind it.
func test_the_boulder_always_stands_there_and_dries_to_its_foot() -> void:
	var falls: FallsCurtain = _load(false, false)
	var stone: ActorSprite = falls.art.boulder.get_child(0) as ActorSprite
	falls.art.refresh()
	assert_bool(stone.is_visible_in_tree()).is_true()
	assert_float((stone.material as ShaderMaterial).get_shader_parameter(&"under")) \
		.is_equal_approx(FallsArt.BOULDER_UNDER, 0.001)
	_gs.data.set_flag(FallsCurtain.STOPPED_FLAG, true)
	falls.step(FallsCurtain.CHANGE_TIME)
	_hero_at(Vector2(3060, 6600))
	falls.art.refresh()
	assert_float((stone.material as ShaderMaterial).get_shader_parameter(&"under")).is_equal(0.0)
	assert_float(falls.art.boulder.modulate.a).is_equal(1.0)
	# It stands on floor that is solid anyway.
	assert_bool(_router.current_region().is_floor(Vector2i(falls.art.boulder.global_position / 32.0))).is_false()
	_hero_at(Vector2(3180, 6200))
	falls.art.refresh()
	assert_float(falls.art.boulder.modulate.a).is_equal_approx(Tuning.art.behind_alpha, 0.001)


## The mill's wheel turns while it throws the middle water over the boulder, and
## stands still with the brake on it once the Miller has stopped it.
func test_the_painted_wheel_turns_only_while_the_middle_runs() -> void:
	var falls: FallsCurtain = _load(false, false)
	var landmark: CitadelLandmark = _router.current_region().find_child("MillWheel", true, false) as CitadelLandmark
	landmark._process(0.0)
	var wheel: MillWheel = landmark.wheel
	assert_bool(wheel.visible).is_true()
	assert_array(wheel.find_children("*", "CollisionObject2D", true, false)).is_empty()
	falls.art.refresh()
	assert_bool(falls.art.pour.visible).is_true()
	var before: float = wheel.wheel.rotation
	wheel.step(0.5)
	assert_float(wheel.wheel.rotation).is_not_equal(before)
	var off: Vector2 = wheel.brake.position
	_gs.data.set_flag(FallsCurtain.STOPPED_FLAG, true)
	falls.step(FallsCurtain.CHANGE_TIME)
	falls.art.refresh()
	before = wheel.wheel.rotation
	wheel.step(0.5)
	assert_float(wheel.wheel.rotation).is_equal_approx(before, 0.0001)
	assert_bool(falls.art.pour.visible).is_false()
	assert_float(wheel.brake.position.x).is_less(off.x)
	# Pulled down, to the hand of the Miller, who stands at the lever's end.
	assert_float(wheel.lever.rotation).is_equal_approx(MillWheel.LEVER_DOWN, 0.001)
	var miller: Node2D = _router.current_region().get_node("Miller") as Node2D
	var end: Vector2 = wheel.lever.global_position + Vector2.from_angle(wheel.lever.rotation) * 44.0
	assert_float(absf(miller.global_position.x - end.x)).is_less(24.0)
	assert_float(miller.global_position.y - end.y).is_between(5.0, 60.0)
	_hero_at(Vector2(3200, 6120))
	wheel.step(0.0)
	assert_float(wheel.modulate.a).is_equal_approx(Tuning.art.behind_alpha, 0.001)
	ArtCatalog.set_placeholders(true)
	landmark._process(0.0)
	assert_bool(wheel.visible).is_false()


## The wooden quay ends on both sides of the falls, on the same line on the ground
## and in the picture of its ends.
func test_the_quay_ends_beside_the_falls_on_natural_ground() -> void:
	_load(false, false)
	var ground: GroundArt = _router.current_region().get_node("WharfArt") as GroundArt
	var planks: int = int(ArtCatalog.tiles[&"planks"]["row"])
	var is_planks := func(x: int) -> bool: return ground.get_cell_atlas_coords(Vector2i(x, 201)).y in range(planks, planks + ArtCatalog.tile_size(ArtCatalog.tiles[&"planks"]).y)
	assert_bool(is_planks.call(2911 / 32)).is_true()
	assert_bool(is_planks.call(2912 / 32)).is_false()
	assert_bool(is_planks.call(3487 / 32)).is_false()
	assert_bool(is_planks.call(3488 / 32)).is_true()
