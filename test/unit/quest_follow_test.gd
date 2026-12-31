extends GdUnitTestSuite
## Slice 5.5 chunk 0 (plan section 2 rows 8, 9 and 14): which quest is followed,
## what the save keeps of it, and what the Quest Log lists.

const O := QuestStageDef.Objective
const BRUTE_AND_GUNSLINGER: Array[StringName] = [&"brute", &"gunslinger"]

var _data: SaveData
var _rules: QuestRules


func before_test() -> void:
	_make(SaveData.new())


func _make(data: SaveData) -> void:
	_data = data
	_rules = QuestRules.new(data, [_quest(&"side_a"), _quest(&"side_b"),
		_quest(&"main_a", true), _quest(&"main_b", true)])


## A quest of two talks, "<id>_1" (which starts it) and "<id>_2".
func _quest(id: StringName, main: bool = false) -> QuestDef:
	var d := QuestDef.new()
	d.quest_id = id
	d.display_name = String(id).capitalize()
	d.main = main
	for n: int in [1, 2]:
		var s := QuestStageDef.new()
		s.target_id = StringName("%s_%d" % [id, n])
		s.short_text = "Step %d of %s." % [n, id]
		d.stages.append(s)
	return d


func _start(id: StringName) -> void:
	_rules.notify(O.TALK, StringName("%s_1" % id))


func _finish(id: StringName) -> void:
	_rules.notify(O.TALK, StringName("%s_2" % id))


# --- which quest is followed ---

func test_nothing_is_followed_before_a_quest_starts() -> void:
	assert_str(String(_rules.followed())).is_empty()


func test_the_first_quest_that_starts_is_followed_and_later_ones_do_not_change_it() -> void:
	_start(&"side_a")
	assert_str(String(_rules.followed())).is_equal("side_a")
	_start(&"side_b")
	_start(&"main_a")
	assert_str(String(_rules.followed())).is_equal("side_a")


func test_a_quest_started_by_dialogue_is_followed_too() -> void:
	_rules.advance(&"side_b")
	assert_str(String(_rules.followed())).is_equal("side_b")


func test_when_it_ends_the_main_quest_comes_before_a_newer_side_quest() -> void:
	for id: StringName in [&"side_a", &"main_b", &"main_a", &"side_b"]:
		_start(id)
	_finish(&"side_a")
	# The main quest that started first.
	assert_str(String(_rules.followed())).is_equal("main_b")


func test_without_a_main_quest_the_one_started_last_is_next_and_then_none() -> void:
	var c: QuestDef = _quest(&"side_c")
	_rules.defs[&"side_c"] = c
	for id: StringName in [&"side_a", &"side_c", &"side_b"]:
		_start(id)
	_finish(&"side_a")
	assert_str(String(_rules.followed())).is_equal("side_b")
	_finish(&"side_b")
	assert_str(String(_rules.followed())).is_equal("side_c")
	_finish(&"side_c")
	assert_str(String(_rules.followed())).is_empty()


func test_the_players_choice_holds_while_other_quests_start_move_and_end() -> void:
	for id: StringName in [&"main_a", &"side_a", &"side_b"]:
		_start(id)
	assert_bool(_rules.follow(&"side_a")).is_true()
	_finish(&"main_a")
	_start(&"main_b")
	_finish(&"side_b")
	assert_str(String(_rules.followed())).is_equal("side_a")


func test_only_an_active_quest_can_be_followed() -> void:
	_start(&"side_a")
	_start(&"side_b")
	_finish(&"side_b")
	for id: StringName in [&"side_b", &"main_a", &"nobody", &""]:
		assert_bool(_rules.follow(id)).is_false()
	assert_str(String(_rules.followed())).is_equal("side_a")


func test_the_three_main_quests_are_the_plans() -> void:
	var main: Array[StringName] = []
	for q: QuestDef in (load("res://src/data/quest_catalog.tres") as QuestCatalog).quests:
		if q.main:
			main.append(q.quest_id)
	assert_array(main).contains_exactly_in_any_order([&"quest_appointment",
		&"quest_vampire_rescue", &"quest_bridge_seal"])


# --- the save ---

func test_the_choice_survives_a_save() -> void:
	_start(&"main_a")
	_start(&"side_a")
	_rules.follow(&"side_a")
	_make(SaveCodec.decode(SaveCodec.encode(_data)).data)
	assert_str(String(_rules.followed())).is_equal("side_a")


