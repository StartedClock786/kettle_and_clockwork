extends GdUnitTestSuite
## Slice 3 chunk 6 (plan section 4.6): patrol groups walking their path,
## the leash (give up past 900 px, untargetable on the way home, healed and
## dormant at home, a fully leashed cluster dormant again), and off-screen
## sleep beyond 1600 px. Enemies are driven by hand with
## [method Enemy.process_tick]; nothing here waits for a real frame.

const DT: float = 1.0 / 60.0
const RIG: String = "res://scenes/player_rig.tscn"
const WALKER: String = "res://scenes/walker.tscn"
const SHOOTER: String = "res://scenes/shooter.tscn"
const HEAVY: String = "res://scenes/heavy.tscn"
## The Walker's 70 px/s at 70%.
const PATROL_SPEED: float = 49.0


func after_test() -> void:
	Tuning.load_all()


## A cluster at [param at] with one enemy per offset; with [param path] (local
## points) it is a patrol group, [param closed] making it loop.
func _cluster(offsets: Array[Vector2], path: PackedVector2Array = PackedVector2Array(),
		closed: bool = false, at: Vector2 = Vector2.ZERO, scene: String = WALKER) -> EncounterCluster:
	var c: EncounterCluster = auto_free(EncounterCluster.new())
	c.position = at
	if not path.is_empty():
		var line := Line2D.new()
		line.points = path
		line.closed = closed
		c.add_child(line)
	for o: Vector2 in offsets:
		var e: Enemy = (load(scene) as PackedScene).instantiate() as Enemy
		e.position = o
		c.add_child(e)
	add_child(c)
	return c


func _enemy(at: Vector2, scene: String = WALKER) -> Enemy:
	var e: Enemy = auto_free((load(scene) as PackedScene).instantiate() as Enemy)
	add_child(e)
	e.global_position = at
	return e


func _player(at: Vector2) -> Player:
	var p: Player = auto_free((load(RIG) as PackedScene).instantiate() as Player)
	add_child(p)
	p.global_position = at
	p.set_physics_process(false)
	return p


func _hit(damage: float, source: StringName = &"brute") -> Hitbox:
	var hb: Hitbox = auto_free(Hitbox.new())
	hb.damage = damage
	hb.source_id = source
	return hb


func _tick(enemies: Array, ticks: int, cluster: EncounterCluster = null) -> void:
	for i: int in ticks:
		if cluster != null:
			cluster.step()
		for e: Enemy in enemies:
			if is_instance_valid(e):
				e.process_tick(DT)


## Ticks until [param e] is home (at most [param limit] ticks).
func _walk_home(e: Enemy, limit: int = 2000, cluster: EncounterCluster = null) -> void:
	for i: int in limit:
		if not e.is_returning():
			return
		if cluster != null:
			cluster.step()
		e.process_tick(DT)


func _counter(sig: Signal) -> Array:
	var count: Array = [0]
	sig.connect(func(_c: Variant) -> void: count[0] += 1)
	return count


# --- patrols ---

func test_a_line2d_child_makes_a_patrol_group() -> void:
	var plain: EncounterCluster = _cluster([Vector2.ZERO])
	assert_bool(plain.is_patrol()).is_false()
	var c: EncounterCluster = _cluster([Vector2.ZERO],
		PackedVector2Array([Vector2.ZERO, Vector2(400, 0)]), false, Vector2(0, 300))
	assert_bool(c.is_patrol()).is_true()
	assert_float(c.patrol.length()).is_equal_approx(400.0, 0.001)
	# The path is in world space and hidden in play.
	assert_vector(c.patrol.point_at(0.0)).is_equal(Vector2(0, 300))
	for child: Node in c.get_children():
		if child is Line2D:
			assert_bool((child as Line2D).visible).is_false()
	assert_object(c.members[0].patrol).is_same(c.patrol)
	assert_bool(c.members[0].dormant).is_true()


