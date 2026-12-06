extends GdUnitTestSuite
## Slice 2 chunk 0b: one press = one attack, with a 0.10 s input buffer.
## Time runs in exact 0.01 s steps against a real Cooldown, ticked after the
## trigger each step (the order Player.step uses: kit first, then the party).

const DT: float = 0.01
const BUFFER: float = 0.10


## Runs [param steps] ticks. [param held_at] maps a step index to the button
## level from that step on (the level persists until the next entry). Returns
## the step indices at which an attack started.
func _run(interval: float, steps: int, held_at: Dictionary, buffer: float = BUFFER) -> Array[int]:
	var t := AttackTrigger.new()
	var cd := Cooldown.new(interval)
	var held: bool = false
	var fired: Array[int] = []
	for i: int in steps:
		if held_at.has(i):
			held = held_at[i]
		if t.update(held, cd.remaining, buffer):
			fired.append(i)
			cd.start()
		cd.tick(DT)
	return fired


func test_holding_for_2_s_attacks_once() -> void:
	assert_array(_run(0.45, 200, {0: true})).is_equal([0])
	assert_array(_run(0.30, 200, {0: true})).is_equal([0])


func test_release_then_press_after_the_gap_attacks_again() -> void:
	assert_array(_run(0.45, 100, {0: true, 10: false, 50: true})).is_equal([0, 50])


func test_punch_press_at_0_36_s_is_buffered_to_exactly_0_45_s() -> void:
	assert_array(_run(0.45, 100, {0: true, 1: false, 36: true, 37: false})).is_equal([0, 45])


func test_punch_press_at_0_30_s_is_ignored() -> void:
	assert_array(_run(0.45, 100, {0: true, 1: false, 30: true, 31: false})).is_equal([0])


func test_shot_press_at_0_21_s_is_buffered_to_0_30_s() -> void:
	assert_array(_run(0.30, 100, {0: true, 1: false, 21: true, 22: false})).is_equal([0, 30])


func test_shot_press_at_0_15_s_is_ignored() -> void:
	assert_array(_run(0.30, 100, {0: true, 1: false, 15: true, 16: false})).is_equal([0])


func test_buffer_edge_is_inclusive() -> void:
	# 0.35 s into a 0.45 s gap leaves exactly 0.10 s.
	assert_array(_run(0.45, 100, {0: true, 1: false, 35: true, 36: false})).is_equal([0, 45])
	assert_array(_run(0.45, 100, {0: true, 1: false, 34: true, 35: false})).is_equal([0])


func test_a_buffered_press_fires_even_if_still_held() -> void:
	assert_array(_run(0.45, 100, {0: true, 1: false, 40: true})).is_equal([0, 45])


func test_mashing_is_not_faster_than_the_interval() -> void:
	var held: Dictionary = {}
	for i: int in 100:
		held[i] = i % 2 == 0
	assert_array(_run(0.45, 100, held)).is_equal([0, 45, 90])


func test_zero_buffer_needs_a_press_after_the_gap() -> void:
	assert_array(_run(0.45, 100, {0: true, 1: false, 44: true, 45: false}, 0.0)).is_equal([0])
	assert_array(_run(0.45, 100, {0: true, 1: false, 45: true, 46: false}, 0.0)).is_equal([0, 45])


func test_clear_drops_a_buffered_press() -> void:
	var t := AttackTrigger.new()
	assert_bool(t.update(true, 0.05, BUFFER)).is_false()
	assert_bool(t.is_buffered()).is_true()
	t.clear()
	assert_bool(t.is_buffered()).is_false()
	assert_bool(t.update(false, 0.0, BUFFER)).is_false()


func test_clear_needs_a_release_before_the_next_press() -> void:
	var t := AttackTrigger.new()
	t.clear()
	assert_bool(t.update(true, 0.0, BUFFER)).is_false()  # still held from before
	assert_bool(t.update(false, 0.0, BUFFER)).is_false()
	assert_bool(t.update(true, 0.0, BUFFER)).is_true()


func test_cannot_fire_ignores_the_press() -> void:
	var t := AttackTrigger.new()
	assert_bool(t.update(true, 0.0, BUFFER, false)).is_false()
	assert_bool(t.update(true, 0.0, BUFFER, true)).is_false()  # held, not a new press
	assert_bool(t.update(false, 0.0, BUFFER)).is_false()
	assert_bool(t.update(true, 0.0, BUFFER)).is_true()


func test_buffered_press_coming_due_while_blocked_is_dropped() -> void:
	var t := AttackTrigger.new()
	t.update(true, 0.05, BUFFER)
	assert_bool(t.update(false, 0.0, BUFFER, false)).is_false()
	assert_bool(t.is_buffered()).is_false()
	assert_bool(t.update(false, 0.0, BUFFER)).is_false()
