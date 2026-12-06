extends GdUnitTestSuite


func _list(items: Array) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for v: Vector2 in items:
		out.append(v)
	return out


func test_empty_gives_minus_one() -> void:
	assert_int(NearestTarget.index_of(Vector2.ZERO, _list([]))).is_equal(-1)


func test_single_target() -> void:
	assert_int(NearestTarget.index_of(Vector2.ZERO, _list([Vector2(500, 0)]))).is_equal(0)


func test_picks_the_nearest_of_two() -> void:
	var targets: Array[Vector2] = _list([Vector2(200, 0), Vector2(100, 0)])
	assert_int(NearestTarget.index_of(Vector2.ZERO, targets)).is_equal(1)
	assert_int(NearestTarget.index_of(Vector2(250, 0), targets)).is_equal(0)


func test_distance_is_euclidean() -> void:
	var targets: Array[Vector2] = _list([Vector2(100, 100), Vector2(0, 130)])
	assert_int(NearestTarget.index_of(Vector2.ZERO, targets)).is_equal(1)


func test_ties_go_to_the_lowest_index() -> void:
	var targets: Array[Vector2] = _list([Vector2(100, 0), Vector2(-100, 0)])
	assert_int(NearestTarget.index_of(Vector2.ZERO, targets)).is_equal(0)
