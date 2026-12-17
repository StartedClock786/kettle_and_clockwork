extends GdUnitTestSuite
## Slice 4 chunk 12 (plan section 4.8 quest 7, section 4.9 Lamp Warden):
## [LampRow], the pure rules of *Light Tax*'s lamp row. Lighting once,
## snuffing only while a Warden stands (so the lamps stay lit once every
## Warden is down), the count and the full row, the nearest lit lamp a
## Warden makes for, and the snuff time to the tick.


func test_a_lamp_lights_once() -> void:
	var m: int = LampRow.light(0, 3)
	assert_bool(LampRow.is_lit(m, 3)).is_true()
	assert_int(LampRow.lit_count(m)).is_equal(1)
	assert_int(LampRow.light(m, 3)).is_equal(m)
	for i: int in LampRow.COUNT:
		if i != 3:
			assert_bool(LampRow.is_lit(m, i)).is_false()


func test_out_of_range_lamps_change_nothing() -> void:
	assert_int(LampRow.light(5, -1)).is_equal(5)
	assert_int(LampRow.light(5, LampRow.COUNT)).is_equal(5)
	assert_int(LampRow.snuff(5, LampRow.COUNT, 3)).is_equal(5)
	assert_bool(LampRow.is_lit(LampRow.FULL, LampRow.COUNT)).is_false()
	assert_bool(LampRow.is_lit(LampRow.FULL, -1)).is_false()


func test_a_warden_snuffs_a_lit_lamp() -> void:
	var m: int = LampRow.light(LampRow.light(0, 0), 5)
	var after: int = LampRow.snuff(m, 5, 1)
	assert_bool(LampRow.is_lit(after, 5)).is_false()
	assert_bool(LampRow.is_lit(after, 0)).is_true()
	# Snuffing an unlit lamp changes nothing.
	assert_int(LampRow.snuff(after, 5, 1)).is_equal(after)


func test_the_lamps_stay_lit_once_every_warden_is_down() -> void:
	var m: int = LampRow.light(0, 2)
	assert_bool(LampRow.stays_lit(0)).is_true()
	assert_bool(LampRow.stays_lit(1)).is_false()
	assert_int(LampRow.snuff(m, 2, 0)).is_equal(m)
	assert_int(LampRow.snuff(m, 2, -1)).is_equal(m)


func test_the_row_is_lit_with_all_eight() -> void:
	var m: int = 0
	for i: int in LampRow.COUNT:
		assert_bool(LampRow.all_lit(m)).is_false()
		m = LampRow.light(m, i)
		assert_int(LampRow.lit_count(m)).is_equal(i + 1)
	assert_bool(LampRow.all_lit(m)).is_true()
	assert_int(m).is_equal(LampRow.FULL)
	assert_int(LampRow.COUNT).is_equal(8)


func test_a_warden_makes_for_the_nearest_lit_lamp() -> void:
	var spots: Array[Vector2] = []
	for i: int in LampRow.COUNT:
		spots.append(Vector2(100 * i, 0))
	assert_int(LampRow.nearest_lit(Vector2(350, 0), spots, 0)).is_equal(-1)
	var m: int = LampRow.light(LampRow.light(0, 1), 6)
	assert_int(LampRow.nearest_lit(Vector2(350, 0), spots, m)).is_equal(1)
	assert_int(LampRow.nearest_lit(Vector2(420, 0), spots, m)).is_equal(6)
	# A tie goes to the lower index.
	m = LampRow.light(LampRow.light(0, 2), 4)
	assert_int(LampRow.nearest_lit(Vector2(300, 0), spots, m)).is_equal(2)


func test_a_snuff_takes_the_snuff_time_to_the_tick() -> void:
	var dt: float = 1.0 / 60.0
	var t: float = 0.0
	for i: int in 89:
		t += dt
	assert_bool(LampRow.snuff_done(t, 1.5)).is_false()
	t += dt
	assert_bool(LampRow.snuff_done(t, 1.5)).is_true()
	assert_bool(LampRow.snuff_done(0.0, 0.0)).is_true()
