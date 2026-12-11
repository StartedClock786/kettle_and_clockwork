extends GdUnitTestSuite
## Slice 3 chunk 11 (plan section 4.10): MapModel, pure. Districts read
## "UNSURVEYED" until visited (the save's own list is written); Campfires,
## stops and shortcuts show only when discovered or unlocked; landmarks
## always; you-are-here; the view transform fits the region.

const K := MapModel.Kind


func _model(visited: Array[StringName] = []) -> MapModel:
	var m := MapModel.new(Rect2(0, 0, 1000, 500), visited, "Test")
	m.add_district(&"a", "Alpha Ward", Rect2(0, 0, 400, 500))
	m.add_district(&"b", "Beta Row", Rect2(400, 0, 600, 250))
	return m


func test_an_unvisited_district_reads_unsurveyed_and_a_visited_one_its_name() -> void:
	var m: MapModel = _model([&"a"] as Array[StringName])
	assert_str(m.district_label(&"a")).is_equal("Alpha Ward")
	assert_str(m.district_label(&"b")).is_equal(MapModel.UNSURVEYED)
	assert_array(m.district_labels()).is_equal(["Alpha Ward", MapModel.UNSURVEYED])


func test_visit_writes_the_shared_list_once() -> void:
	var saved: Array[StringName] = []
	var m: MapModel = _model(saved)
	assert_bool(m.visit(&"b")).is_true()
	assert_bool(m.visit(&"b")).is_false()
	assert_array(saved).is_equal([&"b"])
	assert_str(m.district_label(&"b")).is_equal("Beta Row")


func test_an_unknown_district_cannot_be_visited() -> void:
	var saved: Array[StringName] = []
	var m: MapModel = _model(saved)
	assert_bool(m.visit(&"nowhere")).is_false()
	assert_array(saved).is_empty()
	assert_str(m.district_label(&"nowhere")).is_empty()


func test_district_at_finds_the_district_under_a_point() -> void:
	var m: MapModel = _model()
	assert_str(String(m.district_at(Vector2(100, 100)))).is_equal("a")
	assert_str(String(m.district_at(Vector2(500, 100)))).is_equal("b")
	assert_str(String(m.district_at(Vector2(500, 400)))).is_empty()


func test_a_campfire_shows_only_once_discovered() -> void:
	var m: MapModel = _model()
	m.add_campfire(&"fire1", "Fire One", Vector2(10, 10), false)
	m.add_campfire(&"fire2", "Fire Two", Vector2(20, 20), true)
	assert_array(m.shown_ids()).is_equal([&"fire2"])
	assert_int(m.all_markers().size()).is_equal(2)


func test_a_stop_shows_only_once_unlocked() -> void:
	var m: MapModel = _model()
	m.add_stop(&"s1", "Stop One", Vector2(10, 10), false)
	assert_array(m.markers_of(K.STOP)).is_empty()
	m.add_stop(&"s2", "Stop Two", Vector2(10, 10), true)
	assert_int(m.markers_of(K.STOP).size()).is_equal(1)
	assert_str(m.markers_of(K.STOP)[0].text).is_equal("Stop Two")


func test_a_shortcut_shows_only_once_unlocked_with_both_ends() -> void:
	var m: MapModel = _model()
	m.add_shortcut(&"lift_locked", "Lift", Vector2(0, 0), Vector2(0, 100), false)
	var open: MapModel.Marker = m.add_shortcut(&"lift_open", "Lift", Vector2(5, 0),
		Vector2(5, 300), true)
	assert_array(m.shown_ids()).is_equal([&"lift_open"])
	assert_vector(open.position).is_equal(Vector2(5, 0))
	assert_vector(open.end).is_equal(Vector2(5, 300))


func test_the_tax_office_and_landmarks_always_show() -> void:
	var m: MapModel = _model()
	m.add_landmark(K.TAX_OFFICE, &"tax", "Tax Office", Vector2(900, 50))
	m.add_landmark(K.LANDMARK, &"tower", "Tower", Vector2(100, 50))
	assert_int(m.markers_of(K.TAX_OFFICE).size()).is_equal(1)
	assert_int(m.markers_of(K.LANDMARK).size()).is_equal(1)


func test_markers_keep_their_order_and_kinds() -> void:
	var m: MapModel = _model()
	m.add_campfire(&"f", "F", Vector2.ZERO, true)
	m.add_stop(&"s", "S", Vector2.ZERO, true)
	m.add_landmark(K.TAX_OFFICE, &"t", "T", Vector2.ZERO)
	var kinds: Array[int] = []
	for mk: MapModel.Marker in m.markers():
		kinds.append(mk.kind)
	assert_array(kinds).is_equal([K.CAMPFIRE, K.STOP, K.TAX_OFFICE])


func test_you_are_here_is_unset_until_set_and_then_follows() -> void:
	var m: MapModel = _model()
	assert_bool(m.has_here).is_false()
	m.set_here(Vector2(10, 20))
	assert_bool(m.has_here).is_true()
	assert_vector(m.here).is_equal(Vector2(10, 20))
	m.set_here(Vector2(300, 40))
	assert_vector(m.here).is_equal(Vector2(300, 40))


func test_the_view_fits_the_bounds_and_keeps_their_shape() -> void:
	var m: MapModel = _model()
	# 1000 x 500 into 500 x 500: scale 0.5, centred vertically (125 px above).
	assert_float(m.view_scale(Vector2(500, 500))).is_equal(0.5)
	assert_vector(m.to_view(Vector2(0, 0), Vector2(500, 500))).is_equal(Vector2(0, 125))
	assert_vector(m.to_view(Vector2(1000, 500), Vector2(500, 500))).is_equal(Vector2(500, 375))
	var r: Rect2 = m.rect_to_view(Rect2(400, 0, 600, 250), Vector2(500, 500))
	assert_vector(r.position).is_equal(Vector2(200, 125))
	assert_vector(r.size).is_equal(Vector2(300, 125))


func test_the_view_handles_offset_bounds() -> void:
	var m := MapModel.new(Rect2(100, 100, 200, 100))
	assert_vector(m.to_view(Vector2(100, 100), Vector2(400, 200))).is_equal(Vector2.ZERO)
	assert_vector(m.to_view(Vector2(300, 200), Vector2(400, 200))).is_equal(Vector2(400, 200))


func test_empty_bounds_do_not_divide_by_zero() -> void:
	var m := MapModel.new()
	assert_float(m.view_scale(Vector2(100, 100))).is_equal(1.0)


func test_the_model_references_no_node() -> void:
	var src: String = (load("res://src/core/map_model.gd") as GDScript).source_code
	assert_bool(src.contains("Node")).is_false()
	assert_bool(src.contains("get_tree")).is_false()
