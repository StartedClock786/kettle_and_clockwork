extends GdUnitTestSuite
## Slice 5 chunk 1: the building fronts on the Floodgate Wharf (plan sections
## 2 rows 9, 11 and 25, and 4.5). A front is solid down to the foot of its picture,
## but for the doorway (user, 28 Dec 2026), the door still works on foot, and nothing placed by the layout is inside it: the same with and
## without art. Its roof reaches 64 px into Baker's Row, hides nothing placed
## there, and goes see-through for a hero behind it.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const DT: float = 1.0 / 60.0
## The bottom of the retaining wall, and the highest a front may reach.
const WALL_FOOT: float = 6304.0
const HIGHEST: float = 6208.0
const CUSTOMS: StringName = &"customs_house_front"

var _dir: String
var _gs: Node
var _router: Node


func before_test() -> void:
	_dir = create_temp_dir("fronts_%d" % Time.get_ticks_usec())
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


## The four along the retaining wall.
func _quay() -> Array[ArtProp]:
	return _fronts().filter(func(f: ArtProp) -> bool: return f.art_id != CUSTOMS)


func _customs() -> ArtProp:
	return _fronts().filter(func(f: ArtProp) -> bool: return f.art_id == CUSTOMS)[0]


func _solid(front: ArtProp) -> Rect2:
	return Rect2(front.global_position + front.footprint.position, front.footprint.size)


func _door(front: ArtProp) -> RegionGate:
	for gate: RegionGate in _region().gates():
		if gate.front_art == front.art_id:
			return gate
	return null


## The solid ground of [param prop], piece by piece, in the world.
func _solids(prop: ArtProp) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for shape: CollisionShape2D in prop.body.get_children():
		out.append(shape.global_transform * shape.shape.get_rect())
	return out


func _in_solid(prop: ArtProp, at: Vector2, margin: float = 0.0) -> bool:
	return _solids(prop).any(func(r: Rect2) -> bool: return r.grow(margin).has_point(at))


## Walks player 1 toward [param dir] for [param ticks].
func _walk(dir: Vector2, ticks: int) -> void:
	var p: Player = _region().player(1)
	for i: int in ticks:
		if not is_instance_valid(p) or not p.is_inside_tree():
			return
		p.step(DT, dir, Vector2.ZERO, false)
		await get_tree().physics_frame


func test_each_front_fills_the_ground_between_the_wall_and_its_door() -> void:
	assert_int(_fronts().size()).is_equal(5)
	for front: ArtProp in _quay():
		var gate: RegionGate = _door(front)
		var solid: Rect2 = _solid(front)
		assert_object(front.body).is_not_null()
		assert_float(solid.position.y).is_equal(WALL_FOOT)
		assert_float(solid.end.y).is_equal(gate.global_position.y + gate.size.y / 2.0)
		assert_float(solid.end.y).is_equal(front.picture_rect().end.y)
		assert_float(solid.get_center().x).is_equal(gate.global_position.x)
		var entry: Dictionary = ArtCatalog.entry(front.art_id)
		assert_float(solid.size.x).is_equal(entry["anims"][&"idle"][1] * ArtCatalog.ART_SCALE)
		assert_float(front.global_position.y - ArtCatalog.feet(front.art_id) * ArtCatalog.ART_SCALE) \
			.is_greater_equal(HIGHEST)
		assert_int(ArtCatalog.frame_height(front.art_id)).is_less_equal(96)


func test_nothing_the_layout_placed_is_inside_a_front() -> void:
	var region: Region = _region()
	for front: ArtProp in _fronts():
		var spots: Array[Node] = get_tree().get_nodes_in_group(&"poi")
		spots.append_array(region.find_children("*", "Marker2D", true, false))
		spots.append_array(region.find_children("*", "CharacterBody2D", true, false))
		var seen: int = 0
		for node: Node in spots:
			if node is Node2D and region.is_ancestor_of(node):
				seen += 1
				assert_bool(_in_solid(front, (node as Node2D).global_position, 12.0)) \
					.override_failure_message(str(node.get_path())).is_false()
		assert_int(seen).is_greater(200)


