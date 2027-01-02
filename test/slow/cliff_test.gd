extends GdUnitTestSuite
## The cliff between the Wharf and Baker's Row and the three open gates in it
## (29 Dec 2026): solid from the brink to its foot but for the gates; every gate
## can be walked up and down; its stonework goes see-through around a hero;
## nothing the layout placed is inside the rock; the pictures are looks only.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const DT: float = 1.0 / 60.0
const BRINK: float = 6208.0
const FOOT: float = 6400.0

var _dir: String
var _region: Region


func before_test() -> void:
	_dir = create_temp_dir("cliff_%d" % Time.get_ticks_usec())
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


func _gates() -> Array[ArtProp]:
	var out: Array[ArtProp] = []
	for node: Node in _region.get_node(^"CliffGates").get_children():
		out.append(node as ArtProp)
	return out


func _walk(from: Vector2, dir: Vector2, ticks: int) -> Vector2:
	var p: Player = _region.player(1)
	p.set_physics_process(false)
	p.global_position = from
	await get_tree().physics_frame
	for i: int in ticks:
		p.step(DT, dir, Vector2.ZERO, false)
		await get_tree().physics_frame
	return p.global_position


func test_only_the_three_gates_lead_through_the_cliff() -> void:
	assert_int(_gates().size()).is_equal(3)
	for row: int in range(194, 197):
		for x: int in range(1, 338):
			var at: float = x * 32.0 + 16.0
			var open: bool = _gates().any(func(g: ArtProp) -> bool: return absf(g.position.x - at) < 64.0)
			assert_bool(_region.is_floor(Vector2i(x, row))).override_failure_message(
				"tile %d, %d" % [x, row]).is_equal(open)


func test_a_hero_walks_up_and_down_through_every_gate_with_and_without_art() -> void:
	for painted: bool in [true, false]:
		ArtCatalog.set_placeholders(not painted)
		for gate: ArtProp in _gates():
			var x: float = gate.global_position.x
			var up: Vector2 = await _walk(Vector2(x, FOOT + 60.0), Vector2.UP, 150)
			assert_float(up.y).override_failure_message("%s up: %s" % [gate.name, up]).is_less(BRINK - 20.0)
			var down: Vector2 = await _walk(Vector2(x, BRINK - 40.0), Vector2.DOWN, 150)
			assert_float(down.y).override_failure_message("%s down: %s" % [gate.name, down]).is_greater(FOOT + 20.0)


func test_the_rock_stops_a_hero_from_below_and_from_above() -> void:
	for x: float in [700.0, 4000.0, 6500.0, 9000.0]:
		var below: Vector2 = await _walk(Vector2(x, FOOT + 70.0), Vector2.UP, 60)
		assert_float(below.y).is_between(FOOT, FOOT + 26.0)
		var above: Vector2 = await _walk(Vector2(x, BRINK - 70.0), Vector2.DOWN, 60)
		assert_float(above.y).is_between(BRINK - 26.0, BRINK)


func test_a_gate_goes_see_through_around_a_hero_on_its_stairs() -> void:
	var p: Player = _region.player(1)
	p.set_physics_process(false)
	for gate: ArtProp in _gates():
		p.global_position = gate.global_position + Vector2(0, -90)
		gate.update_fade()
		assert_float(gate.picture.modulate.a).is_equal_approx(Tuning.art.behind_alpha, 0.001)
		p.global_position = gate.global_position + Vector2(0, 60)
		gate.update_fade()
		assert_float(gate.picture.modulate.a).is_equal(1.0)


func test_nothing_the_layout_placed_is_inside_the_rock() -> void:
	var spots: Array[Node] = get_tree().get_nodes_in_group(&"poi")
	spots.append_array(_region.find_children("*", "Marker2D", true, false))
	spots.append_array(_region.find_children("*", "CharacterBody2D", true, false))
	var seen: int = 0
	for node: Node in spots:
		if not node is Node2D or not _region.is_ancestor_of(node):
			continue
		if node is CitadelLandmark and (node as CitadelLandmark).look == CitadelLandmark.Look.FALLS:
			continue  # the rock itself: only its name hangs there
		var at: Vector2 = (node as Node2D).global_position
		if at.y < BRINK or at.y >= FOOT + 12.0 or at.x >= 10816.0:
			continue
		seen += 1
		assert_bool(_region.is_floor(Vector2i((at / 32.0).floor()))).override_failure_message(
			"%s at %s" % [node.get_path(), at]).is_true()
	assert_int(seen).is_greater(3)


func test_the_guide_leads_from_the_quay_to_bakers_row_through_a_gate() -> void:
	for gate: ArtProp in _gates():
		var x: float = gate.global_position.x
		var way: PackedVector2Array = _region.guide_grid().route(Vector2(x + 200.0, 6500.0), Vector2(x + 200.0, 6100.0))
		assert_int(way.size()).override_failure_message(String(gate.name)).is_greater(3)
		for at: Vector2 in way:
			if at.y > BRINK and at.y < FOOT:
				assert_float(absf(at.x - x)).is_less(64.0)


func test_the_cliff_is_looks_only_and_makes_way_for_the_greybox() -> void:
	var cliff: CliffFace = _region.get_node(^"Cliff") as CliffFace
	assert_bool(cliff.is_painted()).is_true()
	assert_array(cliff.find_children("*", "CollisionObject2D", true, false)).is_empty()
	for gate: ArtProp in _gates():
		assert_object(gate.body).is_null()
	# Painted from the west edge to the river, but for the gates and the falls.
	assert_int(cliff.runs.size()).is_equal(5)
	for i: int in range(1, 5):
		assert_float(cliff.runs[i].x - cliff.runs[i - 1].y).is_between(80.0, 360.0)
	ArtCatalog.set_placeholders(true)
	cliff._process(0.0)
	assert_bool(cliff.is_painted()).is_false()


func test_no_rock_on_the_brink_covers_a_thing_on_bakers_row() -> void:
	var spots: Array[Node] = get_tree().get_nodes_in_group(&"poi")
	spots.append_array(_region.find_children("*", "CharacterBody2D", true, false))
	for node: Node in _region.get_node(^"CliffPeaks").get_children():
		var peak: ArtProp = node as ArtProp
		assert_bool(peak.fades).is_true()
		for spot: Node in spots:
			if spot is Node2D and _region.is_ancestor_of(spot) and not spot is Player:
				assert_bool(peak.picture_rect().has_point((spot as Node2D).global_position)) \
					.override_failure_message("%s covers %s" % [peak.name, spot.get_path()]).is_false()
