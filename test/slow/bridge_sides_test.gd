extends GdUnitTestSuite
## The Stair Bridge's sides (28 Dec 2026): posts and railings stop everyone on
## foot, with and without art; the way over the bridge stays open; bullets and
## Flyers pass over.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const DT: float = 1.0 / 60.0

var _dir: String
var _region: Region


func before_test() -> void:
	_dir = create_temp_dir("sides_%d" % Time.get_ticks_usec())
	var gs: Node = auto_free(GAME_STATE.new())
	gs.configure(SaveStore.new(_dir))
	add_child(gs)
	var host: Node2D = auto_free(Node2D.new())
	add_child(host)
	var router: Node = auto_free(SCENE_ROUTER.new())
	router.configure(gs, host)
	add_child(router)
	gs.new_game()
	router.start_game()
	router.go_to(WorldMap.CITADEL, WorldMap.CITADEL_ENTRY_SPAWN)
	_region = router.current_region()


func after_test() -> void:
	ArtCatalog.reset()
	SaveStoreTestHelper.remove_tree(_dir)


func _walk(from: Vector2, dir: Vector2, ticks: int, dash: bool = false) -> Vector2:
	var p: Player = _region.player(1)
	p.set_physics_process(false)
	p.global_position = from
	await get_tree().physics_frame
	for i: int in ticks:
		p.step(DT, dir, Vector2.ZERO, dash and i == 0)
		await get_tree().physics_frame
	return p.global_position


func test_posts_and_railings_stop_a_hero_from_both_sides_with_and_without_art() -> void:
	for painted: bool in [true, false]:
		ArtCatalog.set_placeholders(not painted)
		# The first post, the middle of the railing, the last post.
		for y: float in [6688.0, 6755.0, 6814.0]:
			var out_west: Vector2 = await _walk(Vector2(5660, y), Vector2.LEFT, 40)
			assert_float(out_west.x).override_failure_message("out west at %s" % y).is_greater(5624.0)
			var in_west: Vector2 = await _walk(Vector2(5560, y), Vector2.RIGHT, 40)
			assert_float(in_west.x).override_failure_message("in west at %s" % y).is_less(5592.0)
			var out_east: Vector2 = await _walk(Vector2(5860, y), Vector2.RIGHT, 40)
			assert_float(out_east.x).override_failure_message("out east at %s" % y).is_less(5896.0)
			var in_east: Vector2 = await _walk(Vector2(5960, y), Vector2.LEFT, 40)
			assert_float(in_east.x).override_failure_message("in east at %s" % y).is_greater(5928.0)


func test_a_dash_does_not_go_through_the_railing() -> void:
	var at: Vector2 = await _walk(Vector2(5640, 6755), Vector2.LEFT, 30, true)
	assert_float(at.x).is_greater(5608.0)


func test_the_way_over_the_bridge_is_open() -> void:
	for x: float in [5640.0, 5760.0, 5880.0]:
		var at: Vector2 = await _walk(Vector2(x, 6870), Vector2.UP, 120)
		assert_float(at.y).override_failure_message(str(x)).is_less(6660.0)


func test_only_those_on_foot_are_stopped() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space: PhysicsDirectSpaceState2D = _region.get_world_2d().direct_space_state
	var ray := PhysicsRayQueryParameters2D.create(Vector2(5640, 6755), Vector2(5560, 6755))
	# What a bullet's wall check looks for.
	ray.collision_mask = CollisionLayers.WORLD
	assert_dict(space.intersect_ray(ray)).is_empty()
	ray.collision_mask = CollisionLayers.LOW_RAIL
	assert_dict(space.intersect_ray(ray)).is_not_empty()
	for kind: String in ["walker", "flyer"]:
		var e: Enemy = (load("res://scenes/%s.tscn" % kind) as PackedScene).instantiate() as Enemy
		_region.add_child(e)
		assert_bool(e.collision_mask & CollisionLayers.LOW_RAIL != 0).is_equal(kind == "walker")
		e.free()


func test_the_guide_does_not_lead_through_a_railing() -> void:
	var grid := GuideGrid.new(_region)
	grid.refresh()
	assert_bool(grid.is_open(grid.cell_of(Vector2(5608, 6755)))).is_false()
	assert_bool(grid.is_open(grid.cell_of(Vector2(5912, 6755)))).is_false()
	assert_bool(grid.is_open(grid.cell_of(Vector2(5760, 6755)))).is_true()
