extends GdUnitTestSuite
## Slice 2 chunk 0: counts_for_loot on the Enemy base, and
## EncounterCluster.distance_to_nearest_member (per member, living only,
## agreeing with the Slice 1 aggro check).

const RIG: String = "res://scenes/player_rig.tscn"
const WALKER: String = "res://scenes/walker.tscn"
const ENEMY_SCENES: Array[String] = ["res://scenes/walker.tscn", "res://scenes/shielded.tscn",
		"res://scenes/flyer.tscn", "res://scenes/digger.tscn"]


func after_test() -> void:
	Tuning.load_all()


func _cluster(offsets: Array[Vector2], at: Vector2 = Vector2.ZERO) -> EncounterCluster:
	var c: EncounterCluster = auto_free(EncounterCluster.new())
	c.position = at
	for o: Vector2 in offsets:
		var e: Enemy = (load(WALKER) as PackedScene).instantiate() as Enemy
		e.position = o
		c.add_child(e)
	add_child(c)
	return c


func _player(at: Vector2) -> Player:
	var p: Player = auto_free((load(RIG) as PackedScene).instantiate() as Player)
	add_child(p)
	p.global_position = at
	return p


func _kill(e: Enemy) -> void:
	var hb: Hitbox = auto_free(Hitbox.new())
	hb.damage = 10000.0
	hb.source_id = &"brute"
	e.receive_hit(hb)


# --- counts_for_loot ---

func test_standard_enemies_count_for_loot() -> void:
	for path: String in ENEMY_SCENES:
		var e: Enemy = auto_free((load(path) as PackedScene).instantiate() as Enemy)
		assert_bool(e.counts_for_loot).override_failure_message(path).is_true()


func test_counts_for_loot_survives_a_cluster_reset() -> void:
	var c: EncounterCluster = auto_free(EncounterCluster.new())
	var e: Enemy = (load(WALKER) as PackedScene).instantiate() as Enemy
	e.counts_for_loot = false
	c.add_child(e)
	add_child(c)
	c.reset()
	assert_bool(c.members[0].counts_for_loot).is_false()


# --- distance_to_nearest_member ---

func test_distance_is_to_the_closest_member_not_the_centre() -> void:
	# Members at x = 100 and x = 300 (global, cluster at 1000, 0): the centre
	# would be x = 1200, 200 px away from a point at x = 1000.
	var c: EncounterCluster = _cluster([Vector2(100, 0), Vector2(300, 0)], Vector2(1000, 0))
	assert_float(c.distance_to_nearest_member(Vector2(1000, 0))).is_equal_approx(100.0, 1e-4)
	assert_float(c.distance_to_nearest_member(Vector2(1400, 0))).is_equal_approx(100.0, 1e-4)
	assert_float(c.distance_to_nearest_member(Vector2(1300, 50))).is_equal_approx(50.0, 1e-4)


func test_dead_members_are_ignored() -> void:
	var c: EncounterCluster = _cluster([Vector2(0, 0), Vector2(300, 0)])
	var near: Enemy = c.members[0]
	_kill(near)
	assert_float(c.distance_to_nearest_member(Vector2(-50, 0))).is_equal_approx(350.0, 1e-4)


func test_a_dying_member_is_ignored_while_still_listed() -> void:
	# Listeners to an enemy's died signal (loot, challenges) may run before
	# the cluster has dropped it from its members; it must not count then.
	var c: EncounterCluster = _cluster([Vector2(0, 0), Vector2(300, 0)])
	var near: Enemy = c.members[0]
	near.alive = false
	assert_bool(c.members.has(near)).is_true()
	assert_float(c.distance_to_nearest_member(Vector2(-50, 0))).is_equal_approx(350.0, 1e-4)


func test_no_living_member_is_infinitely_far() -> void:
	var c: EncounterCluster = _cluster([Vector2(0, 0)])
	_kill(c.members[0])
	assert_bool(is_inf(c.distance_to_nearest_member(Vector2.ZERO))).is_true()


func test_follows_members_that_move() -> void:
	var c: EncounterCluster = _cluster([Vector2(0, 0)])
	c.members[0].global_position = Vector2(500, 0)
	assert_float(c.distance_to_nearest_member(Vector2(0, 0))).is_equal_approx(500.0, 1e-4)


func test_agrees_with_aggro_at_exactly_the_radius() -> void:
	var radius: float = Tuning.globals.cluster_aggro_radius
	assert_float(radius).is_equal(200.0)
	var c: EncounterCluster = _cluster([Vector2(0, 0), Vector2(60, 0)], Vector2(2000, 2000))
	var p: Player = _player(Vector2(2060 + 200, 2000))
	assert_float(c.distance_to_nearest_member(p.global_position)).is_equal_approx(200.0, 1e-4)
	c.step()
	assert_bool(c.is_aggroed()).is_true()


func test_agrees_with_aggro_just_outside_the_radius() -> void:
	var c: EncounterCluster = _cluster([Vector2(0, 0), Vector2(60, 0)], Vector2(2000, 2000))
	var p: Player = _player(Vector2(2060 + 201, 2000))
	assert_float(c.distance_to_nearest_member(p.global_position)).is_greater(Tuning.globals.cluster_aggro_radius)
	c.step()
	assert_bool(c.is_aggroed()).is_false()


func test_pure_nearest_distance_matches_any_within() -> void:
	var members: Array[Vector2] = [Vector2(0, 0), Vector2(30, 40), Vector2(-90, 10)]
	var points: Array[Vector2] = [Vector2(0, 0), Vector2(250, 0), Vector2(30, 240), Vector2(-290, 10),
			Vector2(-291, 10), Vector2(100, 100)]
	for q: Vector2 in points:
		var d: float = ClusterState.nearest_distance(members, q)
		for r: float in [d - 0.01, d + 0.01]:
			if r < 0.0:
				continue  # a radius is never negative (any_within squares it)
			assert_bool(ClusterState.any_within(members, [q] as Array[Vector2], r)).is_equal(d <= r)
	assert_bool(is_inf(ClusterState.nearest_distance([] as Array[Vector2], Vector2.ZERO))).is_true()