func test_a_version_4_save_without_the_key_loads_and_follows_the_main_quest() -> void:
	for id: StringName in [&"side_a", &"main_a", &"side_b"]:
		_start(id)
	var root: Dictionary = SaveCodec.to_dict(_data)
	assert_int(root["version"]).is_equal(6)
	root.erase("quest_followed")
	var loaded: SaveData = SaveCodec.from_dict(root)
	assert_str(String(loaded.quest_followed)).is_empty()
	_make(loaded)
	assert_str(String(_rules.followed())).is_equal("main_a")


func test_an_unknown_finished_or_broken_choice_is_ignored() -> void:
	_start(&"side_a")
	_start(&"side_b")
	_finish(&"side_b")
	for bad: Variant in ["quest_from_another_build", "side_b", 7, null, ["side_a"]]:
		var root: Dictionary = SaveCodec.to_dict(_data)
		root["quest_followed"] = bad
		_make(SaveCodec.from_dict(root))
		assert_str(String(_rules.followed())).is_equal("side_a")


# --- the log ---

func _log(party: Array[StringName] = BRUTE_AND_GUNSLINGER) -> QuestLogModel:
	return QuestLogModel.build(_rules, party)


func test_an_empty_log() -> void:
	assert_array(_log().rows).is_empty()
	assert_int(_log().followed_index()).is_equal(-1)
	assert_str(QuestLogModel.EMPTY).is_equal("No errands. Enjoy it while it lasts.")


func test_main_quests_first_then_in_the_order_they_started_without_finished_ones() -> void:
	for id: StringName in [&"side_b", &"main_b", &"side_a", &"main_a"]:
		_start(id)
	_finish(&"main_b")
	var ids: Array[StringName] = []
	for row: QuestLogModel.Row in _log().rows:
		ids.append(row.quest_id)
	assert_array(ids).is_equal([&"main_a", &"side_b", &"side_a"])
	assert_int(_log().followed_index()).is_equal(1)
	assert_str(_log().rows[1].title).is_equal("Side B")
	assert_str(_log().rows[1].text).is_equal("Step 2 of side_b.")


func test_things_to_find_are_ticked_by_name() -> void:
	var s: QuestStageDef = _rules.def(&"side_a").stages[1]
	s.objective = O.HAVE_ALL
	s.target_items = [&"head_cabbage", &"jam"]
	_start(&"side_a")
	_data.key_items.append(&"jam")
	var row: QuestLogModel.Row = _log().rows[0]
	assert_str(row.items[0].name).is_equal("Head Cabbage")
	assert_bool(row.items[0].held).is_false()
	assert_bool(row.items[1].held).is_true()
	assert_str(row.count).is_empty()
	assert_array(_log().key_items).is_equal(["Jam"])


func test_a_counted_step_shows_how_many() -> void:
	var s: QuestStageDef = _rules.def(&"side_a").stages[1]
	s.objective = O.COUNT
	s.target_id = &"lamps"
	s.target_count = 4
	_start(&"side_a")
	_rules.add_count(&"lamps", 2)
	assert_str(_log().rows[0].count).is_equal("2 / 4")
	# Counters keep counting past the target.
	_data.set_counter(&"lamps", 9)
	assert_str(_log().rows[0].count).is_equal("4 / 4")


func test_what_is_missing_shows_only_while_it_is_missing() -> void:
	var s: QuestStageDef = _rules.def(&"side_a").stages[1]
	s.guide_phase = DayPhase.Show.NIGHT
	s.guide_hero = &"gunslinger"
	_start(&"side_a")
	assert_array(_log([&"brute", &"vampire"]).rows[0].missing).is_equal(
		["Only at night.", "Bring the Gunslinger."])
	_data.time_phase = SaveData.PHASE_NIGHT
	assert_array(_log().rows[0].missing).is_empty()
	s.guide_phase = DayPhase.Show.DAY
	assert_array(_log().rows[0].missing).is_equal(["Only by day."])


func test_the_places_of_the_open_goals_each_once() -> void:
	var goals: Array[GuideGoal] = []
	for d: StringName in [&"wharf", &"wharf", &"bakers_row", &""]:
		var g := GuideGoal.new()
		g.scene = WorldMap.CITADEL if d != &"" else WorldMap.CAMP
		g.district = d
		g.node = &"someone"
		goals.append(g)
	goals[2].done_item = &"jam"
	_rules.def(&"side_a").stages[1].guide_goals = goals
	_start(&"side_a")
	assert_array(_log().rows[0].places).is_equal(["Floodgate Wharf", "Baker's Row", "Camp"])
	_data.key_items.append(&"jam")
	assert_array(_log().rows[0].places).is_equal(["Floodgate Wharf", "Camp"])
