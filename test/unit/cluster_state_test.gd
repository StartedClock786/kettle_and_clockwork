extends GdUnitTestSuite
## Chunk 9: the pure encounter-cluster state.


func _counter(sig: Signal) -> Array:
	var count: Array = [0]
	sig.connect(func() -> void: count[0] += 1)
	return count


func test_new_cluster_is_dormant_and_armed() -> void:
	var c := ClusterState.new(4)
	assert_int(c.member_count).is_equal(4)
	assert_int(c.alive_count).is_equal(4)
	assert_bool(c.is_aggroed).is_false()
	assert_bool(c.is_cleared).is_false()


func test_negative_count_is_clamped_to_zero() -> void:
	assert_int(ClusterState.new(-3).member_count).is_equal(0)


func test_notice_inside_radius_aggros() -> void:
	var c := ClusterState.new(2)
	var members: Array[Vector2] = [Vector2(0, 0), Vector2(500, 0)]
	var players: Array[Vector2] = [Vector2(650, 0)]
	assert_bool(c.notice(members, players, 200.0)).is_true()
	assert_bool(c.is_aggroed).is_true()


func test_notice_at_exactly_the_radius_aggros() -> void:
	var c := ClusterState.new(1)
	var members: Array[Vector2] = [Vector2.ZERO]
	var players: Array[Vector2] = [Vector2(120, 160)]  # exactly 200 away
	assert_bool(c.notice(members, players, 200.0)).is_true()


func test_notice_just_outside_radius_does_not_aggro() -> void:
	var c := ClusterState.new(1)
	var members: Array[Vector2] = [Vector2.ZERO]
	var players: Array[Vector2] = [Vector2(200.01, 0)]
	assert_bool(c.notice(members, players, 200.0)).is_false()
	assert_bool(c.is_aggroed).is_false()


func test_notice_checks_every_player() -> void:
	var c := ClusterState.new(1)
	var members: Array[Vector2] = [Vector2.ZERO]
	var players: Array[Vector2] = [Vector2(900, 0), Vector2(0, 150)]
	assert_bool(c.notice(members, players, 200.0)).is_true()


func test_notice_with_no_players_or_members_does_nothing() -> void:
	var c := ClusterState.new(1)
	var none: Array[Vector2] = []
	var one: Array[Vector2] = [Vector2.ZERO]
	assert_bool(c.notice(one, none, 200.0)).is_false()
	assert_bool(c.notice(none, one, 200.0)).is_false()


func test_damage_aggros() -> void:
	var c := ClusterState.new(3)
	c.on_member_damaged()
	assert_bool(c.is_aggroed).is_true()


func test_aggroed_emits_once() -> void:
	var c := ClusterState.new(3)
	var count: Array = _counter(c.aggroed)
	var members: Array[Vector2] = [Vector2.ZERO]
	var players: Array[Vector2] = [Vector2(10, 0)]
	c.on_member_damaged()
	c.notice(members, players, 200.0)
	c.aggro()
	c.on_member_damaged()
	assert_int(count[0]).is_equal(1)


func test_stays_aggroed_when_player_leaves() -> void:
	var c := ClusterState.new(1)
	var members: Array[Vector2] = [Vector2.ZERO]
	var near: Array[Vector2] = [Vector2(10, 0)]
	var far: Array[Vector2] = [Vector2(1000, 0)]
	c.notice(members, near, 200.0)
	assert_bool(c.notice(members, far, 200.0)).is_true()


func test_cleared_emits_exactly_once_on_last_death() -> void:
	var c := ClusterState.new(3)
	var count: Array = _counter(c.cleared)
	c.on_member_died()
	c.on_member_died()
	assert_int(count[0]).is_equal(0)
	assert_bool(c.is_cleared).is_false()
	c.on_member_died()
	assert_int(count[0]).is_equal(1)
	assert_bool(c.is_cleared).is_true()
	c.on_member_died()  # a stray extra death report changes nothing
	assert_int(count[0]).is_equal(1)
	assert_int(c.alive_count).is_equal(0)


func test_cleared_cluster_cannot_aggro() -> void:
	var c := ClusterState.new(1)
	var count: Array = _counter(c.aggroed)
	c.on_member_died()
	c.on_member_damaged()
	assert_bool(c.is_aggroed).is_false()
	assert_int(count[0]).is_equal(0)


func test_reset_rearms() -> void:
	var c := ClusterState.new(2)
	var aggros: Array = _counter(c.aggroed)
	var clears: Array = _counter(c.cleared)
	c.on_member_damaged()
	c.on_member_died()
	c.on_member_died()
	c.reset()
	assert_int(c.alive_count).is_equal(2)
	assert_bool(c.is_aggroed).is_false()
	assert_bool(c.is_cleared).is_false()
	c.on_member_damaged()
	c.on_member_died()
	c.on_member_died()
	assert_int(aggros[0]).is_equal(2)
	assert_int(clears[0]).is_equal(2)


func test_reset_with_a_new_count() -> void:
	var c := ClusterState.new(2)
	c.reset(5)
	assert_int(c.member_count).is_equal(5)
	assert_int(c.alive_count).is_equal(5)


func test_any_within() -> void:
	var a: Array[Vector2] = [Vector2(0, 0), Vector2(1000, 0)]
	var b: Array[Vector2] = [Vector2(1150, 0)]
	assert_bool(ClusterState.any_within(a, b, 150.0)).is_true()
	assert_bool(ClusterState.any_within(a, b, 149.9)).is_false()


# --- chunk 6: loading an already-cleared cluster ---

func test_set_cleared_clears_without_emitting() -> void:
	var c := ClusterState.new(3)
	var aggros: Array = _counter(c.aggroed)
	var clears: Array = _counter(c.cleared)
	c.set_cleared()
	assert_bool(c.is_cleared).is_true()
	assert_bool(c.is_aggroed).is_false()
	assert_int(c.alive_count).is_equal(0)
	assert_int(aggros[0]).is_equal(0)
	assert_int(clears[0]).is_equal(0)


func test_a_set_cleared_cluster_ignores_notice_damage_and_deaths() -> void:
	var c := ClusterState.new(2)
	var clears: Array = _counter(c.cleared)
	c.set_cleared()
	var members: Array[Vector2] = [Vector2.ZERO]
	var players: Array[Vector2] = [Vector2.ZERO]
	assert_bool(c.notice(members, players, 200.0)).is_false()
	c.on_member_damaged()
	c.on_member_died()
	assert_bool(c.is_aggroed).is_false()
	assert_int(clears[0]).is_equal(0)


func test_reset_rearms_a_set_cleared_cluster() -> void:
	var c := ClusterState.new(2)
	c.set_cleared()
	c.reset()
	assert_bool(c.is_cleared).is_false()
	assert_int(c.alive_count).is_equal(2)
