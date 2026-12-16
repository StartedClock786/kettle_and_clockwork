extends GdUnitTestSuite
## Slice 4 chunk 7 (plan section 4.8 quest 2): *Pending Deceased*'s
## [StampChain]. The requirement table as the plan gives it; every valid
## order fills the card (and only those: all 720 orders checked against the
## table); every too-early window at every reachable card rejects, blanks
## the card and takes the next ticket, once per rejection; a box already on
## the card changes nothing.

const R := StampChain.Result
## The plan's table: window -> needs.
const TABLE: Dictionary = {3: [], 4: [3], 6: [3], 2: [6, 4], 5: [4], 1: [2, 5]}


static func _permutations(items: Array) -> Array:
	if items.size() <= 1:
		return [items.duplicate()]
	var out: Array = []
	for i: int in items.size():
		var rest: Array = items.duplicate()
		var first: Variant = rest.pop_at(i)
		for p: Array in _permutations(rest):
			out.append([first] + p)
	return out


## True when every window comes after the windows the table says it needs.
static func _respects_table(order: Array) -> bool:
	for w: Variant in order:
		for n: int in TABLE[int(w)]:
			if order.find(n) > order.find(w):
				return false
	return true


## Every card a player can hold: each window on it has its needs on it.
static func _reachable_cards() -> Array[int]:
	var out: Array[int] = []
	for mask: int in 64:
		var card: int = mask << 1
		var ok: bool = true
		for w: int in TABLE:
			if card & (1 << w) == 0:
				continue
			for n: int in TABLE[w]:
				if card & (1 << n) == 0:
					ok = false
		if ok:
			out.append(card)
	return out


func test_the_table_is_the_plans() -> void:
	for w: int in TABLE:
		var needs: Array = StampChain.NEEDS[w]
		var want: Array = TABLE[w]
		needs = needs.duplicate()
		needs.sort()
		want = want.duplicate()
		want.sort()
		assert_array(needs).override_failure_message("window %d" % w).is_equal(want)
	assert_array(StampChain.WINDOWS).is_equal([1, 2, 3, 4, 5, 6])
	assert_int(StampChain.FIRST_TICKET).is_equal(9812)
	assert_str(StampChain.STAMP_NAMES[3]).is_equal("Proof of Existence")
	assert_str(StampChain.STAMP_NAMES[1]).is_equal("Final Processing")


func test_every_valid_order_fills_the_card_and_no_other_order_does() -> void:
	var valid: int = 0
	for order: Array in _permutations([1, 2, 3, 4, 5, 6]):
		var want: bool = _respects_table(order)
		assert_bool(StampChain.is_valid_order(order)).override_failure_message(str(order)).is_equal(want)
		if want:
			valid += 1
			var c := StampChain.new()
			for w: Variant in order:
				assert_int(c.hand_in(int(w))).is_equal(R.STAMPED)
			assert_bool(c.is_complete()).is_true()
			assert_int(c.count()).is_equal(6)
			assert_int(c.ticket).is_equal(StampChain.FIRST_TICKET)
			assert_int(c.rejections).is_equal(0)
	assert_int(valid).is_equal(5)
	assert_int(StampChain.valid_orders().size()).is_equal(5)
	assert_bool(StampChain.valid_orders().has([3, 4, 6, 2, 5, 1])).is_true()
	for order: Array in StampChain.valid_orders():
		assert_bool(_respects_table(order)).is_true()


func test_every_too_early_window_rejects_blanks_the_card_and_takes_a_ticket() -> void:
	var checked: int = 0
	for card: int in _reachable_cards():
		for w: int in TABLE:
			var c := StampChain.new(card, 9900)
			if c.has(w) or c.can_stamp(w):
				continue
			assert_int(c.hand_in(w)).override_failure_message("card %d window %d" % [card, w]) \
				.is_equal(R.REJECTED)
			assert_int(c.card).is_equal(0)
			assert_int(c.count()).is_equal(0)
			assert_int(c.ticket).is_equal(9901)
			assert_int(c.rejections).is_equal(1)
			checked += 1
	assert_int(checked).is_greater(10)


func test_a_window_whose_needs_are_on_the_card_stamps_at_every_reachable_card() -> void:
	for card: int in _reachable_cards():
		for w: int in TABLE:
			var c := StampChain.new(card)
			if c.has(w) or not c.can_stamp(w):
				continue
			assert_int(c.hand_in(w)).is_equal(R.STAMPED)
			assert_int(c.card).is_equal(card | (1 << w))
			assert_int(c.ticket).is_equal(StampChain.FIRST_TICKET)


func test_the_ticket_goes_up_once_per_rejection_and_never_otherwise() -> void:
	var c := StampChain.new()
	assert_int(c.hand_in(1)).is_equal(R.REJECTED)
	assert_int(c.ticket).is_equal(9813)
	assert_int(c.hand_in(3)).is_equal(R.STAMPED)
	assert_int(c.hand_in(3)).is_equal(R.ALREADY)
	assert_int(c.hand_in(4)).is_equal(R.STAMPED)
	assert_int(c.ticket).is_equal(9813)
	assert_int(c.hand_in(2)).is_equal(R.REJECTED)
	assert_int(c.ticket).is_equal(9814)
	assert_int(c.rejections).is_equal(2)
	assert_int(c.card).is_equal(0)
	for w: int in [3, 4, 6, 2, 5, 1]:
		assert_int(c.hand_in(w)).is_equal(R.STAMPED)
	assert_bool(c.is_complete()).is_true()
	assert_int(c.ticket).is_equal(9814)


func test_a_box_already_on_the_card_and_an_unknown_window_change_nothing() -> void:
	var c := StampChain.new(StampChain.bit(3) | StampChain.bit(4))
	for w: int in [3, 4]:
		assert_int(c.hand_in(w)).is_equal(R.ALREADY)
	for w: int in [0, 7, -1]:
		assert_int(c.hand_in(w)).is_equal(R.UNKNOWN)
		assert_bool(c.can_stamp(w)).is_false()
	assert_int(c.card).is_equal(StampChain.bit(3) | StampChain.bit(4))
	assert_int(c.ticket).is_equal(StampChain.FIRST_TICKET)
	assert_array(c.stamped_windows()).is_equal([3, 4])


func test_a_saved_card_and_ticket_are_cleaned_on_the_way_in() -> void:
	var c := StampChain.new(0xFFFF, 5)
	assert_int(c.card).is_equal(StampChain.FULL_CARD)
	assert_int(c.ticket).is_equal(StampChain.FIRST_TICKET)
	assert_bool(StampChain.new().has(0)).is_false()


func test_ticket_numbers_read_with_thousands_commas() -> void:
	assert_str(StampChain.format_number(9812)).is_equal("9,812")
	assert_str(StampChain.format_number(1)).is_equal("1")
	assert_str(StampChain.format_number(123456)).is_equal("123,456")
	assert_str(StampChain.format_number(1000000)).is_equal("1,000,000")
	assert_str(StampChain.format_number(-9812)).is_equal("-9,812")
