extends GdUnitTestSuite
## Slice 4 chunk 16 (plan section 4.8 quest 11, chunk 16 tests): Ambrose's
## [PebbleShow]. In every order of the four pebbles he refuses the first
## three shown and then accepts the first one shown, whichever is held out
## at the fourth; a pebble shown twice changes nothing; nothing is shown
## after he has accepted; the next pebble to show is the lowest held and
## unseen.

const R := PebbleShow.Result


## Every order of [0, 1, 2, 3].
func _orders() -> Array:
	var out: Array = []
	for a: int in 4:
		for b: int in 4:
			for c: int in 4:
				for d: int in 4:
					var o: Array = [a, b, c, d]
					var seen: Dictionary = {}
					for x: int in o:
						seen[x] = true
					if seen.size() == 4:
						out.append(o)
	return out


func test_there_are_four_pebbles_and_three_refusals() -> void:
	assert_int(PebbleShow.COUNT).is_equal(4)
	assert_int(PebbleShow.REFUSALS).is_equal(3)


func test_in_every_order_he_refuses_three_then_accepts_the_first_shown() -> void:
	var orders: Array = _orders()
	assert_int(orders.size()).is_equal(24)
	for o: Array in orders:
		var s := PebbleShow.new()
		for i: int in 3:
			assert_int(s.show(o[i])).is_equal(R.REFUSED)
			assert_int(s.shown()).is_equal(i + 1)
			assert_bool(s.is_accepted()).is_false()
			assert_int(s.accepted()).is_equal(-1)
			assert_int(s.first).is_equal(o[0])
		assert_int(s.show(o[3])).is_equal(R.ACCEPTED)
		assert_bool(s.is_accepted()).is_true()
		assert_int(s.accepted()).is_equal(o[0])
		assert_int(s.mask).is_equal(15)


func test_a_pebble_shown_twice_changes_nothing() -> void:
	var s := PebbleShow.new()
	assert_int(s.show(2)).is_equal(R.REFUSED)
	assert_int(s.show(2)).is_equal(R.ALREADY)
	assert_int(s.shown()).is_equal(1)
	assert_int(s.first).is_equal(2)
	s.show(0)
	assert_int(s.show(0)).is_equal(R.ALREADY)
	assert_int(s.first).is_equal(2)


func test_no_such_pebble_or_after_he_accepted_is_nothing() -> void:
	var s := PebbleShow.new()
	assert_int(s.show(-1)).is_equal(R.NONE)
	assert_int(s.show(4)).is_equal(R.NONE)
	assert_int(s.shown()).is_equal(0)
	for i: int in 4:
		s.show(i)
	assert_int(s.show(0)).is_equal(R.NONE)
	assert_int(s.show(3)).is_equal(R.NONE)
	assert_int(s.accepted()).is_equal(0)


func test_the_next_pebble_is_the_lowest_held_and_unseen() -> void:
	var s := PebbleShow.new()
	assert_int(s.next_to_show([false, false, false, false])).is_equal(-1)
	assert_int(s.next_to_show([false, true, false, true])).is_equal(1)
	s.show(1)
	assert_int(s.next_to_show([false, true, false, true])).is_equal(3)
	s.show(3)
	assert_int(s.next_to_show([false, true, false, true])).is_equal(-1)
	assert_int(s.next_to_show([true, true, true, true])).is_equal(0)


func test_it_rebuilds_from_the_saved_numbers() -> void:
	var s := PebbleShow.new()
	s.show(3)
	s.show(1)
	var again := PebbleShow.new(s.mask, s.first)
	assert_int(again.shown()).is_equal(2)
	assert_int(again.first).is_equal(3)
	assert_int(again.show(0)).is_equal(R.REFUSED)
	assert_int(again.show(2)).is_equal(R.ACCEPTED)
	assert_int(again.accepted()).is_equal(3)


func test_bad_saved_numbers_are_cleaned() -> void:
	# Bits past the four pebbles are dropped; a first pebble that was never
	# shown is no first pebble.
	var s := PebbleShow.new(0xF0 | 0b0010, 2)
	assert_int(s.mask).is_equal(2)
	assert_int(s.first).is_equal(-1)
	var t := PebbleShow.new(0b0100, 2)
	assert_int(t.first).is_equal(2)
