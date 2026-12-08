extends GdUnitTestSuite
## Slice 3 chunk 1, plan section 4.1: RosterState, the recruited heroes and
## the party picked from them on the Campfire Party page.

const ALL: Array[StringName] = [&"brute", &"gunslinger", &"vampire"]
const STARTERS: Array[StringName] = [&"brute", &"gunslinger"]


func _roster(party: Array[StringName] = STARTERS) -> RosterState:
	return RosterState.new(ALL, party)


func _ids(a: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	for id: Variant in a:
		out.append(StringName(id))
	return out


# --- setup ---

func test_defaults_are_the_starters_in_order() -> void:
	var r := RosterState.new()
	assert_array(r.recruited).is_equal(STARTERS)
	assert_array(r.party).is_equal(STARTERS)
	assert_str(String(r.leader())).is_equal("brute")


func test_party_is_cleaned_like_a_save() -> void:
	var r := RosterState.new(STARTERS, _ids(["vampire", "gunslinger", "gunslinger", "brute"]))
	assert_array(r.party).is_equal(_ids(["gunslinger", "brute"]))


func test_an_empty_party_takes_the_first_recruited_heroes() -> void:
	var r := RosterState.new(ALL, _ids([]))
	assert_array(r.party).is_equal(STARTERS)


func test_a_party_of_one_is_kept() -> void:
	var r := RosterState.new(ALL, _ids(["vampire"]))
	assert_array(r.party).is_equal(_ids(["vampire"]))


func test_recruit_adds_once() -> void:
	var r := RosterState.new()
	assert_bool(r.recruit(&"vampire")).is_true()
	assert_bool(r.recruit(&"vampire")).is_false()
	assert_array(r.recruited).is_equal(ALL)
	assert_array(r.party).is_equal(STARTERS)


func test_duplicate_state_is_independent() -> void:
	var r := _roster()
	var copy: RosterState = r.duplicate_state()
	copy.press(&"gunslinger")
	assert_array(r.party).is_equal(STARTERS)


# --- any 2 of 3, in any order ---

func test_every_pair_of_three_in_either_order_can_be_built() -> void:
	for first: StringName in ALL:
		for second: StringName in ALL:
			if first == second:
				continue
			var r := _roster()
			# Empty the party: the front hero leaves on each press.
			while not r.party.is_empty():
				assert_int(r.press(r.party[0])).is_equal(RosterState.Press.REMOVED)
			assert_int(r.press(first)).is_equal(RosterState.Press.ADDED)
			assert_int(r.press(second)).is_equal(RosterState.Press.ADDED)
			assert_array(r.party).is_equal(_ids([first, second]))
			assert_str(String(r.leader())).is_equal(String(first))
			assert_bool(r.can_confirm()).is_true()


func test_a_third_hero_is_refused_while_the_party_is_full() -> void:
	var r := _roster()
	assert_int(r.press(&"vampire")).is_equal(RosterState.Press.REFUSED)
	assert_array(r.party).is_equal(STARTERS)


func test_pressing_the_second_hero_moves_it_to_the_front() -> void:
	var r := _roster()
	assert_int(r.press(&"gunslinger")).is_equal(RosterState.Press.MOVED_TO_FRONT)
	assert_array(r.party).is_equal(_ids(["gunslinger", "brute"]))


func test_pressing_the_front_hero_takes_it_out() -> void:
	var r := _roster()
	assert_int(r.press(&"brute")).is_equal(RosterState.Press.REMOVED)
	assert_array(r.party).is_equal(_ids(["gunslinger"]))
	assert_int(r.press(&"vampire")).is_equal(RosterState.Press.ADDED)
	assert_array(r.party).is_equal(_ids(["gunslinger", "vampire"]))


func test_vampire_and_brute_from_the_default_party() -> void:
	var r := _roster()
	r.press(&"gunslinger")  # to the front
	r.press(&"gunslinger")  # out
	r.press(&"vampire")  # in, second
	r.press(&"vampire")  # to the front
	assert_array(r.party).is_equal(_ids(["vampire", "brute"]))


func test_with_two_recruited_the_page_only_swaps_order() -> void:
	var r := RosterState.new()
	assert_bool(r.order_only()).is_true()
	assert_int(r.press(&"brute")).is_equal(RosterState.Press.REFUSED)
	assert_array(r.party).is_equal(STARTERS)
	assert_int(r.press(&"gunslinger")).is_equal(RosterState.Press.MOVED_TO_FRONT)
	assert_array(r.party).is_equal(_ids(["gunslinger", "brute"]))
	assert_bool(_roster().order_only()).is_false()


func test_a_hero_not_recruited_is_refused() -> void:
	var r := RosterState.new()
	assert_int(r.press(&"vampire")).is_equal(RosterState.Press.REFUSED)
	assert_array(r.party).is_equal(STARTERS)


# --- at least one living hero ---

func test_an_empty_party_cannot_confirm() -> void:
	var r := _roster()
	r.press(&"brute")
	r.press(&"gunslinger")
	assert_array(r.party).is_empty()
	assert_bool(r.can_confirm()).is_false()
	assert_str(String(r.leader())).is_equal("")


func test_a_party_of_only_downed_heroes_cannot_confirm() -> void:
	var r := _roster()
	assert_bool(r.can_confirm(_ids(["brute", "gunslinger"]))).is_false()
	assert_bool(r.can_confirm(_ids(["brute"]))).is_true()
	assert_bool(r.can_confirm(_ids(["vampire", "brute", "gunslinger"]))).is_false()


func test_a_party_of_one_living_hero_can_confirm() -> void:
	var r := _roster()
	r.press(&"brute")
	assert_array(r.party).is_equal(_ids(["gunslinger"]))
	assert_bool(r.can_confirm(_ids(["brute"]))).is_true()
	assert_bool(r.can_confirm(_ids(["gunslinger"]))).is_false()