func test_nothing_on_bakers_row_lies_under_a_roof() -> void:
	var region: Region = _region()
	var spots: Array[Node] = get_tree().get_nodes_in_group(&"poi")
	spots.append_array(region.find_children("*", "Marker2D", true, false))
	spots.append_array(region.find_children("*", "CharacterBody2D", true, false))
	for front: ArtProp in _quay():
		var solid: Rect2 = _solid(front)
		var roof := Rect2(solid.position.x, HIGHEST, solid.size.x, WALL_FOOT - HIGHEST)
		for node: Node in spots:
			if node is Node2D and region.is_ancestor_of(node):
				assert_bool(roof.has_point((node as Node2D).global_position)) \
					.override_failure_message(str(node.get_path())).is_false()
		# Nor does a patrol walk through it.
		for c: EncounterCluster in region.clusters():
			var line: Line2D = c.get_node_or_null(^"Path") as Line2D
			var path: PackedVector2Array = line.global_transform * line.points if line != null \
				else PackedVector2Array()
			for i: int in maxi(path.size() - 1, 0):
				for step: int in 101:
					assert_bool(roof.has_point(path[i].lerp(path[i + 1], step / 100.0))) \
						.override_failure_message(str(c.get_path())).is_false()


func test_a_front_goes_see_through_for_either_player_on_bakers_row() -> void:
	_gs.player_count = 2
	_gs.new_game()
	_router.start_game()
	_router.go_to(WorldMap.CITADEL, WorldMap.CITADEL_ENTRY_SPAWN)
	for front: ArtProp in _quay():
		for index: int in [1, 2]:
			var p: Player = _region().player(index)
			p.set_physics_process(false)
			var was: Vector2 = p.global_position
			p.global_position = Vector2(front.global_position.x + 60.0, 6240.0)
			front.update_fade()
			assert_float(front.picture.modulate.a).is_equal_approx(Tuning.art.behind_alpha, 0.001)
			# In front of the house nothing is hidden.
			p.global_position = Vector2(front.global_position.x + 60.0, 6420.0)
			front.update_fade()
			assert_float(front.picture.modulate.a).is_equal(1.0)
			p.global_position = was


func test_the_customs_house_stands_free_behind_its_door() -> void:
	var front: ArtProp = _customs()
	var gate: RegionGate = _door(front)
	var line: float = gate.global_position.y - gate.size.y / 2.0
	assert_that(_solid(front)).is_equal(Rect2(gate.global_position.x - 192.0, line - 64.0, 384.0, 96.0))
	assert_vector(front.picture_rect().size).is_equal(Vector2(384, 288))
	# On foot: stopped from behind and from both sides.
	var solid: Rect2 = _solid(front)
	var p: Player = _region().player(1)
	p.set_physics_process(false)
	p.global_position = solid.position + Vector2(100.0, -50.0)
	await _walk(Vector2.DOWN, 60)
	assert_float(p.global_position.y).is_between(solid.position.y - 16.0, solid.position.y)
	p.global_position = Vector2(solid.position.x - 60.0, solid.get_center().y)
	await _walk(Vector2.RIGHT, 60)
	assert_float(p.global_position.x).is_between(solid.position.x - 16.0, solid.position.x)
	p.global_position = Vector2(solid.end.x + 60.0, solid.get_center().y)
	await _walk(Vector2.LEFT, 60)
	assert_float(p.global_position.x).is_between(solid.end.x, solid.end.x + 16.0)


func test_a_hero_behind_the_customs_house_is_seen_through_it() -> void:
	var front: ArtProp = _customs()
	var p: Player = _region().player(1)
	p.set_physics_process(false)
	var at: Vector2 = front.global_position
	for y: float in [-70.0, -160.0, -250.0]:
		p.global_position = at + Vector2(80.0, y)
		front.update_fade()
		assert_float(front.picture.modulate.a).is_equal_approx(Tuning.art.behind_alpha, 0.001)
	for spot: Vector2 in [Vector2(0, 40), Vector2(-260, -100), Vector2(260, -100)]:
		p.global_position = at + spot
		front.update_fade()
		assert_float(front.picture.modulate.a).is_equal(1.0)


