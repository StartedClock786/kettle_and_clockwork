extends GdUnitTestSuite
## Slice 3 chunk 17 (plan section 2 "Linked wake", section 4.6): an
## [EncounterCluster] split into [ClusterSubGroup]s, as the gatehouse siege:
## B wakes when A has lost 50% of its members, C when B has; aggro still
## wakes any sub-group directly; one cluster (one aggro, one clear); a leash
## or a rest puts every sub-group back to dormant. Driven by hand; nothing
## waits for a real frame.

const DT: float = 1.0 / 60.0
const RIG: String = "res://scenes/player_rig.tscn"
const WALKER: String = "res://scenes/walker.tscn"
## Sub-groups 1200 px apart, three Walkers each.
const AT: Dictionary = {&"A": Vector2(0, 0), &"B": Vector2(-1200, 0), &"C": Vector2(1200, 0)}
## Far enough from every member not to wake one, near enough (sim radius) to
## let them tick.
const FAR := Vector2(0, -600)

var _player: Player


func before_test() -> void:
	_player = auto_free((load(RIG) as PackedScene).instantiate() as Player)
	add_child(_player)
	_player.set_physics_process(false)
	_player.global_position = FAR


func after_test() -> void:
	Tuning.load_all()


## The siege's shape: A, B linked to A, C linked to B.
func _siege(links: Dictionary = {&"A": &"", &"B": &"A", &"C": &"B"}) -> EncounterCluster:
	var c: EncounterCluster = auto_free(EncounterCluster.new())
	c.cluster_name = &"siege"
	for id: StringName in links:
		var g := ClusterSubGroup.new()
		g.name = String(id)
		g.wake_link = links[id]
		g.position = AT[id]
		for k: int in 3:
			var e: Enemy = (load(WALKER) as PackedScene).instantiate() as Enemy
			e.position = Vector2(k * 40 - 40, 0)
			g.add_child(e)
		c.add_child(g)
	add_child(c)
	return c


func _dormant(c: EncounterCluster, id: StringName) -> bool:
	for e: Enemy in c.sub_group_members(id):
		if not e.dormant:
			return false
	return true


func _awake(c: EncounterCluster, id: StringName) -> bool:
	for e: Enemy in c.sub_group_members(id):
		if e.dormant:
			return false
	return c.is_sub_group_awake(id)


func _kill(e: Enemy) -> void:
	e.health.damage(e.health.current)
	e.call(&"_die")


func _kill_n(c: EncounterCluster, id: StringName, n: int) -> void:
	for i: int in n:
		_kill(c.sub_group_members(id)[0])


func _hit(e: Enemy, damage: float = 1.0) -> void:
	var hb: Hitbox = auto_free(Hitbox.new())
	hb.damage = damage
	hb.source_id = &"brute"
	e.receive_hit(hb)


func _counter(sig: Signal) -> Array:
	var n: Array = [0]
	sig.connect(func(_a: Variant = null) -> void: n[0] += 1)
	return n


func _near(c: EncounterCluster, id: StringName) -> void:
	_player.global_position = c.sub_group_members(id)[0].global_position + Vector2(0, 150)
	c.step()


func test_sub_groups_make_one_cluster_with_a_wake_link() -> void:
	var c: EncounterCluster = _siege()
	assert_bool(c.has_sub_groups()).is_true()
	assert_int(c.members.size()).is_equal(9)
	assert_int(c.state.member_count).is_equal(9)
	assert_str(String(c.link.link_of(&"B"))).is_equal("A")
	assert_str(String(c.link.link_of(&"C"))).is_equal("B")
	assert_str(String(c.sub_group_of(c.members[4]))).is_equal("B")
	for id: StringName in AT:
		assert_bool(_dormant(c, id)).is_true()
	assert_bool(c.is_in_group(&"poi")).is_true()
	assert_bool((c.get_node("B") as ClusterSubGroup).is_in_group(&"poi")).is_true()


func test_aggro_range_wakes_only_that_sub_group_and_the_cluster_once() -> void:
	var c: EncounterCluster = _siege()
	var aggroed: Array = _counter(c.cluster_aggroed)
	_near(c, &"A")
	assert_bool(_awake(c, &"A")).is_true()
	assert_bool(_dormant(c, &"B")).is_true()
	assert_bool(_dormant(c, &"C")).is_true()
	assert_bool(c.is_aggroed()).is_true()
	assert_int(aggroed[0]).is_equal(1)


func test_b_wakes_when_a_has_lost_half_its_members_c_when_b_has() -> void:
	var c: EncounterCluster = _siege()
	var aggroed: Array = _counter(c.cluster_aggroed)
	_near(c, &"A")
	_kill_n(c, &"A", 1)
	assert_bool(_dormant(c, &"B")).override_failure_message("1 of 3 is not half").is_true()
	_kill_n(c, &"A", 1)
	assert_bool(_awake(c, &"B")).is_true()
	assert_bool(_dormant(c, &"C")).is_true()
	_kill_n(c, &"A", 1)  # A wiped out: C still waits for B
	assert_bool(_dormant(c, &"C")).is_true()
	_kill_n(c, &"B", 2)
	assert_bool(_awake(c, &"C")).is_true()
	assert_int(aggroed[0]).is_equal(1)


func test_aggro_still_wakes_any_sub_group_directly() -> void:
	var c: EncounterCluster = _siege()
	_near(c, &"C")
	assert_bool(_awake(c, &"C")).is_true()
	assert_bool(_dormant(c, &"A")).is_true()
	assert_bool(_dormant(c, &"B")).is_true()
	# B by walking up to it, with C already awake.
	_near(c, &"B")
	assert_bool(_awake(c, &"B")).is_true()
	assert_bool(_dormant(c, &"A")).is_true()


