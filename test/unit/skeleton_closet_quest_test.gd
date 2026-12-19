extends GdUnitTestSuite
## Slice 4 chunk 14 (plan section 4.8 quest 9, section 3 rules 2 and 3,
## chunk 14 tests): *The Skeleton in the Closet* from the real catalog, run
## through QuestRules. Locked without the Necromancer (the F1 stand-in or
## the roster opens it) and by day (the Gala is at night); Mortimer starts
## it; the Gala stage ends on its FLAG by any route (the Makeover, the
## Delivery with the Brute, the Dance stand-in), and getting him in takes
## the makeover's pieces; the routes end the same, the dinner bell at the reunion and no
## Core; the route is saved; the quest survives a save at every stage. Also
## the chunk's tuning (the F1 sliders, Print values).

const O := QuestStageDef.Objective
const QUEST: StringName = &"quest_skeleton_closet"
## The plan's stages: objective, target, Errands line.
const STAGES: Array = [
	[O.TALK, &"mortimer", "On Gala nights, something knocks inside an old wardrobe at Pompington Manor's back gate (Gilded Heights)."],
	[O.FLAG, &"mortimer_at_gala", "Get Great-Grandpa Mortimer into the Gala: dress him up past the footmen, or carry him in, wardrobe and all."],
	[O.TALK, &"mortimer_gala", "Mortimer is at the Gala. Find him in the Pompington Manor ballroom."],
]

var _data: SaveData
var _rules: QuestRules
var _paid: Array = []


func before_test() -> void:
	_data = SaveData.new()
	_data.time_phase = DayPhase.NIGHT
	_rules = _make(_data)


func _make(data: SaveData) -> QuestRules:
	var catalog: QuestCatalog = load("res://src/data/quest_catalog.tres") as QuestCatalog
	var rules := QuestRules.new(data, catalog.quests)
	_paid = []
	rules.paid.connect(func(c: int, s: int) -> void: _paid.append([c, s]))
	return rules


func _stage() -> int:
	return _rules.state.stage(QUEST)


func _standin() -> void:
	_data.set_flag(QuestGate.standin_flag(&"necromancer"), true)


## Mortimer's first talk, with the Necromancer recruited as a stand-in.
func _start() -> void:
	_standin()
	_rules.notify(O.TALK, SkeletonCloset.MORTIMER)
	assert_int(_stage()).is_equal(SkeletonCloset.GALA_STAGE)


func _outfit() -> void:
	for item: StringName in SkeletonCloset.OUTFIT:
		_data.key_items.append(item)


func test_the_catalog_has_the_quest_as_the_plan_lists_it() -> void:
	var d: QuestDef = _rules.def(QUEST)
	assert_object(d).is_not_null()
	assert_str(d.display_name).is_equal("The Skeleton in the Closet")
	assert_int(d.stages.size()).is_equal(STAGES.size())
	for i: int in STAGES.size():
		var s: QuestStageDef = d.stages[i]
		assert_int(s.objective).is_equal(STAGES[i][0])
		assert_str(String(s.target_id)).is_equal(String(STAGES[i][1]))
		assert_str(s.short_text).is_equal(STAGES[i][2])
		assert_int(s.reward_cores).is_equal(0)
		assert_int(s.reward_shards).is_equal(0)
		assert_str(String(s.reward_stamp)).is_empty()
	assert_array(d.stages[1].take_items).is_empty()
	assert_array(d.stages[2].give_items).is_equal([&"dinner_bell"])
	assert_array(d.start_conditions.heroes).is_equal([&"necromancer"])
	assert_int(d.start_conditions.phase).is_equal(QuestStartConditions.PhaseRule.NIGHT)
	assert_array(d.start_conditions.flags).is_empty()
	assert_bool(d.start_conditions.boss_defeated).is_false()
	assert_array(d.validate()).is_empty()


func test_camp_expects_this_quest_id() -> void:
	var cat: CampResidentCatalog = load("res://src/data/camp_residents.tres") as CampResidentCatalog
	assert_array(cat.get_def(&"mortimer").requires_quests_done).is_equal([QUEST])


func test_it_is_locked_without_the_necromancer() -> void:
	assert_bool(_rules.can_start(QUEST)).is_false()
	assert_int(_rules.notify(O.TALK, SkeletonCloset.MORTIMER)).is_equal(0)
	assert_int(_stage()).is_equal(-1)
	assert_array(_rules.gate.failing(_rules.def(QUEST))).is_equal([QuestGate.Reason.HERO])
	# Pretend active alone does not recruit him.
	_rules.gate.pretend_hero = &"necromancer"
	assert_bool(_rules.can_start(QUEST)).is_false()


