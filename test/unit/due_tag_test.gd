extends GdUnitTestSuite
## Slice 4 chunk 10 (plan section 4.9): AME-1's [DueTag], every handover
## rule. A stamp on a hero; a quick-swap leaves it on the benched hero and
## re-files for 2.0 s (to the tick), then the new active hero is stamped; a
## dash through a guard moves it to the guard (also mid re-file, never for
## another player); a reap of the tagged guard spends it and files for
## 3.0 s with x1.5 damage; a tagged guard dying otherwise just drops it;
## nobody can be stamped while it files; reset.

const DT: float = 1.0 / 60.0
const E := DueTag.Event
const GUARD: int = 101
const OTHER_GUARD: int = 202

var _tag: DueTag


func before_test() -> void:
	_tag = DueTag.new(2.0, 3.0)


func test_it_starts_unheld_and_wants_a_stamp() -> void:
	assert_bool(_tag.is_held()).is_false()
	assert_bool(_tag.needs_stamp()).is_true()
	assert_str(_tag.describe()).is_equal("nobody")


func test_a_stamp_puts_it_on_that_players_hero() -> void:
	assert_bool(_tag.stamp(1, &"brute")).is_true()
	assert_bool(_tag.is_on_hero(1, &"brute")).is_true()
	assert_bool(_tag.is_on_hero(2, &"brute")).is_false()
	assert_bool(_tag.needs_stamp()).is_false()
	assert_str(_tag.describe()).is_equal("P1 brute")
	assert_bool(_tag.stamp(1, &"")).is_false()


func test_the_holders_own_active_hero_changes_nothing() -> void:
	_tag.stamp(1, &"brute")
	assert_bool(_tag.notice_active(1, &"brute")).is_false()
	assert_bool(_tag.is_refiling()).is_false()
	# Another player's swap is not the holder's.
	assert_bool(_tag.notice_active(2, &"gunslinger")).is_false()
	assert_bool(_tag.is_refiling()).is_false()


func test_a_quick_swap_leaves_it_on_the_benched_hero_and_refiles_for_2_s() -> void:
	_tag.stamp(1, &"brute")
	assert_bool(_tag.notice_active(1, &"gunslinger")).is_true()
	assert_bool(_tag.is_refiling()).is_true()
	assert_bool(_tag.is_still()).is_true()
	# The tag stays on the benched hero meanwhile.
	assert_bool(_tag.is_on_hero(1, &"brute")).is_true()
	assert_bool(_tag.needs_stamp()).is_false()
	# Re-filing starts once.
	assert_bool(_tag.notice_active(1, &"gunslinger")).is_false()
	for i: int in 119:
		assert_int(_tag.tick(DT)).override_failure_message("tick %d" % i).is_equal(E.NONE)
	assert_int(_tag.tick(DT)).is_equal(E.REFILED)
	assert_bool(_tag.is_refiling()).is_false()
	# The caller stamps the new active hero.
	assert_bool(_tag.stamp(1, &"gunslinger")).is_true()
	assert_bool(_tag.is_on_hero(1, &"gunslinger")).is_true()


func test_a_dash_through_a_guard_moves_it_to_the_guard() -> void:
	_tag.stamp(1, &"vampire")
	assert_bool(_tag.dash_through(1, GUARD)).is_true()
	assert_bool(_tag.is_on_guard(GUARD)).is_true()
	assert_bool(_tag.is_on_hero(1, &"vampire")).is_false()
	assert_str(_tag.describe()).is_equal("a guard")
	# Once on a guard, a dash does nothing more; nor does a swap.
	assert_bool(_tag.dash_through(1, OTHER_GUARD)).is_false()
	assert_bool(_tag.notice_active(1, &"brute")).is_false()
	assert_bool(_tag.is_on_guard(GUARD)).is_true()


func test_only_the_holders_player_can_pass_it_by_dashing() -> void:
	_tag.stamp(1, &"brute")
	assert_bool(_tag.dash_through(2, GUARD)).is_false()
	assert_bool(_tag.is_on_hero(1, &"brute")).is_true()
	assert_bool(_tag.dash_through(1, 0)).is_false()


func test_a_dash_while_refiling_passes_it_and_ends_the_refiling() -> void:
	_tag.stamp(1, &"brute")
	_tag.notice_active(1, &"gunslinger")
	_tag.tick(0.5)
	assert_bool(_tag.dash_through(1, GUARD)).is_true()
	assert_bool(_tag.is_refiling()).is_false()
	assert_bool(_tag.is_on_guard(GUARD)).is_true()
	assert_int(_tag.tick(5.0)).is_equal(E.NONE)


func test_reaping_the_tagged_guard_files_paperwork_for_3_s() -> void:
	_tag.stamp(1, &"brute")
	_tag.dash_through(1, GUARD)
	assert_bool(_tag.reap(OTHER_GUARD)).is_false()
	assert_bool(_tag.reap(GUARD)).is_true()
	assert_bool(_tag.is_held()).is_false()
	assert_bool(_tag.is_filing()).is_true()
	assert_bool(_tag.is_still()).is_true()
	assert_str(_tag.describe()).is_equal("filing")
	assert_float(_tag.damage_mult(1.5)).is_equal(1.5)
	# Nobody is stamped while it files.
	assert_bool(_tag.needs_stamp()).is_false()
	assert_bool(_tag.stamp(1, &"brute")).is_false()
	for i: int in 179:
		assert_int(_tag.tick(DT)).override_failure_message("tick %d" % i).is_equal(E.NONE)
	assert_int(_tag.tick(DT)).is_equal(E.FILED)
	assert_bool(_tag.is_filing()).is_false()
	assert_float(_tag.damage_mult(1.5)).is_equal(1.0)
	assert_bool(_tag.needs_stamp()).is_true()


func test_a_tagged_guard_killed_otherwise_just_drops_it() -> void:
	_tag.stamp(1, &"brute")
	_tag.dash_through(1, GUARD)
	assert_bool(_tag.guard_gone(OTHER_GUARD)).is_false()
	assert_bool(_tag.is_on_guard(GUARD)).is_true()
	assert_bool(_tag.guard_gone(GUARD)).is_true()
	assert_bool(_tag.is_held()).is_false()
	assert_bool(_tag.is_filing()).is_false()
	assert_bool(_tag.needs_stamp()).is_true()


func test_a_new_stamp_ends_refiling() -> void:
	_tag.stamp(1, &"brute")
	_tag.notice_active(1, &"gunslinger")
	assert_bool(_tag.stamp(2, &"vampire")).is_true()
	assert_bool(_tag.is_refiling()).is_false()
	assert_bool(_tag.is_on_hero(2, &"vampire")).is_true()


func test_the_live_times_are_used_and_reset_clears_everything() -> void:
	_tag.configure(1.0, 0.5)
	_tag.stamp(1, &"brute")
	_tag.notice_active(1, &"gunslinger")
	assert_int(_tag.tick(0.5)).is_equal(E.NONE)
	assert_int(_tag.tick(0.5)).is_equal(E.REFILED)
	_tag.stamp(1, &"gunslinger")
	_tag.dash_through(1, GUARD)
	_tag.reap(GUARD)
	assert_int(_tag.tick(0.5)).is_equal(E.FILED)
	_tag.stamp(1, &"brute")
	_tag.notice_active(1, &"vampire")
	_tag.reset()
	assert_bool(_tag.is_held()).is_false()
	assert_bool(_tag.is_still()).is_false()
	assert_bool(_tag.needs_stamp()).is_true()