func test_a_patrol_walks_its_path_at_70_percent_speed() -> void:
	_player(Vector2(0, 1000))  # within the sim radius, far from aggro
	var c: EncounterCluster = _cluster([Vector2.ZERO],
		PackedVector2Array([Vector2.ZERO, Vector2(400, 0)]))
	var e: Enemy = c.members[0]
	_tick([e], 60, c)
	assert_float(e.global_position.x).is_equal_approx(PATROL_SPEED, 0.5)
	assert_float(e.global_position.y).is_equal_approx(0.0, 0.01)
	assert_bool(c.is_aggroed()).is_false()


func test_patrol_speed_follows_live_tuning() -> void:
	_player(Vector2(0, 1000))
	Tuning.globals.patrol_speed_mult = 1.0
	var c: EncounterCluster = _cluster([Vector2.ZERO],
		PackedVector2Array([Vector2.ZERO, Vector2(400, 0)]))
	_tick([c.members[0]], 60, c)
	assert_float(c.members[0].global_position.x).is_equal_approx(70.0, 0.5)


func test_an_open_path_is_walked_back_and_forth() -> void:
	_player(Vector2(0, 1000))
	var c: EncounterCluster = _cluster([Vector2.ZERO],
		PackedVector2Array([Vector2.ZERO, Vector2(100, 0)]))
	var e: Enemy = c.members[0]
	_tick([e], 180, c)  # 147 px: out 100, back 47
	assert_float(e.global_position.x).is_equal_approx(53.0, 1.0)
	assert_int(e.patrol_cursor.dir).is_equal(-1)
	_tick([e], 120, c)  # 98 px more: back to 0 and out 45
	assert_float(e.global_position.x).is_equal_approx(45.0, 1.0)
	assert_int(e.patrol_cursor.dir).is_equal(1)


func test_a_closed_path_loops() -> void:
	_player(Vector2(50, 1000))
	var c: EncounterCluster = _cluster([Vector2.ZERO], PackedVector2Array([Vector2.ZERO,
		Vector2(100, 0), Vector2(100, 100), Vector2(0, 100)]), true)
	var e: Enemy = c.members[0]
	_tick([e], 180, c)  # 147 px: along the top, 47 down the right side
	assert_vector(e.global_position).is_equal_approx(Vector2(100, 47), Vector2(1.5, 1.5))
	_tick([e], 300, c)  # 245 px more: 392 in all, nearly round
	assert_vector(e.global_position).is_equal_approx(Vector2(0, 8), Vector2(1.5, 1.5))
	assert_int(e.patrol_cursor.dir).is_equal(1)


func test_a_patrol_wakes_by_aggro_like_any_cluster() -> void:
	var p: Player = _player(Vector2(240, 0))
	var c: EncounterCluster = _cluster([Vector2.ZERO],
		PackedVector2Array([Vector2.ZERO, Vector2(400, 0)]))
	var e: Enemy = c.members[0]
	_tick([e], 60, c)  # walks toward the player along the path: 49 px in
	assert_bool(c.is_aggroed()).is_true()
	assert_bool(e.dormant).is_false()
	assert_object(e.target).is_same(p)


func test_a_patrol_resets_to_its_placed_positions_still_patrolling() -> void:
	_player(Vector2(0, 1000))
	var c: EncounterCluster = _cluster([Vector2.ZERO, Vector2(-40, 0)],
		PackedVector2Array([Vector2.ZERO, Vector2(400, 0)]))
	_tick(c.members, 60, c)
	c.members[0].receive_hit(_hit(10000.0))
	c.reset()
	assert_int(c.members.size()).is_equal(2)
	assert_vector(c.members[0].global_position).is_equal(Vector2.ZERO)
	for e: Enemy in c.members:
		assert_bool(e.dormant).is_true()
		assert_object(e.patrol).is_same(c.patrol)
	assert_bool(c.is_aggroed()).is_false()


func test_a_patrol_clears_like_any_cluster() -> void:
	var c: EncounterCluster = _cluster([Vector2.ZERO, Vector2(-40, 0)],
		PackedVector2Array([Vector2.ZERO, Vector2(400, 0)]))
	var cleared: Array = _counter(c.cluster_cleared)
	for e: Enemy in c.members.duplicate():
		e.receive_hit(_hit(10000.0))
	assert_int(cleared[0]).is_equal(1)