func test_the_stand_in_or_the_roster_opens_it_by_night_only() -> void:
	_standin()
	assert_bool(_rules.can_start(QUEST)).is_true()
	_data.time_phase = DayPhase.DAY
	assert_bool(_rules.can_start(QUEST)).is_false()
	_data.time_phase = DayPhase.NIGHT
	_data.flags.erase(QuestGate.standin_flag(&"necromancer"))
	_data.roster.append(&"necromancer")
	assert_bool(_rules.can_start(QUEST)).is_true()


func test_nothing_completes_early() -> void:
	_start()
	_rules.notify(O.TALK, SkeletonCloset.MORTIMER)
	_rules.notify(O.TALK, SkeletonCloset.MORTIMER_GALA)
	_rules.notify(O.FLAG, SkeletonCloset.DRESSED)
	assert_int(_stage()).is_equal(SkeletonCloset.GALA_STAGE)
	assert_array(_paid).is_empty()


func test_each_route_gets_him_in_and_saves_its_flag() -> void:
	for r: StringName in SkeletonCloset.ROUTES:
		before_test()
		assert_bool(SkeletonCloset.arrive(_rules, r)).is_false()
		_start()
		assert_bool(SkeletonCloset.arrive(_rules, &"teleport")).is_false()
		assert_bool(SkeletonCloset.arrive(_rules, r)).override_failure_message(String(r)).is_true()
		assert_int(_stage()).is_equal(SkeletonCloset.REUNION_STAGE)
		assert_bool(_data.flag(SkeletonCloset.AT_GALA)).is_true()
		assert_str(String(SkeletonCloset.route(_data))).is_equal(String(r))
		assert_bool(SkeletonCloset.at_gala(_data)).is_true()
		# Once only.
		for other: StringName in SkeletonCloset.ROUTES:
			assert_bool(SkeletonCloset.arrive(_rules, other)).is_false()
		assert_str(String(SkeletonCloset.route(_data))).is_equal(String(r))


func test_getting_him_in_takes_the_makeover_pieces() -> void:
	_start()
	_outfit()
	_data.key_items.append(&"something_else")
	SkeletonCloset.arrive(_rules, SkeletonCloset.MAKEOVER)
	for item: StringName in SkeletonCloset.OUTFIT:
		assert_bool(_data.key_items.has(item)).is_false()
	assert_bool(_data.key_items.has(&"something_else")).is_true()


func test_the_three_routes_end_the_same_the_bell_and_no_core() -> void:
	for r: StringName in SkeletonCloset.ROUTES:
		before_test()
		_start()
		if r == SkeletonCloset.MAKEOVER:
			_outfit()
		SkeletonCloset.arrive(_rules, r)
		assert_array(_paid).is_empty()
		_rules.notify(O.TALK, SkeletonCloset.MORTIMER)
		assert_int(_stage()).is_equal(SkeletonCloset.REUNION_STAGE)
		_rules.notify(O.TALK, SkeletonCloset.MORTIMER_GALA)
		assert_bool(_rules.state.is_done(QUEST)).override_failure_message(String(r)).is_true()
		assert_array(_data.key_items).is_equal([&"dinner_bell"])
		assert_array(_paid).is_empty()
		_rules.notify(O.TALK, SkeletonCloset.MORTIMER_GALA)
		assert_array(_data.key_items).is_equal([&"dinner_bell"])


func test_dressing_carrying_and_dancing_follow_the_rules() -> void:
	assert_bool(SkeletonCloset.can_carry(_data, &"brute")).is_false()
	assert_bool(SkeletonCloset.can_dance(_data, &"necromancer")).is_false()
	_start()
	assert_bool(SkeletonCloset.can_carry(_data, &"brute")).is_true()
	assert_bool(SkeletonCloset.can_carry(_data, &"gunslinger")).is_false()
	assert_bool(SkeletonCloset.can_dance(_data, &"necromancer")).is_true()
	assert_bool(SkeletonCloset.can_dance(_data, &"brute")).is_false()
	assert_bool(SkeletonCloset.can_dress(_data)).is_false()
	_data.key_items.append(SkeletonCloset.WIG)
	_data.key_items.append(SkeletonCloset.MASK)
	assert_bool(SkeletonCloset.can_dress(_data)).is_false()
	_data.key_items.append(SkeletonCloset.CRAVAT)
	assert_bool(SkeletonCloset.has_outfit(_data)).is_true()
	assert_bool(SkeletonCloset.can_dress(_data)).is_true()
	# With the outfit ready the Brute talks (dresses him) instead.
	assert_bool(SkeletonCloset.can_carry(_data, &"brute")).is_false()
	_data.set_flag(SkeletonCloset.DRESSED, true)
	assert_bool(SkeletonCloset.can_dress(_data)).is_false()
	assert_bool(SkeletonCloset.can_dance(_data, &"necromancer")).is_false()
	SkeletonCloset.arrive(_rules, SkeletonCloset.MAKEOVER)
	assert_bool(SkeletonCloset.can_carry(_data, &"brute")).is_false()


