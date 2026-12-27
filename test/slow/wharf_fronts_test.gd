extends GdUnitTestSuite
## Slice 5 chunk 1: the building fronts on the Floodgate Wharf (plan sections
## 2 rows 9 and 10, and 4.5). A front is solid behind its door, the door still
## works on foot, nothing placed by the layout is inside it, and it stays below
## Baker's Row. The same with and without art.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const DT: float = 1.0 / 60.0
## The bottom of the retaining wall, and the highest a front may reach.
const WALL_FOOT: float = 6304.0
const HIGHEST: float = 6272.0

var _dir: String
var _router: Node


func before_test() -> void:
	_dir = create_temp_dir("fronts_%d" % Time.get_ticks_usec())
	var gs: Node = auto_free(GAME_STATE.new())
	gs.configure(SaveStore.new(_dir))
	add_child(gs)
	var host: Node2D = auto_free(Node2D.new())
	add_child(host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(gs, host)
	add_child(_router)
	gs.new_game()
	_router.start_game()
	_router.go_to(WorldMap.CITADEL, WorldMap.CITADEL_ENTRY_SPAWN)


func after_test() -> void:
	ArtCatalog.reset()
	SaveStoreTestHelper.remove_tree(_dir)


func _region() -> Region:
	return _router.current_region()


func _fronts() -> Array[ArtProp]:
	var out: Array[ArtProp] = []
	for node: Node in _region().get_node(^"Fronts").get_children():
		out.append(node as ArtProp)
	return out


func _solid(front: ArtProp) -> Rect2:
	return Rect2(front.global_position + front.footprint.position, front.footprint.size)


func _door(front: ArtProp) -> RegionGate:
	for gate: RegionGate in _region().gates():
		if gate.front_art == front.art_id:
			return gate
	return null


## Walks player 1 toward [param dir] for [param ticks].
func _walk(dir: Vector2, ticks: int) -> void:
	var p: Player = _region().player(1)
	for i: int in ticks:
		if not is_instance_valid(p) or not p.is_inside_tree():
			return
		p.step(DT, dir, Vector2.ZERO, false)
		await get_tree().physics_frame


func test_each_front_fills_the_ground_between_the_wall_and_its_door() -> void:
	assert_int(_fronts().size()).is_equal(4)
	for front: ArtProp in _fronts():
		var gate: RegionGate = _door(front)
		var solid: Rect2 = _solid(front)
		assert_object(front.body).is_not_null()
		assert_float(solid.position.y).is_equal(WALL_FOOT)
		assert_float(solid.end.y).is_equal(gate.global_position.y - gate.size.y / 2.0)
		assert_float(solid.get_center().x).is_equal(gate.global_position.x)
		var entry: Dictionary = ArtCatalog.entry(front.art_id)
		assert_float(solid.size.x).is_equal(entry["anims"][&"idle"][1] * ArtCatalog.ART_SCALE)
		assert_float(front.global_position.y - ArtCatalog.feet(front.art_id) * ArtCatalog.ART_SCALE) \
			.is_greater_equal(HIGHEST)
		assert_int(ArtCatalog.frame_height(front.art_id)).is_less_equal(64)


func test_nothing_the_layout_placed_is_inside_a_front() -> void:
	var region: Region = _region()
	for front: ArtProp in _fronts():
		var area: Rect2 = _solid(front).grow(12.0)
		var spots: Array[Node] = get_tree().get_nodes_in_group(&"poi")
		spots.append_array(region.find_children("*", "Marker2D", true, false))
		spots.append_array(region.find_children("*", "CharacterBody2D", true, false))
		var seen: int = 0
		for node: Node in spots:
			if node is Node2D and region.is_ancestor_of(node):
				seen += 1
				assert_bool(area.has_point((node as Node2D).global_position)) \
					.override_failure_message(str(node.get_path())).is_false()
		assert_int(seen).is_greater(200)


func test_a_hero_is_stopped_by_the_front_beside_the_door() -> void:
	var front: ArtProp = _fronts()[0]
	var solid: Rect2 = _solid(front)
	var p: Player = _region().player(1)
	p.set_physics_process(false)
	for x: float in [solid.position.x + 20.0, solid.end.x - 20.0]:
		p.global_position = Vector2(x, solid.end.y + 60.0)
		await _walk(Vector2.UP, 60)
		assert_float(p.global_position.y).is_between(solid.end.y, solid.end.y + 16.0)
	# And from the side, along the wall.
	p.global_position = Vector2(solid.position.x - 60.0, solid.get_center().y)
	await _walk(Vector2.RIGHT, 60)
	assert_float(p.global_position.x).is_between(solid.position.x - 16.0, solid.position.x)


func test_the_door_opens_on_foot_with_and_without_art() -> void:
	for table: Dictionary in [ArtCatalog.TABLE, _painted()]:
		ArtCatalog.use(table)
		for house: StringName in [&"leaky_ledger", &"bargees_flophouse", &"eel_mongers_shack", &"knot_exactly"]:
			_router.go_to(WorldMap.CITADEL, WorldMap.CITADEL_ENTRY_SPAWN)
			var p: Player = _region().player(1)
			p.set_physics_process(false)
			p.global_position = _region().spawn_marker(StringName(house + "_door")).global_position
			await _walk(Vector2.UP, 60)
			assert_str(String(_router.current_scene_id)).is_equal(String(house))


func _painted() -> Dictionary:
	var table: Dictionary = TestArt.entries()
	table[&"leaky_ledger_front"] = ArtCatalog.TABLE[&"leaky_ledger_front"].duplicate()
	table[&"leaky_ledger_front"]["textures"] = {&"idle": table[&"front"]["textures"][&"idle"]}
	return table


func test_a_hero_in_the_doorway_is_drawn_in_front_of_the_building() -> void:
	var region: Region = _region()
	assert_bool((region.get_node(^"Fronts") as Node2D).y_sort_enabled).is_true()
	for front: ArtProp in _fronts():
		var gate: RegionGate = _door(front)
		assert_float(gate.global_position.y - gate.size.y / 2.0).is_greater_equal(
			front.global_position.y)
