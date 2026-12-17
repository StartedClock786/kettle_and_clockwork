extends GdUnitTestSuite
## Slice 4 chunk 10 (plan section 4.8 quest 5): [PendingState], *Death and
## Taxes*' "nobody dies" rule. Every branch: when it applies (inside, during
## the stage, not exempt), the 4.0 s slump to the tick, standing at 50% (at
## least 1 HP), a cart within its radius (the edge counts), the ledge (and
## its margin), and finishing by either.

const DT: float = 1.0 / 60.0


func test_it_applies_only_inside_during_the_stage_and_not_to_bosses() -> void:
	assert_bool(PendingState.applies(true, true, false)).is_true()
	assert_bool(PendingState.applies(false, true, false)).is_false()
	assert_bool(PendingState.applies(true, false, false)).is_false()
	assert_bool(PendingState.applies(true, true, true)).is_false()
	assert_bool(PendingState.applies(false, false, true)).is_false()


func test_a_slump_lasts_exactly_the_pending_time() -> void:
	var p := PendingState.new()
	assert_bool(p.is_pending()).is_false()
	p.start(4.0)
	assert_bool(p.is_pending()).is_true()
	# 239 ticks: still slumped; the 240th (4.0 s) stands it up.
	for i: int in 239:
		assert_bool(p.tick(DT)).override_failure_message("tick %d" % i).is_false()
	assert_bool(p.is_pending()).is_true()
	assert_bool(p.tick(DT)).is_true()
	assert_bool(p.is_pending()).is_false()
	# Standing again reports once.
	assert_bool(p.tick(DT)).is_false()


func test_a_zero_slump_still_slumps_one_tick() -> void:
	var p := PendingState.new()
	p.start(0.0)
	assert_bool(p.is_pending()).is_true()
	assert_bool(p.tick(DT)).is_true()


func test_cancel_ends_it_without_standing() -> void:
	var p := PendingState.new()
	p.start(4.0)
	p.cancel()
	assert_bool(p.is_pending()).is_false()
	assert_bool(p.tick(DT)).is_false()


func test_it_stands_with_half_its_hp_and_at_least_one() -> void:
	assert_float(PendingState.stand_hp(40.0, 0.5)).is_equal(20.0)
	assert_float(PendingState.stand_hp(420.0, 0.5)).is_equal(210.0)
	assert_float(PendingState.stand_hp(40.0, 0.0)).is_equal(1.0)
	assert_float(PendingState.stand_hp(40.0, 2.0)).is_equal(40.0)


func test_a_cart_finishes_within_its_radius() -> void:
	var carts: Array[Vector2] = [Vector2(100, 100), Vector2(500, 100)]
	assert_bool(PendingState.in_cart(Vector2(100, 100), carts, 32.0)).is_true()
	assert_bool(PendingState.in_cart(Vector2(132, 100), carts, 32.0)).is_true()
	assert_bool(PendingState.in_cart(Vector2(133, 100), carts, 32.0)).is_false()
	assert_bool(PendingState.in_cart(Vector2(500, 70), carts, 32.0)).is_true()
	assert_bool(PendingState.in_cart(Vector2(300, 100), carts, 32.0)).is_false()
	assert_bool(PendingState.in_cart(Vector2(100, 100), [] as Array[Vector2], 32.0)).is_false()


func test_the_ledge_finishes_at_its_margin() -> void:
	assert_bool(PendingState.over_ledge(Vector2(0, 1775), 1800.0, 24.0)).is_false()
	assert_bool(PendingState.over_ledge(Vector2(0, 1776), 1800.0, 24.0)).is_true()
	assert_bool(PendingState.over_ledge(Vector2(0, 1830), 1800.0, 24.0)).is_true()
	# Without a margin only the line counts; a negative one is none.
	assert_bool(PendingState.over_ledge(Vector2(0, 1799), 1800.0, 0.0)).is_false()
	assert_bool(PendingState.over_ledge(Vector2(0, 1800), 1800.0, -5.0)).is_true()


func test_finishes_by_a_cart_or_the_ledge() -> void:
	var carts: Array[Vector2] = [Vector2(100, 100)]
	assert_bool(PendingState.finishes(Vector2(110, 100), carts, 32.0, 1800.0, 24.0)).is_true()
	assert_bool(PendingState.finishes(Vector2(900, 1790), carts, 32.0, 1800.0, 24.0)).is_true()
	assert_bool(PendingState.finishes(Vector2(900, 900), carts, 32.0, 1800.0, 24.0)).is_false()
