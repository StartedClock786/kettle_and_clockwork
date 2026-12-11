extends GdUnitTestSuite
## Slice 3 chunk 13: ForeclosureGrid (plan section 4.11, phase 3), pure.

const T: float = 32.0


## A 10 x 10 floor (tiles 0..9), minus [param walls].
func _grid(walls: Array[Vector2i] = []) -> ForeclosureGrid:
	var cells: Array[Vector2i] = []
	for y: int in 10:
		for x: int in 10:
			if not walls.has(Vector2i(x, y)):
				cells.append(Vector2i(x, y))
	return ForeclosureGrid.new(cells, T, 2, 0.4)


func _sorted(cells: Array[Vector2i]) -> Array[Vector2i]:
	var out: Array[Vector2i] = cells.duplicate()
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	return out


func test_a_patch_is_2_by_2_tiles_centred_on_the_slam() -> void:
	var g: ForeclosureGrid = _grid()
	# (160, 160) is the corner of tiles 4 and 5.
	assert_array(_sorted(g.patch_cells(Vector2(160, 160)))).is_equal(
		[Vector2i(4, 4), Vector2i(5, 4), Vector2i(4, 5), Vector2i(5, 5)])
	# Inside tile (4, 4), nearer its bottom-right corner.
	assert_array(_sorted(g.patch_cells(Vector2(150, 150)))).is_equal(
		[Vector2i(4, 4), Vector2i(5, 4), Vector2i(4, 5), Vector2i(5, 5)])


func test_standing_on_a_stamped_tile_is_foreclosed() -> void:
	var g: ForeclosureGrid = _grid()
	assert_bool(g.stamp(Vector2(160, 160))).is_true()
	assert_bool(g.is_foreclosed(Vector2(140, 140))).is_true()
	assert_bool(g.is_foreclosed(Vector2(180, 180))).is_true()
	assert_bool(g.is_foreclosed(Vector2(100, 160))).is_false()
	assert_int(g.covered_count()).is_equal(4)


func test_walls_are_never_covered_or_counted() -> void:
	var g: ForeclosureGrid = _grid([Vector2i(4, 4)])
	assert_int(g.floor_count()).is_equal(99)
	assert_bool(g.stamp(Vector2(160, 160))).is_true()
	assert_int(g.covered_count()).is_equal(3)
	assert_bool(g.is_foreclosed(Vector2(144, 144))).is_false()


func test_overlapping_patches_count_each_tile_once() -> void:
	var g: ForeclosureGrid = _grid()
	g.stamp(Vector2(160, 160))
	assert_bool(g.stamp(Vector2(192, 160))).is_true()
	assert_int(g.covered_count()).is_equal(6)
	assert_bool(g.stamp(Vector2(160, 160))).is_false()


func test_patches_never_cover_more_than_40_percent() -> void:
	var g: ForeclosureGrid = _grid()
	assert_int(g.cap()).is_equal(40)
	var stamped: int = 0
	for y: int in 5:
		for x: int in 5:
			if g.stamp(Vector2(64 * x + 32, 64 * y + 32)):
				stamped += 1
			assert_float(g.covered_fraction()).is_less_equal(0.4)
	assert_int(stamped).is_equal(10)
	assert_int(g.covered_count()).is_equal(40)


func test_a_patch_that_would_pass_the_cap_is_not_stamped_at_all() -> void:
	var cells: Array[Vector2i] = []
	for y: int in 10:
		for x: int in 10:
			cells.append(Vector2i(x, y))
	var g := ForeclosureGrid.new(cells, T, 2, 0.06)  # cap 6
	assert_bool(g.stamp(Vector2(64, 64))).is_true()
	assert_bool(g.stamp(Vector2(256, 256))).is_false()
	assert_int(g.covered_count()).is_equal(4)
	# Two new tiles still fit.
	assert_bool(g.stamp(Vector2(96, 64))).is_true()
	assert_int(g.covered_count()).is_equal(6)


func test_clear_takes_every_patch_away() -> void:
	var g: ForeclosureGrid = _grid()
	g.stamp(Vector2(160, 160))
	g.clear()
	assert_int(g.covered_count()).is_equal(0)
	assert_bool(g.is_foreclosed(Vector2(160, 160))).is_false()


func test_configure_reads_patch_size_and_cap() -> void:
	var g: ForeclosureGrid = _grid()
	var stats := TaxCollectorStats.new()
	stats.patch_tiles = 3
	stats.patch_max_fraction = 0.3
	g.configure(stats)
	assert_int(g.patch_cells(Vector2(160, 160)).size()).is_equal(9)
	assert_int(g.cap()).is_equal(30)