func test_his_walk_starts_where_he_stands() -> void:
	var leg: PackedVector2Array = SkeletonCloset.leg()
	assert_int(leg.size()).is_equal(SkeletonCloset.LEG.size())
	assert_vector(leg[0]).is_equal(SkeletonCloset.WARDROBE_AT)
	assert_vector(leg[leg.size() - 1]).is_equal(SkeletonCloset.DOOR_SPOT)
	assert_vector(SkeletonCloset.leg(Vector2(3300, 2520))[0]).is_equal(Vector2(3300, 2520))
	# The door spot is clear of the front door's gate and its reach.
	assert_float(SkeletonCloset.DOOR_SPOT.distance_to(SkeletonCloset.FRONT_DOOR)) \
		.is_greater(SkeletonCloset.DOOR_REACH)


func test_the_quest_survives_a_save_at_every_stage() -> void:
	var texts: Array[String] = [SaveCodec.encode(_data)]
	_start()
	texts.append(SaveCodec.encode(_data))
	_outfit()
	_data.set_flag(SkeletonCloset.DRESSED, true)
	texts.append(SaveCodec.encode(_data))
	SkeletonCloset.arrive(_rules, SkeletonCloset.MAKEOVER)
	texts.append(SaveCodec.encode(_data))
	_rules.notify(O.TALK, SkeletonCloset.MORTIMER_GALA)
	texts.append(SaveCodec.encode(_data))
	for text: String in texts:
		var back: SaveData = SaveCodec.decode(text).data
		assert_str(SaveCodec.encode(back)).is_equal(text)
	var dressed: SaveData = SaveCodec.decode(texts[2]).data
	assert_int(SkeletonCloset.stage(dressed)).is_equal(SkeletonCloset.GALA_STAGE)
	assert_bool(SkeletonCloset.dressed(dressed)).is_true()
	assert_bool(SkeletonCloset.has_outfit(dressed)).is_true()
	var inside: SaveData = SaveCodec.decode(texts[3]).data
	assert_int(SkeletonCloset.stage(inside)).is_equal(SkeletonCloset.REUNION_STAGE)
	assert_str(String(SkeletonCloset.route(inside))).is_equal("makeover")
	var done: SaveData = SaveCodec.decode(texts[4]).data
	assert_bool(SkeletonCloset.is_done(done)).is_true()
	assert_bool(done.key_items.has(SkeletonCloset.DINNER_BELL)).is_true()


func test_f1_has_a_slider_for_every_value() -> void:
	var by_key: Dictionary = {}
	for p: TuningParam in TuningParams.slice4():
		by_key[p.key] = p
	for k: String in ["quest_minigames/carry_speed_mult", "quest_minigames/waltz_beat",
			"quest_minigames/waltz_window", "quest_minigames/waltz_hits",
			"quest_minigames/follow_speed", "quest_minigames/follow_wait_distance"]:
		assert_bool(by_key.has(k)).override_failure_message(k).is_true()
	assert_bool((by_key["quest_minigames/waltz_hits"] as TuningParam).is_int).is_true()


func test_the_sliders_write_the_live_values_and_print_them() -> void:
	var tuning: Node = auto_free(preload("res://src/autoload/tuning.gd").new())
	tuning.load_all()
	var x: Dictionary = TuningParams.extra_from(tuning)
	var by_key: Dictionary = {}
	for p: TuningParam in TuningParams.slice4():
		by_key[p.key] = p
	var g: GlobalTuning = tuning.get(&"globals")
	var m: MatchupTable = tuning.get(&"matchups")
	TuningParams.write(by_key["quest_minigames/carry_speed_mult"], g, m, 0.5, {}, x)
	TuningParams.write(by_key["quest_minigames/waltz_hits"], g, m, 5.6, {}, x)
	var q: QuestMinigameTuning = tuning.get(&"quest_minigames") as QuestMinigameTuning
	assert_float(q.carry_speed_mult).is_equal(0.5)
	assert_int(q.waltz_hits).is_equal(6)
	var text: String = TuningParams.print_text(g, m, {}, x)
	assert_str(text).contains("carry_speed_mult = 0.5")
	assert_str(text).contains("waltz_beat = 0.75")
	assert_str(text).contains("waltz_hits = 6")
