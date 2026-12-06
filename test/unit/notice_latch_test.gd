extends GdUnitTestSuite
## Slice 2 chunk 7 (plan section 4.5): when the Audit Notice shows: within
## 320 px of the nearest living member, then not again until every player has
## been beyond 400 px; once for two players.


func _d(values: Array) -> Array[float]:
	var out: Array[float] = []
	for v: Variant in values:
		out.append(float(v))
	return out


func test_shows_at_320_not_at_321() -> void:
	var latch := NoticeLatch.new()
	assert_int(latch.update(_d([321.0]))).is_equal(-1)
	assert_int(latch.update(_d([320.0]))).is_equal(0)


func test_shows_once_while_near() -> void:
	var latch := NoticeLatch.new()
	assert_int(latch.update(_d([300.0]))).is_equal(0)
	for d: float in [250.0, 100.0, 320.0, 390.0, 400.0, 10.0]:
		assert_int(latch.update(_d([d]))).is_equal(-1)


func test_shows_again_only_after_going_beyond_400() -> void:
	var latch := NoticeLatch.new()
	latch.update(_d([300.0]))
	latch.update(_d([400.0]))
	assert_int(latch.update(_d([300.0]))).is_equal(-1)
	latch.update(_d([401.0]))
	assert_int(latch.update(_d([300.0]))).is_equal(0)


func test_beyond_400_but_not_back_within_320_does_not_show() -> void:
	var latch := NoticeLatch.new()
	latch.update(_d([300.0]))
	latch.update(_d([500.0]))
	assert_int(latch.update(_d([350.0]))).is_equal(-1)
	assert_int(latch.update(_d([320.0]))).is_equal(0)


func test_not_allowed_never_shows_but_rearms() -> void:
	var latch := NoticeLatch.new()
	assert_int(latch.update(_d([100.0]), false)).is_equal(-1)
	assert_bool(latch.latched).is_false()
	latch.update(_d([100.0]))
	latch.update(_d([900.0]), false)
	assert_bool(latch.latched).is_false()


func test_no_living_members_never_shows() -> void:
	var latch := NoticeLatch.new()
	assert_int(latch.update(_d([INF]))).is_equal(-1)


func test_two_players_arriving_together_show_it_once() -> void:
	var latch := NoticeLatch.new()
	assert_int(latch.update(_d([310.0, 300.0]))).is_equal(1)
	assert_int(latch.update(_d([200.0, 200.0]))).is_equal(-1)


func test_the_triggering_player_is_the_nearer_one() -> void:
	var latch := NoticeLatch.new()
	assert_int(latch.update(_d([250.0, 300.0]))).is_equal(0)


func test_a_second_player_arriving_later_does_not_show_it_again() -> void:
	var latch := NoticeLatch.new()
	latch.update(_d([300.0, 900.0]))
	assert_int(latch.update(_d([300.0, 300.0]))).is_equal(-1)


func test_rearms_only_when_every_player_is_beyond_400() -> void:
	var latch := NoticeLatch.new()
	latch.update(_d([300.0, 900.0]))
	latch.update(_d([900.0, 350.0]))
	assert_int(latch.update(_d([300.0, 350.0]))).is_equal(-1)
	latch.update(_d([900.0, 900.0]))
	assert_int(latch.update(_d([900.0, 300.0]))).is_equal(1)


func test_radii_are_tunable() -> void:
	var latch := NoticeLatch.new(500.0, 600.0)
	assert_int(latch.update(_d([480.0]))).is_equal(0)
	latch.update(_d([550.0]))
	assert_int(latch.update(_d([480.0]))).is_equal(-1)


func test_reset_opens_the_latch() -> void:
	var latch := NoticeLatch.new()
	latch.update(_d([100.0]))
	latch.reset()
	assert_int(latch.update(_d([100.0]))).is_equal(0)
