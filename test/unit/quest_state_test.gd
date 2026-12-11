extends GdUnitTestSuite
## Slice 3 chunk 8 (plan section 4.8): QuestState, the saved quest progress.
## It is the save's own dictionary, so changes are in the save at once.


func test_a_quest_that_has_not_started_is_at_stage_minus_one() -> void:
	var q := QuestState.new()
	assert_int(q.stage(&"q")).is_equal(-1)
	assert_bool(q.is_started(&"q")).is_false()
	assert_bool(q.is_active(&"q")).is_false()
	assert_bool(q.is_done(&"q")).is_false()


func test_start_puts_it_at_stage_zero_once() -> void:
	var q := QuestState.new()
	assert_bool(q.start(&"q")).is_true()
	assert_int(q.stage(&"q")).is_equal(0)
	assert_bool(q.is_active(&"q")).is_true()
	assert_bool(q.start(&"q")).is_false()
	assert_int(q.stage(&"q")).is_equal(0)


func test_stages_complete_in_order_and_the_last_one_finishes_it() -> void:
	var q := QuestState.new()
	q.start(&"q")
	assert_int(q.complete_stage(&"q", 3)).is_equal(0)
	assert_int(q.stage(&"q")).is_equal(1)
	assert_int(q.complete_stage(&"q", 3)).is_equal(1)
	assert_bool(q.is_done(&"q")).is_false()
	assert_int(q.complete_stage(&"q", 3)).is_equal(2)
	assert_bool(q.is_done(&"q")).is_true()
	assert_bool(q.is_active(&"q")).is_false()
	assert_int(q.stage(&"q")).is_equal(3)


func test_nothing_completes_before_the_start_or_after_the_end() -> void:
	var q := QuestState.new()
	assert_int(q.complete_stage(&"q", 2)).is_equal(-1)
	assert_bool(q.is_started(&"q")).is_false()
	q.start(&"q")
	q.complete_stage(&"q", 1)
	assert_int(q.complete_stage(&"q", 1)).is_equal(-1)
	assert_int(q.stage(&"q")).is_equal(1)


func test_it_writes_the_saves_own_dictionary() -> void:
	var data := SaveData.new()
	var q := QuestState.new(data.quests)
	q.start(&"q")
	q.complete_stage(&"q", 2)
	assert_dict(data.quests).is_equal({&"q": {"stage": 1, "done": false}})


func test_active_ids_in_start_order_without_done_quests() -> void:
	var q := QuestState.new()
	q.start(&"b")
	q.start(&"a")
	q.start(&"c")
	q.complete_stage(&"a", 1)
	assert_array(q.active_ids()).is_equal([&"b", &"c"])
