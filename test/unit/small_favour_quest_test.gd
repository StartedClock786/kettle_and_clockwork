extends GdUnitTestSuite
## Slice 4 chunk 16 (plan section 4.8 quest 11, chunk 16 tests): *Just One
## Small Favour*, Part 1, from the real catalog, run through QuestRules.
## Ambrose starts it by day; a pebble counts only while the pebbles stage
## runs and only if held; in every order he accepts the first pebble shown
## after three refusals; the four pebbles are taken then; the accepting
## talk's TALK ends the quest with the keepsake (no Core) and the done
## flag; he leaves the Citadel after; the quest survives a save at every
## stage.

const O := QuestStageDef.Objective
const QUEST: StringName = SmallFavour.QUEST
## The plan's stages: objective, target, Errands line.
const STAGES: Array = [
	[O.TALK, &"ambrose", "A very polite gentleman with a grandfather clock on his back wants a small favour (the Baker's Row market, by day)."],
	[O.COUNT, &"pebbles_shown", "Ambrose needs a pebble. Not too round, not too flat. Look in Baker's Row and on the Wharf, and show him what you find."],
	[O.TALK, &"ambrose", "Ambrose has his pebble. Say goodbye to him in the Baker's Row market."],
]

var _data: SaveData
var _rules: QuestRules
var _paid: Array = []


func before_test() -> void:
	_data = SaveData.new()
	_rules = _make(_data)


func _make(data: SaveData) -> QuestRules:
	var catalog: QuestCatalog = load("res://src/data/quest_catalog.tres") as QuestCatalog
	var rules := QuestRules.new(data, catalog.quests)
	_paid = []
	rules.paid.connect(func(c: int, s: int) -> void: _paid.append([c, s]))
	return rules


func _stage() -> int:
	return _rules.state.stage(QUEST)


func _start() -> void:
	_rules.notify(O.TALK, SmallFavour.AMBROSE)
	assert_int(_stage()).is_equal(SmallFavour.PEBBLES_STAGE)


func _hold_all() -> void:
	for id: StringName in SmallFavour.PEBBLES:
		if not _data.key_items.has(id):
			_data.key_items.append(id)


## Every order of [0, 1, 2, 3].
func _orders() -> Array:
	var out: Array = []
	for a: int in 4:
		for b: int in 4:
			for c: int in 4:
				for d: int in 4:
					if a != b and a != c and a != d and b != c and b != d and c != d:
						out.append([a, b, c, d])
	return out


func test_the_catalog_has_the_quest_as_the_plan_lists_it() -> void:
	var d: QuestDef = _rules.def(QUEST)
	assert_object(d).is_not_null()
	assert_str(d.display_name).is_equal("Just One Small Favour")
	assert_int(d.stages.size()).is_equal(STAGES.size())
	assert_int(SmallFavour.STAGE_COUNT).is_equal(STAGES.size())
	for i: int in STAGES.size():
		var s: QuestStageDef = d.stages[i]
		assert_int(s.objective).is_equal(STAGES[i][0])
		assert_str(String(s.target_id)).is_equal(String(STAGES[i][1]))
		assert_str(s.short_text).is_equal(STAGES[i][2])
		# Keepsake only, no Core (locked: the Core is the chain's finale).
		assert_int(s.reward_cores).is_equal(0)
		assert_int(s.reward_shards).is_equal(0)
		assert_str(String(s.reward_stamp)).is_empty()
		assert_array(s.take_items).is_empty()
	assert_int(d.stages[SmallFavour.PEBBLES_STAGE].target_count).is_equal(4)
	assert_array(d.stages[SmallFavour.RETURN_STAGE].give_items).is_equal([SmallFavour.KEEPSAKE])
	assert_array(d.stages[SmallFavour.RETURN_STAGE].set_flags).is_equal([SmallFavour.DONE_FLAG])
	assert_int(d.start_conditions.phase).is_equal(QuestStartConditions.PhaseRule.DAY)
	assert_array(d.start_conditions.heroes).is_empty()
	assert_array(d.validate()).is_empty()


func test_he_starts_it_by_day_only() -> void:
	_data.time_phase = DayPhase.NIGHT
	_rules.notify(O.TALK, SmallFavour.AMBROSE)
	assert_int(_stage()).is_equal(-1)
	_data.time_phase = DayPhase.DAY
	_start()