# --- leash ---

func test_an_awake_member_past_900_px_from_home_leashes() -> void:
	_player(Vector2(0, 0))
	var c: EncounterCluster = _cluster([Vector2(1000, 0)])
	var e: Enemy = c.members[0]
	c.aggro()
	e.global_position = Vector2(1000, 899)  # 899 px from home: keeps chasing
	_tick([e], 1, c)
	assert_bool(e.is_returning()).is_false()
	var leashed: Array = _counter(e.leashed)
	e.global_position = Vector2(1000, 901)
	_tick([e], 1, c)
	assert_bool(e.is_returning()).is_true()
	assert_int(leashed[0]).is_equal(1)
	assert_object(e.target).is_null()


func test_leash_radius_follows_live_tuning() -> void:
	_player(Vector2(0, 0))
	Tuning.globals.leash_radius = 300.0
	var c: EncounterCluster = _cluster([Vector2(1000, 0)])
	var e: Enemy = c.members[0]
	c.aggro()
	e.global_position = Vector2(1000, 301)
	_tick([e], 1, c)
	assert_bool(e.is_returning()).is_true()


func test_a_dormant_member_or_a_loose_enemy_never_leashes() -> void:
	_player(Vector2(0, 0))
	var c: EncounterCluster = _cluster([Vector2(1000, 0)])
	var e: Enemy = c.members[0]
	e.global_position = Vector2(1000, 1000)
	_tick([e], 1)
	assert_bool(e.is_returning()).is_false()
	var loose: Enemy = _enemy(Vector2(1000, 1000))
	_tick([loose], 1)
	assert_bool(loose.has_home).is_false()
	assert_bool(loose.is_returning()).is_false()


func test_a_returning_enemy_walks_home_at_1_5x_speed_and_is_untargetable() -> void:
	_player(Vector2(0, 0))
	var c: EncounterCluster = _cluster([Vector2(1000, 0)])
	var e: Enemy = c.members[0]
	c.aggro()
	e.global_position = Vector2(1000, 1000)
	_tick([e], 1, c)
	assert_bool(e.is_targetable()).is_false()
	assert_bool(e.target_info().targetable).is_false()
	var hp: float = e.health.current
	e.receive_hit(_hit(5.0))
	assert_float(e.health.current).is_equal(hp)
	var before: Vector2 = e.global_position
	_tick([e], 60, c)
	# 70 px/s x 1.5, straight at home.
	assert_float(before.distance_to(e.global_position)).is_equal_approx(105.0, 0.5)
	assert_float(e.global_position.x).is_equal_approx(1000.0, 1.5)


func test_home_heals_to_full_and_stands_dormant() -> void:
	_player(Vector2(0, 0))
	var c: EncounterCluster = _cluster([Vector2(1000, 0), Vector2(1000, 60)])
	var e: Enemy = c.members[0]
	e.receive_hit(_hit(10.0))  # wakes the cluster too
	assert_bool(c.is_aggroed()).is_true()
	e.global_position = Vector2(1000, -1000)
	_tick([e], 1, c)
	var home: Array = _counter(e.returned_home)
	_walk_home(e)
	assert_int(home[0]).is_equal(1)
	assert_vector(e.global_position).is_equal_approx(Vector2(1000, 0), Vector2(0.01, 0.01))
	assert_float(e.health.current).is_equal(e.health.max_hp)
	assert_bool(e.dormant).is_true()
	assert_bool(e.is_targetable()).is_true()
	# It stands there: the player is far away.
	_tick([e], 30, c)
	assert_vector(e.global_position).is_equal_approx(Vector2(1000, 0), Vector2(0.01, 0.01))


