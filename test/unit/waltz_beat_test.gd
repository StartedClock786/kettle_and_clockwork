extends GdUnitTestSuite
## Slice 4 chunk 14 (plan section 4.5, section 3 rule 6): [WaltzBeat], the
## pure rule of *The Skeleton in the Closet*'s Dance stand-in. A beat every
## 0.75 s, the first a whole beat after the start; a press within 0.15 s of
## the next beat is a hit (to the tick at 1/60 s, both edges); any other
## press is a miss and uses nothing up; a beat let pass is a miss; 8 hits
## end it, with no limit on misses.

const DT: float = 1.0 / 60.0


func _ticks(w: WaltzBeat, n: int) -> int:
	var missed: int = 0
	for i: int in n:
		missed += w.tick(DT)
	return missed


func test_the_defaults_are_the_plans() -> void:
	var t: QuestMinigameTuning = load("res://src/data/quest_minigame_tuning.tres") as QuestMinigameTuning
	assert_float(t.waltz_beat).is_equal(0.75)
	assert_float(t.waltz_window).is_equal(0.15)
	assert_int(t.waltz_hits).is_equal(8)
	var w := WaltzBeat.new(t.waltz_beat, t.waltz_window, t.waltz_hits)
	assert_float(w.beat_time(0)).is_equal(0.75)
	assert_float(w.beat_time(7)).is_equal(6.0)
	assert_int(w.target).is_equal(8)


func test_a_press_on_each_beat_is_a_hit_and_the_eighth_ends_it() -> void:
	var w := WaltzBeat.new()
	for k: int in 8:
		assert_int(_ticks(w, 45)).is_equal(0)
		var got: WaltzBeat.Press = w.press()
		assert_int(got).is_equal(WaltzBeat.Press.DONE if k == 7 else WaltzBeat.Press.HIT)
	assert_int(w.hits).is_equal(8)
	assert_int(w.misses).is_equal(0)
	assert_bool(w.is_done()).is_true()
	assert_int(w.press()).is_equal(WaltzBeat.Press.OVER)
	assert_int(w.tick(5.0)).is_equal(0)


func test_the_window_edges_to_the_tick() -> void:
	# 0.75 s is tick 45; 0.15 s is 9 ticks either side.
	for ticks: int in [36, 45, 54]:
		var w := WaltzBeat.new()
		_ticks(w, ticks)
		assert_int(w.press()).override_failure_message("tick %d" % ticks).is_equal(WaltzBeat.Press.HIT)
	var early := WaltzBeat.new()
	_ticks(early, 35)
	assert_int(early.press()).is_equal(WaltzBeat.Press.MISS)
	var late := WaltzBeat.new()
	assert_int(_ticks(late, 55)).is_equal(1)


func test_an_off_beat_press_is_a_miss_and_uses_no_beat_up() -> void:
	var w := WaltzBeat.new()
	_ticks(w, 20)
	assert_int(w.press()).is_equal(WaltzBeat.Press.MISS)
	assert_int(w.misses).is_equal(1)
	assert_int(w.next_beat).is_equal(0)
	_ticks(w, 25)
	assert_int(w.press()).is_equal(WaltzBeat.Press.HIT)
	assert_int(w.hits).is_equal(1)


func test_a_second_press_on_the_same_beat_is_a_miss() -> void:
	var w := WaltzBeat.new()
	_ticks(w, 45)
	assert_int(w.press()).is_equal(WaltzBeat.Press.HIT)
	assert_int(w.press()).is_equal(WaltzBeat.Press.MISS)
	assert_int(w.hits).is_equal(1)
	assert_int(w.misses).is_equal(1)


func test_beats_let_pass_are_misses_one_each() -> void:
	var w := WaltzBeat.new()
	assert_int(w.tick(0.75 * 3 + 0.2)).is_equal(3)
	assert_int(w.misses).is_equal(3)
	assert_int(w.next_beat).is_equal(3)
	# The next beat (the fourth, at 3.0 s) still counts.
	_ticks(w, 33)
	assert_int(w.press()).is_equal(WaltzBeat.Press.HIT)


func test_there_is_no_limit_on_misses() -> void:
	var w := WaltzBeat.new()
	w.tick(60.0)
	for i: int in 30:
		w.press()
	assert_int(w.misses).is_greater(100)
	assert_bool(w.is_done()).is_false()
	# Still danceable.
	_ticks(w, 45)
	var hit: bool = false
	for i: int in 45:
		if w.in_window():
			hit = w.press() == WaltzBeat.Press.HIT
			break
		w.tick(DT)
	assert_bool(hit).is_true()


func test_the_window_is_kept_under_half_a_beat() -> void:
	var w := WaltzBeat.new(0.5, 0.4, 2)
	assert_float(w.window).is_less(0.25)
	assert_int(WaltzBeat.new(0.75, 0.15, 0).target).is_equal(1)


func test_progress_runs_from_beat_to_beat() -> void:
	var w := WaltzBeat.new()
	assert_float(w.progress()).is_equal(0.0)
	w.tick(0.375)
	assert_float(w.progress()).is_equal_approx(0.5, 0.0001)
	w.tick(0.375)
	w.press()
	assert_float(w.progress()).is_equal_approx(0.0, 0.0001)