func test_a_pebble_counts_only_while_the_pebbles_stage_runs_and_only_if_held() -> void:
	_hold_all()
	assert_int(SmallFavour.show(_rules, 0)).is_equal(PebbleShow.Result.NONE)
	assert_int(SmallFavour.next_pebble(_data)).is_equal(-1)
	_start()
	_data.key_items.erase(SmallFavour.PEBBLES[0])
	assert_int(SmallFavour.show(_rules, 0)).is_equal(PebbleShow.Result.NONE)
	assert_int(_data.counter(SmallFavour.SHOWN)).is_equal(0)
	assert_int(SmallFavour.next_pebble(_data)).is_equal(1)
	assert_int(SmallFavour.show(_rules, 1)).is_equal(PebbleShow.Result.REFUSED)
	assert_int(SmallFavour.show(_rules, 1)).is_equal(PebbleShow.Result.ALREADY)
	assert_int(_data.counter(SmallFavour.SHOWN)).is_equal(1)
	assert_int(SmallFavour.show(_rules, 9)).is_equal(PebbleShow.Result.NONE)


func test_in_every_order_he_accepts_the_first_pebble_shown() -> void:
	for o: Array in _orders():
		before_test()
		_start()
		_hold_all()
		for i: int in 3:
			assert_int(SmallFavour.show(_rules, o[i])).is_equal(PebbleShow.Result.REFUSED)
			assert_int(_data.counter(SmallFavour.SHOWN)).is_equal(i + 1)
			assert_int(_stage()).is_equal(SmallFavour.PEBBLES_STAGE)
		assert_int(SmallFavour.show(_rules, o[3])).is_equal(PebbleShow.Result.ACCEPTED)
		assert_int(SmallFavour.accepted(_data)).is_equal(o[0])
		assert_int(_data.counter(SmallFavour.SHOWN)).is_equal(4)
		assert_int(_stage()).is_equal(SmallFavour.RETURN_STAGE)
		# The four pebbles are taken (the first in his pocket).
		for id: StringName in SmallFavour.PEBBLES:
			assert_bool(_data.key_items.has(id)).is_false()


func test_pebbles_can_be_found_and_shown_one_at_a_time() -> void:
	_start()
	for i: int in [2, 0, 3]:
		_data.key_items.append(SmallFavour.PEBBLES[i])
		assert_int(SmallFavour.next_pebble(_data)).is_equal(i)
		assert_int(SmallFavour.show(_rules, i)).is_equal(PebbleShow.Result.REFUSED)
		assert_int(SmallFavour.next_pebble(_data)).is_equal(-1)
	_data.key_items.append(SmallFavour.PEBBLES[1])
	assert_int(SmallFavour.show(_rules, 1)).is_equal(PebbleShow.Result.ACCEPTED)
	assert_int(SmallFavour.accepted(_data)).is_equal(2)


func test_the_accepting_talk_ends_it_with_the_keepsake_and_no_core() -> void:
	_start()
	_hold_all()
	for i: int in 4:
		SmallFavour.show(_rules, i)
	# The same talk's TALK event (Ambrose's node shows first, then reports).
	_rules.notify(O.TALK, SmallFavour.AMBROSE)
	assert_bool(SmallFavour.is_done(_data)).is_true()
	assert_bool(_data.key_items.has(SmallFavour.KEEPSAKE)).is_true()
	assert_bool(_data.flag(SmallFavour.DONE_FLAG)).is_true()
	assert_bool(SmallFavour.in_citadel(_data)).is_false()
	for p: Array in _paid:
		assert_int(p[0]).is_equal(0)
	assert_int(_data.wallet.cores).is_equal(0)


func test_talking_to_him_while_searching_does_not_end_the_stage() -> void:
	_start()
	_rules.notify(O.TALK, SmallFavour.AMBROSE)
	_rules.notify(O.TALK, SmallFavour.AMBROSE)
	assert_int(_stage()).is_equal(SmallFavour.PEBBLES_STAGE)
	assert_bool(SmallFavour.in_citadel(_data)).is_true()


func test_the_quest_survives_a_save_at_every_stage() -> void:
	for target: int in [0, 1, 2, 3, 4]:
		before_test()
		_start()
		_hold_all()
		for i: int in target:
			SmallFavour.show(_rules, [3, 1, 0, 2][i])
		var text: String = SaveCodec.encode(_data)
		var back: SaveData = SaveCodec.decode(text).data
		assert_int(QuestState.new(back.quests).stage(QUEST)).is_equal(_stage())
		assert_int(back.counter(SmallFavour.SHOWN)).is_equal(target)
		assert_int(SmallFavour.show_state(back).mask).is_equal(SmallFavour.show_state(_data).mask)
		assert_int(SmallFavour.show_state(back).first).is_equal(3 if target > 0 else -1)
		assert_array(back.key_items).is_equal(_data.key_items)
