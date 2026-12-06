extends GdUnitTestSuite
## Chunk 6: one shot's ricochet chain: bounce count, decaying damage, and no
## enemy hit twice.

const BASE: float = 10.0


func _line(count: int) -> Array[TargetInfo]:
	# Enemies 100 px apart going down, ids 1..count. From each one the next
	# unhit enemy is always the one just below.
	var out: Array[TargetInfo] = []
	for i: int in count:
		out.append(TargetInfo.new(i + 1, Vector2(0, 100 * i)))
	return out


## Runs a chain over [param targets] starting on id 1; returns the raw damage
## of every hit (the first hit plus each bounce).
func _run(chain: RicochetChain, targets: Array[TargetInfo]) -> Array[float]:
	var dealt: Array[float] = []
	var current: TargetInfo = targets[0]
	dealt.append(chain.record_hit(current.id))
	while true:
		var next: TargetInfo = chain.next_target(current.position, targets, 140.0)
		if next == null:
			break
		dealt.append(chain.record_hit(next.id))
		current = next
	return dealt


@warning_ignore("unused_parameter")
func test_max_bounces_gives_that_many_bounces_with_decaying_damage(
		max_bounces: int, expected: Array, test_parameters := [
			[1, [1.0, 0.8]],
			[2, [1.0, 0.8, 0.64]],
			[3, [1.0, 0.8, 0.64, 0.512]],
		]) -> void:
	var chain := RicochetChain.new(BASE, max_bounces, 0.8)
	var dealt: Array[float] = _run(chain, _line(6))
	assert_int(chain.bounces).is_equal(max_bounces)
	assert_int(dealt.size()).is_equal(expected.size())
	for i: int in expected.size():
		assert_float(dealt[i]).is_equal_approx(BASE * float(expected[i]), 0.0001)


func test_default_tuning_is_one_bounce() -> void:
	assert_int(Tuning.globals.max_bounces).is_equal(1)
	assert_float(Tuning.globals.bounce_damage_mult).is_equal(0.8)
	assert_float(Tuning.globals.bounce_range).is_equal(140.0)


func test_zero_bounces_never_bounces() -> void:
	var chain := RicochetChain.new(BASE, 0, 0.8)
	assert_array(_run(chain, _line(3))).has_size(1)


func test_nothing_hit_yet_cannot_bounce() -> void:
	var chain := RicochetChain.new(BASE, 3, 0.8)
	assert_bool(chain.can_bounce()).is_false()
	assert_object(chain.next_target(Vector2.ZERO, _line(3), 140.0)).is_null()
	assert_float(chain.next_damage()).is_equal(BASE)


func test_never_hits_the_same_enemy_twice() -> void:
	# Only two enemies in range of each other, plenty of bounces: A, B, stop.
	var chain := RicochetChain.new(BASE, 3, 0.8)
	var dealt: Array[float] = _run(chain, _line(2))
	assert_array(dealt).has_size(2)
	assert_array(chain.hit_ids).is_equal([1, 2])
	assert_int(chain.bounces).is_equal(1)


func test_no_bounce_when_the_next_enemy_is_out_of_range() -> void:
	var targets: Array[TargetInfo] = [TargetInfo.new(1, Vector2.ZERO), TargetInfo.new(2, Vector2(0, 141))]
	var chain := RicochetChain.new(BASE, 3, 0.8)
	assert_array(_run(chain, targets)).has_size(1)


func test_bounce_goes_to_the_nearest_other_enemy() -> void:
	var targets: Array[TargetInfo] = [
		TargetInfo.new(1, Vector2.ZERO),
		TargetInfo.new(2, Vector2(0, 120)),
		TargetInfo.new(3, Vector2(-90, 0)),
	]
	var chain := RicochetChain.new(BASE, 1, 0.8)
	chain.record_hit(1)
	assert_int(chain.next_target(Vector2.ZERO, targets, 140.0).id).is_equal(3)


func test_damage_mult_comes_from_the_chain() -> void:
	var chain := RicochetChain.new(BASE, 2, 0.5)
	assert_array(_run(chain, _line(3))).is_equal([10.0, 5.0, 2.5])


func test_skips_dead_and_untargetable() -> void:
	var targets: Array[TargetInfo] = [
		TargetInfo.new(1, Vector2.ZERO),
		TargetInfo.new(2, Vector2(0, 20), false, true),
		TargetInfo.new(3, Vector2(0, 30), true, false),
		TargetInfo.new(4, Vector2(0, 100)),
	]
	var chain := RicochetChain.new(BASE, 1, 0.8)
	chain.record_hit(1)
	assert_int(chain.next_target(Vector2.ZERO, targets, 140.0).id).is_equal(4)