func test_a_leash_clears_the_bleed_and_drops_the_attack() -> void:
	_player(Vector2(0, 0))
	var c: EncounterCluster = _cluster([Vector2(1000, 0)], PackedVector2Array(), false,
		Vector2.ZERO, HEAVY)
	var heavy: Heavy = c.members[0] as Heavy
	c.aggro()
	heavy.add_bleed(2, Tuning.hero(&"vampire"), null, &"vampire")
	heavy.heavy.state = HeavyCycle.State.WINDUP
	heavy.global_position = Vector2(1000, 1000)
	_tick([heavy], 1, c)
	assert_bool(heavy.is_returning()).is_true()
	assert_int(heavy.bleed_stacks()).is_equal(0)
	assert_int(heavy.heavy.state).is_equal(HeavyCycle.State.CHASE)


func test_a_patrol_member_walks_back_to_the_nearest_point_and_resumes() -> void:
	_player(Vector2(200, 600))
	var c: EncounterCluster = _cluster([Vector2.ZERO],
		PackedVector2Array([Vector2.ZERO, Vector2(400, 0)]))
	var e: Enemy = c.members[0]
	c.aggro()
	e.global_position = Vector2(200, 950)
	_tick([e], 1, c)
	assert_bool(e.is_returning()).is_true()
	assert_vector(e.leash.home).is_equal_approx(Vector2(200, 0), Vector2(0.01, 0.01))
	_walk_home(e)
	assert_bool(e.dormant).is_true()
	assert_float(e.patrol_cursor.s).is_equal_approx(200.0, 0.01)
	_tick([e], 60, c)
	# Walking the path again, off the player's aggro range.
	assert_float(e.global_position.y).is_equal_approx(0.0, 0.01)
	assert_float(absf(e.global_position.x - 200.0)).is_equal_approx(PATROL_SPEED, 0.5)


func test_a_fully_leashed_cluster_goes_dormant_and_wakes_again() -> void:
	var p: Player = _player(Vector2(0, 0))
	var c: EncounterCluster = _cluster([Vector2(1000, 0), Vector2(1000, 60)])
	var slept: Array = _counter(c.cluster_slept)
	c.aggro()
	for e: Enemy in c.members:
		e.global_position += Vector2(0, 1000)
	_tick(c.members, 1, c)
	_walk_home(c.members[0], 2000, c)
	assert_int(slept[0]).is_equal(0)  # the other one is still on its way
	assert_bool(c.is_aggroed()).is_true()
	_walk_home(c.members[1], 2000, c)
	assert_int(slept[0]).is_equal(1)
	assert_bool(c.is_aggroed()).is_false()
	p.global_position = Vector2(1000, 150)
	c.step()
	assert_bool(c.is_aggroed()).is_true()
	for e: Enemy in c.members:
		assert_bool(e.dormant).is_false()


func test_a_member_home_in_an_awake_cluster_wakes_by_range_or_damage() -> void:
	var p: Player = _player(Vector2(0, 0))
	var c: EncounterCluster = _cluster([Vector2(1000, 0), Vector2(1000, 600)])
	var slept: Array = _counter(c.cluster_slept)
	var a: Enemy = c.members[0]
	var b: Enemy = c.members[1]
	c.aggro()
	a.global_position = Vector2(1000, -1000)
	_tick([a], 1, c)
	_walk_home(a, 2000, c)
	assert_bool(a.dormant).is_true()
	assert_bool(b.dormant).is_false()
	assert_int(slept[0]).is_equal(0)
	a.receive_hit(_hit(1.0))
	assert_bool(a.dormant).is_false()
	a.global_position = Vector2(1000, -1000)
	_tick([a], 1, c)
	_walk_home(a, 2000, c)
	assert_bool(a.dormant).is_true()
	p.global_position = Vector2(1000, 190)
	c.step()
	assert_bool(a.dormant).is_false()


func test_return_speed_follows_live_tuning() -> void:
	_player(Vector2(0, 0))
	Tuning.globals.leash_return_speed_mult = 2.0
	var c: EncounterCluster = _cluster([Vector2(1000, 0)])
	var e: Enemy = c.members[0]
	c.aggro()
	e.global_position = Vector2(1000, 1000)
	_tick([e], 1, c)
	var before: Vector2 = e.global_position
	_tick([e], 60, c)
	assert_float(before.distance_to(e.global_position)).is_equal_approx(140.0, 0.5)