func test_the_guide_leads_round_the_customs_house() -> void:
	var solid: Rect2 = _solid(_customs())
	var way: PackedVector2Array = _region().guide_grid().route(
		solid.get_center() + Vector2(0, -90), _door(_customs()).global_position + Vector2(0, 64))
	assert_int(way.size()).is_greater(5)
	for at: Vector2 in way:
		assert_bool(_in_solid(_customs(), at)).is_false()


func test_no_citizen_walks_through_a_front() -> void:
	for c: Node in _region().get_node(^"Citizens").get_children():
		var stops: Array[Node] = c.find_children("Waypoint*", "Marker2D", false, false)
		for i: int in stops.size():
			var a: Vector2 = (stops[i] as Node2D).global_position
			var b: Vector2 = (stops[(i + 1) % stops.size()] as Node2D).global_position
			for front: ArtProp in _fronts():
				for step: int in 51:
					assert_bool(_in_solid(front, a.lerp(b, step / 50.0))) \
						.override_failure_message(str(c.name)).is_false()


func test_no_front_stands_in_the_east_river() -> void:
	for front: ArtProp in _fronts():
		assert_float(_solid(front).end.x).is_less_equal(10816.0)


func test_a_hero_is_stopped_by_the_front_beside_the_door() -> void:
	var front: ArtProp = _quay()[0]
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


func test_no_hero_walks_onto_the_picture_of_a_house() -> void:
	var p: Player = _region().player(1)
	p.set_physics_process(false)
	var pictures: Array[Rect2] = []
	for front: ArtProp in _fronts():
		pictures.append(front.picture_rect())
	var toll: TollHouseSite = get_tree().get_first_node_in_group(&"toll_house_sites")
	pictures.append(toll.house.picture_rect())
	for picture: Rect2 in pictures:
		var foot: float = picture.end.y
		for x: float in [picture.position.x + 20.0, picture.get_center().x - 45.0,
				picture.get_center().x + 45.0, picture.end.x - 20.0]:
			p.global_position = Vector2(x, foot + 50.0)
			await _walk(Vector2.UP, 60)
			assert_float(p.global_position.y).is_between(foot, foot + 26.0)


func test_the_eel_barrel_stands_on_the_ground_in_front_of_the_shack() -> void:
	var barrel: ArtProp = _region().get_node(^"FrontThings/EelBarrel") as ArtProp
	var shack: ArtProp = _fronts().filter(
		func(f: ArtProp) -> bool: return f.art_id == &"eel_mongers_shack_front")[0]
	var wall_foot: float = shack.picture_rect().end.y
	assert_bool(ArtCatalog.shown(barrel.art_id)).is_true()
	assert_bool((_region().get_node(^"FrontThings") as Node2D).y_sort_enabled).is_true()
	assert_float(barrel.global_position.y).is_greater(wall_foot)
	# No gap to squeeze into between it and the wall, and the door stays free.
	assert_float(_solid(barrel).position.y).is_equal(wall_foot)
	assert_float(_solid(barrel).end.x).is_less(_door(shack).global_position.x - 32.0)
	# A hero is stopped before it.
	var p: Player = _region().player(1)
	p.set_physics_process(false)
	p.global_position = barrel.global_position + Vector2(0, 50)
	await _walk(Vector2.UP, 60)
	assert_float(p.global_position.y).is_between(barrel.global_position.y, barrel.global_position.y + 12.0)


func test_the_guide_finds_every_door_of_the_wharf() -> void:
	for front: ArtProp in _fronts():
		var gate: RegionGate = _door(front)
		var way: PackedVector2Array = _region().guide_grid().route(
			gate.global_position + Vector2(-200, 100), gate.global_position)
		assert_int(way.size()).is_greater(2)
		for at: Vector2 in way:
			assert_bool(_in_solid(front, at)).is_false()


func test_the_door_opens_on_foot_with_and_without_art() -> void:
	for table: Dictionary in [ArtCatalog.TABLE, _painted()]:
		ArtCatalog.use(table)
		for house: StringName in [&"leaky_ledger", &"bargees_flophouse", &"eel_mongers_shack", &"knot_exactly",
				&"customs_house"]:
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
