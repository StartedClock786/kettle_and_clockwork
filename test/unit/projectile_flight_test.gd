extends GdUnitTestSuite
## Chunk 6: straight flight with a range limit.

const DT: float = 1.0 / 60.0


func test_moves_at_speed_along_the_direction() -> void:
	var f := ProjectileFlight.new(Vector2.DOWN, 420.0, 360.0)
	var motion: Vector2 = f.advance(0.1)
	assert_vector(motion).is_equal_approx(Vector2(0, 42), Vector2(0.0001, 0.0001))
	assert_float(f.travelled).is_equal_approx(42.0, 0.0001)


func test_direction_is_normalized() -> void:
	var f := ProjectileFlight.new(Vector2(3, 4), 100.0, 360.0)
	assert_float(f.advance(1.0).length()).is_equal_approx(100.0, 0.0001)


func test_zero_direction_faces_right() -> void:
	var f := ProjectileFlight.new(Vector2.ZERO, 100.0, 360.0)
	assert_vector(f.direction).is_equal(Vector2.RIGHT)


func test_spent_at_exactly_360_px_never_beyond() -> void:
	var f := ProjectileFlight.new(Vector2.RIGHT, 420.0, 360.0)
	var total: Vector2 = Vector2.ZERO
	var ticks: int = 0
	while not f.is_spent() and ticks < 1000:
		total += f.advance(DT)
		ticks += 1
	assert_float(total.x).is_equal_approx(360.0, 0.0001)
	assert_float(f.travelled).is_equal(360.0)
	# 360 / 7 px per tick = 51.4, so 52 ticks, the last one clamped.
	assert_int(ticks).is_equal(52)
	assert_vector(f.advance(DT)).is_equal(Vector2.ZERO)


func test_not_spent_before_the_range() -> void:
	var f := ProjectileFlight.new(Vector2.RIGHT, 420.0, 360.0)
	for i: int in 51:
		f.advance(DT)
	assert_bool(f.is_spent()).is_false()
	assert_float(f.travelled).is_less(360.0)


func test_zero_delta_does_not_move() -> void:
	var f := ProjectileFlight.new(Vector2.RIGHT, 420.0, 360.0)
	assert_vector(f.advance(0.0)).is_equal(Vector2.ZERO)
