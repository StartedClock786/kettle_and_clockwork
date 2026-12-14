extends GdUnitTestSuite
## Slice 4 chunk 3 (plan section 2): guarded quest props and quest enemies,
## the pure rules.

const Pick := PropRules.Pick


func test_a_prop_without_a_quest_shows_until_its_item_is_held() -> void:
	assert_bool(PropRules.shows(false, false, -1, false, -1)).is_true()
	assert_bool(PropRules.shows(true, false, -1, false, -1)).is_false()


func test_a_stage_prop_shows_only_while_its_stage_runs() -> void:
	assert_bool(PropRules.shows(false, true, -1, false, 1)).is_false()
	assert_bool(PropRules.shows(false, true, 0, false, 1)).is_false()
	assert_bool(PropRules.shows(false, true, 1, false, 1)).is_true()
	assert_bool(PropRules.shows(false, true, 2, false, 1)).is_false()
	assert_bool(PropRules.shows(false, true, 3, true, 1)).is_false()


func test_an_any_stage_prop_shows_while_the_quest_is_active() -> void:
	assert_bool(PropRules.shows(false, true, 0, false, -1)).is_true()
	assert_bool(PropRules.shows(false, true, 4, false, -1)).is_true()
	assert_bool(PropRules.shows(false, true, 5, true, -1)).is_false()


func test_a_guarded_prop_is_locked_until_its_cluster_is_cleared() -> void:
	assert_int(PropRules.pick(true, &"c3", false)).is_equal(Pick.GUARDED)
	assert_int(PropRules.pick(true, &"c3", true)).is_equal(Pick.TAKEN)


func test_an_unguarded_prop_is_free() -> void:
	assert_bool(PropRules.is_free(&"", false)).is_true()
	assert_int(PropRules.pick(true, &"", false)).is_equal(Pick.TAKEN)


func test_a_hidden_prop_cannot_be_picked() -> void:
	assert_int(PropRules.pick(false, &"", true)).is_equal(Pick.HIDDEN)


func test_a_quest_enemy_counts_for_nothing() -> void:
	assert_bool(PropRules.counts(true, true)).is_false()
	assert_bool(PropRules.counts(false, false)).is_false()
	assert_bool(PropRules.counts(false, true)).is_true()


func test_a_quest_enemy_stays_after_a_rest_only_while_its_stage_runs() -> void:
	assert_bool(PropRules.stays_after_rest(false, -1, -1)).is_false()
	assert_bool(PropRules.stays_after_rest(true, 2, -1)).is_true()
	assert_bool(PropRules.stays_after_rest(true, 2, 2)).is_true()
	assert_bool(PropRules.stays_after_rest(true, 3, 2)).is_false()
