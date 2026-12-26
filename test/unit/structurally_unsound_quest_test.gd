extends GdUnitTestSuite
## Slice 4.5 chunk 6: *Structurally Unsound* from the real catalog, run
## through QuestRules: its stages, who is delivered and which posts are down
## (saved at every stage), and its reward, which is Agnes and nothing else.

const O := QuestStageDef.Objective
const Q: StringName = &"quest_structurally_unsound"

var _data: SaveData
var _rules: QuestRules
var _paid: int = 0


func before_test() -> void:
	_data = SaveData.new()
	_rules = _make(_data)


func _make(data: SaveData) -> QuestRules:
	var rules := QuestRules.new(data,
		(load("res://src/data/quest_catalog.tres") as QuestCatalog).quests)
	_paid = 0
	rules.paid.connect(func(_c: int, _s: int) -> void: _paid += 1)
	return rules


## The save as it comes back from its file.
func _reload() -> void:
	_data = SaveCodec.decode(SaveCodec.encode(_data)).data
	_rules = _make(_data)


func _stage() -> int:
	return _rules.state.stage(Q)


func test_the_stages_and_no_reward_in_any_of_them() -> void:
	var d: QuestDef = _rules.def(Q)
	assert_str(d.display_name).is_equal("Structurally Unsound")
	assert_array(Array(d.validate())).is_empty()
	assert_object(d.start_conditions).is_null()
	var want: Array = [[O.TALK, &"agnes", 0], [O.COUNT, &"crown_delivered", 3],
		[O.COUNT, &"toll_posts_down", 4], [O.TALK, &"agnes", 0]]
	assert_int(d.stages.size()).is_equal(StructurallyUnsound.STAGE_COUNT)
	for i: int in want.size():
		var s: QuestStageDef = d.stages[i]
		assert_array([s.objective, s.target_id, s.target_count]).is_equal(want[i])
		assert_int(s.reward_cores + s.reward_shards).is_equal(0)
		assert_str(String(s.reward_stamp) + String(s.recruit_hero)).is_empty()
		assert_array(s.give_items + s.take_items).is_empty()


func test_the_whole_quest_with_a_reload_at_every_stage() -> void:
	assert_bool(StructurallyUnsound.house_stands(_data)).is_true()
	_rules.notify(O.TALK, StructurallyUnsound.AGNES)
	assert_int(_stage()).is_equal(StructurallyUnsound.FETCH_STAGE)
	for kind: int in [2, 0, 1]:
		assert_bool(StructurallyUnsound.is_delivered(_data, kind)).is_false()
		assert_bool(StructurallyUnsound.deliver(_rules, kind)).is_true()
		_reload()
		assert_bool(StructurallyUnsound.is_delivered(_data, kind)).is_true()
		assert_bool(StructurallyUnsound.deliver(_rules, kind)).is_false()
	assert_int(_stage()).is_equal(StructurallyUnsound.POSTS_STAGE)
	for post: int in HousePosts.COUNT:
		var kinds: Array = [0, 1, 2] if post == HousePosts.LAST else [post]
		for kind: int in kinds:
			var p: HousePosts = StructurallyUnsound.posts(_data)
			assert_int(p.current()).is_equal(post)
			p.take(post, kind)
			StructurallyUnsound.record_posts(_rules, p)
			_reload()
	assert_int(_stage()).is_equal(StructurallyUnsound.RETURN_STAGE)
	assert_bool(StructurallyUnsound.house_stands(_data)).is_false()
	assert_int(StructurallyUnsound.posts(_data).current()).is_equal(-1)
	_rules.notify(O.TALK, StructurallyUnsound.AGNES)
	assert_bool(StructurallyUnsound.is_done(_data)).is_true()
	assert_int(_data.wallet.cores).is_equal(0)
	assert_int(_paid).is_equal(0)


func test_soldiers_and_posts_count_only_in_their_own_stage() -> void:
	assert_bool(StructurallyUnsound.deliver(_rules, 0)).is_false()
	_rules.notify(O.TALK, StructurallyUnsound.AGNES)
	assert_bool(StructurallyUnsound.deliver(_rules, 3)).is_false()
	assert_bool(StructurallyUnsound.deliver(_rules, -1)).is_false()
	StructurallyUnsound.record_posts(_rules, HousePosts.new(4))
	assert_int(_data.counter(StructurallyUnsound.POSTS_DOWN)).is_equal(0)


func test_agnes_is_at_camp_only_after_the_quest() -> void:
	var cat: CampResidentCatalog = load("res://src/data/camp_residents.tres") as CampResidentCatalog
	for stage: int in StructurallyUnsound.STAGE_COUNT:
		_data.quests[Q] = {"stage": stage, "done": false}
		assert_bool(ResidentRules.present_ids(cat, _data, DayPhase.DAY).has(&"agnes")).is_false()
	_data.quests[Q] = {"stage": 4, "done": true}
	for phase: StringName in [DayPhase.DAY, DayPhase.NIGHT]:
		assert_bool(ResidentRules.present_ids(cat, _data, phase).has(&"agnes")).is_true()


func test_every_number_is_on_the_tuning_panel() -> void:
	var keys: Array[String] = []
	for p: TuningParam in TuningParams.all():
		keys.append(p.key)
	for f: String in ["digger_lose_distance", "shooter_lose_distance", "heavy_lose_distance",
			"crown_wake_radius", "footstep_still_time", "crown_arrive_radius", "crown_respawn_time",
			"house_respawn_time", "post_margin", "post_bullets", "debris_interval",
			"debris_telegraph", "debris_radius", "debris_damage", "collapse_time"]:
		assert_array(keys).contains(["quest_minigames/" + f])