func test_a_hit_on_a_member_wakes_its_sub_group() -> void:
	var c: EncounterCluster = _siege()
	var aggroed: Array = _counter(c.cluster_aggroed)
	_hit(c.sub_group_members(&"B")[0])
	assert_bool(_awake(c, &"B")).is_true()
	assert_bool(_dormant(c, &"A")).is_true()
	assert_bool(_dormant(c, &"C")).is_true()
	assert_int(aggroed[0]).is_equal(1)


func test_the_siege_is_one_cluster_one_clear() -> void:
	var c: EncounterCluster = _siege()
	var cleared: Array = _counter(c.cluster_cleared)
	_near(c, &"A")
	for id: StringName in [&"A", &"B", &"C"]:
		_kill_n(c, id, 3)
	assert_bool(c.is_cleared()).is_true()
	assert_int(cleared[0]).is_equal(1)


func test_aggro_wakes_the_lead_sub_groups() -> void:
	var c: EncounterCluster = _siege()
	c.aggro()
	assert_bool(_awake(c, &"A")).is_true()
	assert_bool(_dormant(c, &"B")).is_true()
	assert_bool(c.is_aggroed()).is_true()


func test_a_full_leash_puts_every_sub_group_back_to_dormant() -> void:
	var c: EncounterCluster = _siege()
	Tuning.globals.sim_radius = 100000.0  # B walks home far from the player
	var slept: Array = _counter(c.cluster_slept)
	_near(c, &"A")
	_kill_n(c, &"A", 2)
	assert_bool(_awake(c, &"B")).is_true()
	_player.global_position = FAR
	var awake: Array[Enemy] = c.sub_group_members(&"A") + c.sub_group_members(&"B")
	for e: Enemy in awake:
		e.global_position += Vector2(0, 1000)
		assert_bool(e.check_leash()).is_true()
	for i: int in 1200:
		for e: Enemy in awake:
			e.process_tick(DT)
		c.step()
	assert_int(slept[0]).is_equal(1)
	assert_bool(c.is_aggroed()).is_false()
	assert_bool(c.link.any_awake()).is_false()
	for id: StringName in AT:
		assert_bool(_dormant(c, id)).override_failure_message(String(id)).is_true()
	# Woken again, A's earlier losses still count: B comes with it.
	_near(c, &"A")
	assert_bool(_awake(c, &"B")).is_true()
	assert_bool(_dormant(c, &"C")).is_true()


func test_a_reset_puts_every_sub_group_back_whole_and_dormant() -> void:
	var c: EncounterCluster = _siege()
	_near(c, &"A")
	_kill_n(c, &"A", 3)
	_kill_n(c, &"B", 2)
	_player.global_position = FAR
	c.reset()
	assert_int(c.members.size()).is_equal(9)
	assert_bool(c.is_aggroed()).is_false()
	for id: StringName in AT:
		assert_int(c.sub_group_members(id).size()).is_equal(3)
		assert_bool(_dormant(c, id)).is_true()
		# Respawned inside their own sub-group node, where they were placed.
		for e: Enemy in c.sub_group_members(id):
			assert_object(e.get_parent()).is_same(c.get_node(String(id)))
	assert_float(c.sub_group_members(&"B")[0].global_position.x).is_equal_approx(-1240.0, 0.01)
	assert_int(c.link.lost(&"A")).is_equal(0)
	_near(c, &"A")
	_kill_n(c, &"A", 1)
	assert_bool(_dormant(c, &"B")).is_true()


func test_clear_quietly_frees_every_sub_groups_members() -> void:
	var c: EncounterCluster = _siege()
	c.clear_quietly()
	assert_int(c.members.size()).is_equal(0)
	assert_bool(c.is_cleared()).is_true()
	c.reset()
	assert_int(c.members.size()).is_equal(9)


func test_the_fraction_follows_live_tuning() -> void:
	Tuning.globals.link_wake_fraction = 0.3
	var c: EncounterCluster = _siege()
	_near(c, &"A")
	_kill_n(c, &"A", 1)
	assert_bool(_awake(c, &"B")).is_true()


func test_a_member_home_after_a_leash_in_an_awake_sub_group_wakes_alone() -> void:
	var c: EncounterCluster = _siege()
	_near(c, &"A")
	var a: Array[Enemy] = c.sub_group_members(&"A")
	# One member leashes home while the rest of A still fights.
	a[0].global_position += Vector2(0, 1000)
	a[0].check_leash()
	for i: int in 600:
		a[0].process_tick(DT)
	assert_bool(a[0].dormant).is_true()
	assert_bool(c.is_aggroed()).is_true()
	assert_bool(c.is_sub_group_awake(&"A")).is_true()
	_player.global_position = a[0].global_position + Vector2(0, 150)
	c.step()
	assert_bool(a[0].dormant).is_false()
	assert_bool(_dormant(c, &"B")).is_true()


func test_a_plain_cluster_is_unchanged_and_a_point_of_interest() -> void:
	var c: EncounterCluster = auto_free(EncounterCluster.new())
	for k: int in 2:
		var e: Enemy = (load(WALKER) as PackedScene).instantiate() as Enemy
		e.position = Vector2(k * 400, 0)
		c.add_child(e)
	add_child(c)
	assert_bool(c.has_sub_groups()).is_false()
	assert_bool(c.is_in_group(&"poi")).is_true()
	_player.global_position = Vector2(0, 150)
	c.step()
	# Every member wakes, the far one too.
	for e: Enemy in c.members:
		assert_bool(e.dormant).is_false()
