extends GdUnitTestSuite
## Slice 3 chunk 17: the pure [WakeLink] (plan section 2 "Linked wake",
## section 4.6). The siege's shape: A (3), B linked to A (3), C linked to B (3).

const HALF: float = 0.5


func _siege() -> WakeLink:
	var w := WakeLink.new()
	w.add_group(&"A", 3)
	w.add_group(&"B", 3, &"A")
	w.add_group(&"C", 3, &"B")
	return w


func test_everything_starts_dormant_and_a_lead_group_has_no_link() -> void:
	var w: WakeLink = _siege()
	assert_bool(w.any_awake()).is_false()
	assert_str(String(w.link_of(&"A"))).is_equal("")
	assert_str(String(w.link_of(&"B"))).is_equal("A")
	assert_array(w.lead_ids()).is_equal([&"A"])
	assert_int(w.count(&"C")).is_equal(3)


func test_waking_a_wakes_only_a() -> void:
	var w: WakeLink = _siege()
	assert_array(w.wake(&"A", HALF)).is_equal([&"A"])
	assert_array(w.awake_ids()).is_equal([&"A"])


func test_b_wakes_when_a_has_lost_half_its_members() -> void:
	var w: WakeLink = _siege()
	w.wake(&"A", HALF)
	# 1 of 3 is a third: not yet.
	assert_array(w.on_member_died(&"A", HALF)).is_empty()
	assert_bool(w.is_awake(&"B")).is_false()
	# 2 of 3 is past half.
	assert_array(w.on_member_died(&"A", HALF)).is_equal([&"B"])
	assert_bool(w.is_awake(&"C")).is_false()


func test_c_wakes_when_b_has_lost_half_not_when_a_has() -> void:
	var w: WakeLink = _siege()
	w.wake(&"A", HALF)
	for i: int in 3:
		w.on_member_died(&"A", HALF)
	assert_bool(w.is_awake(&"C")).is_false()
	w.on_member_died(&"B", HALF)
	assert_array(w.on_member_died(&"B", HALF)).is_equal([&"C"])


func test_exactly_half_counts() -> void:
	var w := WakeLink.new()
	w.add_group(&"A", 4)
	w.add_group(&"B", 2, &"A")
	w.wake(&"A", HALF)
	w.on_member_died(&"A", HALF)
	assert_bool(w.is_awake(&"B")).is_false()
	w.on_member_died(&"A", HALF)
	assert_bool(w.is_awake(&"B")).is_true()


func test_aggro_wakes_any_sub_group_directly() -> void:
	var w: WakeLink = _siege()
	assert_array(w.wake(&"C", HALF)).is_equal([&"C"])
	assert_bool(w.is_awake(&"A")).is_false()
	assert_bool(w.is_awake(&"B")).is_false()
	# Waking it again wakes nothing new.
	assert_array(w.wake(&"C", HALF)).is_empty()


func test_no_link_wakes_while_the_whole_cluster_is_dormant() -> void:
	var w: WakeLink = _siege()
	w.on_member_died(&"A", HALF)
	w.on_member_died(&"A", HALF)
	assert_bool(w.any_awake()).is_false()
	# The losses are kept: the moment anything wakes, B follows.
	assert_array(w.wake(&"A", HALF)).is_equal([&"A", &"B"])


func test_a_chain_wakes_in_one_go() -> void:
	var w: WakeLink = _siege()
	for i: int in 2:
		w.on_member_died(&"A", HALF)
		w.on_member_died(&"B", HALF)
	assert_array(w.wake(&"A", HALF)).is_equal([&"A", &"B", &"C"])


func test_sleep_puts_every_sub_group_back_to_dormant_and_keeps_losses() -> void:
	var w: WakeLink = _siege()
	w.wake(&"A", HALF)
	w.on_member_died(&"A", HALF)
	w.on_member_died(&"A", HALF)
	assert_bool(w.is_awake(&"B")).is_true()
	w.sleep()
	assert_bool(w.any_awake()).is_false()
	assert_int(w.lost(&"A")).is_equal(2)


func test_reset_forgets_losses() -> void:
	var w: WakeLink = _siege()
	w.wake(&"A", HALF)
	w.on_member_died(&"A", HALF)
	w.on_member_died(&"A", HALF)
	w.reset()
	assert_bool(w.any_awake()).is_false()
	assert_int(w.lost(&"A")).is_equal(0)
	assert_array(w.wake(&"A", HALF)).is_equal([&"A"])


func test_the_fraction_is_whatever_is_passed() -> void:
	var w: WakeLink = _siege()
	w.wake(&"A", 0.3)
	assert_array(w.on_member_died(&"A", 0.3)).is_equal([&"B"])
	var z: WakeLink = _siege()
	z.wake(&"A", 1.0)
	z.on_member_died(&"A", 1.0)
	z.on_member_died(&"A", 1.0)
	assert_bool(z.is_awake(&"B")).is_false()
	assert_array(z.on_member_died(&"A", 1.0)).is_equal([&"B"])


func test_bad_links_are_ignored() -> void:
	var w := WakeLink.new()
	w.add_group(&"A", 2, &"A")
	w.add_group(&"B", 2, &"nobody")
	assert_str(String(w.link_of(&"A"))).is_equal("")
	assert_str(String(w.link_of(&"B"))).is_equal("")
	assert_array(w.lead_ids()).is_equal([&"A", &"B"])
	assert_array(w.on_member_died(&"zzz", HALF)).is_empty()
	assert_array(w.wake(&"zzz", HALF)).is_empty()


func test_losses_never_exceed_the_count() -> void:
	var w := WakeLink.new()
	w.add_group(&"A", 1)
	w.on_member_died(&"A", HALF)
	w.on_member_died(&"A", HALF)
	assert_int(w.lost(&"A")).is_equal(1)