func test_a_shooter_leash_drops_its_glow() -> void:
	_player(Vector2(0, 0))
	var c: EncounterCluster = _cluster([Vector2(1000, 0)], PackedVector2Array(), false,
		Vector2.ZERO, SHOOTER)
	var s: Shooter = c.members[0] as Shooter
	c.aggro()
	s.brain.state = ShooterBrain.State.GLOW
	s.brain._glow_remaining = 0.3
	s.global_position = Vector2(1000, 1000)
	_tick([s], 1, c)
	assert_bool(s.is_returning()).is_true()
	assert_bool(s.brain.is_glowing()).is_false()


# --- sleep ---

func test_an_enemy_beyond_the_sim_radius_does_not_move_or_tick() -> void:
	_player(Vector2(1700, 0))
	var e: Enemy = _enemy(Vector2.ZERO)
	e.add_bleed(1, Tuning.hero(&"vampire"), null, &"vampire")
	var hp: float = e.health.current
	_tick([e], 120)
	assert_bool(e.sleeping).is_true()
	assert_vector(e.global_position).is_equal(Vector2.ZERO)
	assert_float(e.health.current).is_equal(hp)
	assert_float(e.bleed.remaining).is_greater(0.0)


func test_an_enemy_within_the_sim_radius_processes() -> void:
	_player(Vector2(1600, 0))
	var e: Enemy = _enemy(Vector2.ZERO)
	_tick([e], 60)
	assert_bool(e.sleeping).is_false()
	assert_float(e.global_position.x).is_equal_approx(70.0, 0.5)


func test_sim_radius_follows_live_tuning() -> void:
	_player(Vector2(500, 0))
	Tuning.globals.sim_radius = 400.0
	var e: Enemy = _enemy(Vector2.ZERO)
	_tick([e], 10)
	assert_bool(e.sleeping).is_true()
	assert_vector(e.global_position).is_equal(Vector2.ZERO)


func test_a_sleeping_patrol_stands_still() -> void:
	_player(Vector2(0, 3000))
	var c: EncounterCluster = _cluster([Vector2.ZERO],
		PackedVector2Array([Vector2.ZERO, Vector2(400, 0)]))
	_tick(c.members, 60, c)
	assert_vector(c.members[0].global_position).is_equal(Vector2.ZERO)


func test_a_sleeping_cluster_wakes_normally_when_a_player_arrives() -> void:
	var p: Player = _player(Vector2(2000, 0))
	var c: EncounterCluster = _cluster([Vector2.ZERO])
	var e: Enemy = c.members[0]
	_tick([e], 30, c)
	assert_bool(e.sleeping).is_true()
	assert_bool(c.is_aggroed()).is_false()
	p.global_position = Vector2(150, 0)
	_tick([e], 1, c)
	assert_bool(c.is_aggroed()).is_true()
	assert_bool(e.sleeping).is_false()
	_tick([e], 30, c)
	assert_float(e.global_position.x).is_greater(0.0)


func test_a_slice2_cluster_in_range_behaves_as_before() -> void:
	# The same awake cluster member, once through process_tick and once
	# through the Slice 2 frame (bleed tick, then step): identical paths.
	var p: Player = _player(Vector2(400, 100))
	var first: Array[Vector2] = []
	var second: Array[Vector2] = []
	for run: int in 2:
		var c: EncounterCluster = _cluster([Vector2.ZERO, Vector2(0, 40)])
		c.aggro()
		for i: int in 90:
			for e: Enemy in c.members:
				if run == 0:
					e.process_tick(DT)
				else:
					e.tick_bleed(DT)
					e.step(DT)
		for e: Enemy in c.members:
			(first if run == 0 else second).append(e.global_position)
			assert_bool(e.is_returning()).is_false()
		remove_child(c)
	assert_array(first).is_equal(second)
	assert_object(p).is_not_null()
