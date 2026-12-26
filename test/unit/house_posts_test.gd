extends GdUnitTestSuite
## Slice 4.5 chunk 6: which soldier's attack breaks which post
## ([HousePosts]).

const R := HousePosts.Result


func test_each_post_falls_only_to_its_own_soldier() -> void:
	for post: int in HousePosts.LAST:
		for kind: int in ChaseRules.KIND_COUNT:
			var p := HousePosts.new(post)
			assert_bool(p.needs(kind)).is_equal(kind == post)
			assert_int(p.take(post, kind)).is_equal(R.FELL if kind == post else R.IGNORED)
			assert_int(p.fallen).is_equal(post + 1 if kind == post else post)


func test_the_last_post_needs_all_three_in_any_order_once_each() -> void:
	for order: Array in [[0, 1, 2], [2, 1, 0], [1, 2, 0]]:
		var p := HousePosts.new(HousePosts.LAST)
		assert_int(p.take(3, order[0])).is_equal(R.CRACKED)
		assert_int(p.take(3, order[0])).is_equal(R.IGNORED)
		assert_int(p.take(3, order[1])).is_equal(R.CRACKED)
		assert_int(p.fallen).is_equal(3)
		assert_int(p.take(3, order[2])).is_equal(R.FELL)
		assert_int(p.fallen).is_equal(HousePosts.COUNT)
		assert_int(p.current()).is_equal(-1)


func test_only_the_current_post_can_be_hit() -> void:
	var p := HousePosts.new()
	for post: int in [-1, 1, 2, 3, 4]:
		for kind: int in ChaseRules.KIND_COUNT:
			assert_int(p.take(post, kind)).is_equal(R.IGNORED)
	assert_int(p.fallen).is_equal(0)
	assert_int(p.take(0, 0)).is_equal(R.FELL)
	assert_int(p.take(0, 0)).is_equal(R.IGNORED)


func test_the_second_post_takes_as_many_bullets_as_asked() -> void:
	var p := HousePosts.new(1)
	assert_int(p.take(1, ChaseRules.SHOOTER, 3)).is_equal(R.CRACKED)
	assert_int(p.take(1, ChaseRules.SHOOTER, 3)).is_equal(R.CRACKED)
	assert_int(p.take(1, ChaseRules.SHOOTER, 3)).is_equal(R.FELL)
	assert_int(p.hits).is_equal(0)


func test_an_unknown_soldier_or_a_finished_house_takes_nothing() -> void:
	assert_int(HousePosts.new(3).take(3, 3)).is_equal(R.IGNORED)
	assert_int(HousePosts.new(3).take(3, -1)).is_equal(R.IGNORED)
	assert_int(HousePosts.new(9).take(3, 0)).is_equal(R.IGNORED)


func test_the_reach_of_an_attack_at_its_edge() -> void:
	assert_bool(HousePosts.reaches(Vector2(58, 0), 20.0, Vector2.ZERO, 14.0, 24.0)).is_true()
	assert_bool(HousePosts.reaches(Vector2(58.1, 0), 20.0, Vector2.ZERO, 14.0, 24.0)).is_false()
