extends GdUnitTestSuite
## Slice 3 chunk 8 (plan section 4.8, section 3 rule 2): QuestRules. Each
## objective type completes its stage; stages run in order; a quest starts on
## its first stage's objective; rewards (Cores, Shards, key items, stamps,
## a recruit) are paid exactly once, also across a save and reload; FLAG and
## COLLECT stages already met complete at once; dialogue's advance starts or
## completes a stage through here; the Errands lines.

const O := QuestStageDef.Objective


static func stage(objective: QuestStageDef.Objective, target: StringName,
		text: String = "Do it.") -> QuestStageDef:
	var s := QuestStageDef.new()
	s.objective = objective
	s.target_id = target
	s.short_text = text
	return s


static func quest(id: StringName, stages: Array[QuestStageDef],
		p_name: String = "") -> QuestDef:
	var d := QuestDef.new()
	d.quest_id = id
	d.display_name = p_name if p_name != "" else String(id).capitalize()
	d.stages = stages
	return d


func _rules(defs: Array[QuestDef], data: SaveData = null) -> QuestRules:
	return QuestRules.new(data if data != null else SaveData.new(), defs)


## A three-stage quest: talk, reach, talk; the last pays 2 Cores and 5 Shards.
func _errand() -> QuestDef:
	var last := stage(O.TALK, &"clerk", "Bring it back.")
	last.reward_cores = 2
	last.reward_shards = 5
	return quest(&"errand", [stage(O.TALK, &"clerk", "Ask."),
		stage(O.REACH, &"shelf", "Fetch it."), last])


# --- objectives ---

@warning_ignore("unused_parameter")
func test_each_objective_type_completes_its_stage(objective: int, target: String,
		test_parameters := [[0, "npc"], [1, "area"], [2, "cluster"], [3, "item"],
		[4, "boss"], [5, "flag"]]) -> void:
	var r := _rules([quest(&"q", [stage(O.TALK, &"giver"),
		stage(objective as QuestStageDef.Objective, StringName(target)), stage(O.TALK, &"giver")])])
	r.notify(O.TALK, &"giver")
	assert_int(r.state.stage(&"q")).is_equal(1)
	assert_int(r.notify(objective as QuestStageDef.Objective, StringName(target))).is_equal(1)
	assert_int(r.state.stage(&"q")).is_equal(2)


func test_the_wrong_target_or_type_completes_nothing() -> void:
	var r := _rules([_errand()])
	r.notify(O.TALK, &"clerk")
	assert_int(r.notify(O.REACH, &"other_shelf")).is_equal(0)
	assert_int(r.notify(O.TALK, &"shelf")).is_equal(0)
	assert_int(r.state.stage(&"errand")).is_equal(1)


func test_a_quest_starts_on_its_first_stages_objective_only() -> void:
	var r := _rules([_errand()])
	assert_int(r.notify(O.REACH, &"shelf")).is_equal(0)
	assert_bool(r.state.is_started(&"errand")).is_false()
	assert_int(r.notify(O.TALK, &"clerk")).is_equal(1)
	assert_bool(r.state.is_active(&"errand")).is_true()
	assert_int(r.state.stage(&"errand")).is_equal(1)


func test_stages_run_in_order() -> void:
	var r := _rules([_errand()])
	r.notify(O.TALK, &"clerk")
	# Talking to the clerk again is stage 2's objective, not stage 1's.
	assert_int(r.notify(O.TALK, &"clerk")).is_equal(0)
	assert_int(r.state.stage(&"errand")).is_equal(1)
	r.notify(O.REACH, &"shelf")
	assert_int(r.state.stage(&"errand")).is_equal(2)
	r.notify(O.TALK, &"clerk")
	assert_bool(r.state.is_done(&"errand")).is_true()


func test_completing_emits_stage_and_quest_signals() -> void:
	var r := _rules([_errand()])
	var got: Array = []
	r.stage_completed.connect(func(id: StringName, i: int) -> void: got.append([id, i]))
	r.quest_completed.connect(func(id: StringName) -> void: got.append([id]))
	r.notify(O.TALK, &"clerk")
	r.notify(O.REACH, &"shelf")
	r.notify(O.TALK, &"clerk")
	assert_array(got).is_equal([[&"errand", 0], [&"errand", 1], [&"errand", 2], [&"errand"]])


func test_a_done_quest_ignores_every_event() -> void:
	var r := _rules([_errand()])
	r.notify(O.TALK, &"clerk")
	r.notify(O.REACH, &"shelf")
	r.notify(O.TALK, &"clerk")
	assert_int(r.notify(O.TALK, &"clerk")).is_equal(0)
	assert_int(r.notify(O.REACH, &"shelf")).is_equal(0)
	assert_dict(r.data.quests).is_equal({&"errand": {"stage": 3, "done": true}})


func test_one_event_advances_every_quest_waiting_for_it() -> void:
	var r := _rules([quest(&"a", [stage(O.TALK, &"x"), stage(O.CLEAR, &"7")]),
		quest(&"b", [stage(O.TALK, &"y"), stage(O.CLEAR, &"7")])])
	r.notify(O.TALK, &"x")
	r.notify(O.TALK, &"y")
	assert_int(r.notify(O.CLEAR, &"7")).is_equal(2)
	assert_bool(r.state.is_done(&"a")).is_true()
	assert_bool(r.state.is_done(&"b")).is_true()


func test_a_saved_quest_unknown_to_the_catalog_is_kept_and_ignored() -> void:
	var data := SaveData.new()
	data.quests[&"future_quest"] = {"stage": 1, "done": false}
	var r := _rules([_errand()], data)
	r.notify(O.TALK, &"clerk")
	assert_dict(data.quests[&"future_quest"]).is_equal({"stage": 1, "done": false})
	assert_array(r.errand_lines()).is_equal(["Errand: Fetch it."])


# --- rewards ---

func test_rewards_are_paid_when_their_stage_completes_and_only_once() -> void:
	var r := _rules([_errand()])
	var paid: Array = []
	r.paid.connect(func(c: int, s: int) -> void: paid.append([c, s]))
	r.notify(O.TALK, &"clerk")
	r.notify(O.REACH, &"shelf")
	assert_int(r.data.wallet.cores).is_equal(0)
	r.notify(O.TALK, &"clerk")
	r.notify(O.TALK, &"clerk")
	r.notify(O.TALK, &"clerk")
	assert_int(r.data.wallet.cores).is_equal(2)
	assert_int(r.data.wallet.shards).is_equal(5)
	assert_array(paid).is_equal([[2, 5]])


func test_rewards_are_paid_once_across_a_save_and_reload() -> void:
	var r := _rules([_errand()])
	r.notify(O.TALK, &"clerk")
	r.notify(O.REACH, &"shelf")
	r.notify(O.TALK, &"clerk")
	var loaded: SaveData = SaveCodec.decode(SaveCodec.encode(r.data)).data
	var again := _rules([_errand()], loaded)
	again.notify(O.TALK, &"clerk")
	again.notify(O.REACH, &"shelf")
	again.notify(O.TALK, &"clerk")
	assert_bool(again.advance(&"errand")).is_false()
	assert_int(loaded.wallet.cores).is_equal(2)
	assert_int(loaded.wallet.shards).is_equal(5)


func test_a_reload_mid_quest_carries_on_from_the_saved_stage() -> void:
	var r := _rules([_errand()])
	r.notify(O.TALK, &"clerk")
	var loaded: SaveData = SaveCodec.decode(SaveCodec.encode(r.data)).data
	var again := _rules([_errand()], loaded)
	assert_int(again.state.stage(&"errand")).is_equal(1)
	again.notify(O.REACH, &"shelf")
	again.notify(O.TALK, &"clerk")
	assert_int(loaded.wallet.cores).is_equal(2)


func test_key_items_are_given_and_taken() -> void:
	var fetch := stage(O.REACH, &"shelf")
	fetch.give_items = [&"kettle"]
	var back := stage(O.TALK, &"clerk")
	back.take_items = [&"kettle"]
	var r := _rules([quest(&"q", [stage(O.TALK, &"clerk"), fetch, back])])
	r.notify(O.TALK, &"clerk")
	assert_array(r.data.key_items).is_empty()
	r.notify(O.REACH, &"shelf")
	assert_array(r.data.key_items).is_equal([&"kettle"])
	r.notify(O.TALK, &"clerk")
	assert_array(r.data.key_items).is_empty()


func test_a_held_item_is_not_given_twice() -> void:
	var give := stage(O.TALK, &"a")
	give.give_items = [&"slip"]
	var data := SaveData.new()
	data.key_items = [&"slip"]
	_rules([quest(&"q", [give])], data).notify(O.TALK, &"a")
	assert_array(data.key_items).is_equal([&"slip"])


func test_the_recruit_reward_adds_the_hero_to_the_roster_once() -> void:
	var free := stage(O.TALK, &"vampire")
	free.recruit_hero = &"vampire"
	var r := _rules([quest(&"rescue", [free])])
	var got: Array[StringName] = []
	r.hero_recruited.connect(func(id: StringName) -> void: got.append(id))
	r.notify(O.TALK, &"vampire")
	assert_array(r.data.roster).is_equal([&"brute", &"gunslinger", &"vampire"])
	assert_array(got).is_equal([&"vampire"])
	r.notify(O.TALK, &"vampire")
	assert_array(r.data.roster).has_size(3)


func test_an_unknown_or_recruited_hero_is_not_added_again() -> void:
	var a := stage(O.TALK, &"x")
	a.recruit_hero = &"minotaur"
	var b := stage(O.TALK, &"y")
	b.recruit_hero = &"brute"
	var r := _rules([quest(&"q1", [a]), quest(&"q2", [b])])
	r.notify(O.TALK, &"x")
	r.notify(O.TALK, &"y")
	assert_array(r.data.roster).is_equal([&"brute", &"gunslinger"])


func test_a_stamp_reward_goes_on_the_slip_only_while_it_has_room() -> void:
	var data := SaveData.new()
	var defs: Array[QuestDef] = []
	for i: int in 4:
		var s := stage(O.TALK, StringName("notary_%d" % i))
		s.reward_stamp = StringName("notary_%d" % i)
		defs.append(quest(StringName("q%d" % i), [s]))
	var r := _rules(defs, data)
	for i: int in 4:
		r.notify(O.TALK, StringName("notary_%d" % i))
	assert_array(data.stamps).is_equal([&"notary_0", &"notary_1", &"notary_2"])


func test_a_source_stamps_only_once() -> void:
	# Chunk 12: the rule lives in StampBook; QuestRules.give_stamp is its
	# instance entry point (the static helper of chunk 8 is gone).
	var data := SaveData.new()
	var r := _rules([], data)
	assert_bool(r.give_stamp(&"baker")).is_true()
	assert_bool(r.give_stamp(&"baker")).is_false()
	assert_array(data.stamps).is_equal([&"baker"])


func test_a_stamp_emits_stamped_with_the_count() -> void:
	var r := _rules([])
	var got: Array = []
	r.stamped.connect(func(src: StringName, n: int) -> void: got.append([src, n]))
	r.give_stamp(&"a")
	r.give_stamp(&"a")
	r.give_stamp(&"b")
	assert_array(got).is_equal([[&"a", 1], [&"b", 2]])


func test_the_flags_a_stamp_raises_are_flag_events() -> void:
	# The first stamp issues the slip, the third fills it: both move a quest
	# waiting on those flags, from a stamp reward or a direct stamp.
	var issued := stage(O.FLAG, StampBook.ISSUED_FLAG, "Get a slip.")
	issued.give_items = [StampBook.SLIP]
	var full := stage(O.FLAG, StampBook.FULL_FLAG, "Fill it.")
	var show := stage(O.TALK, &"clerk", "Show it.")
	var notary := stage(O.TALK, &"notary", "Stamp.")
	notary.reward_stamp = &"notary"
	var data := SaveData.new()
	var r := _rules([quest(&"appt", [issued, full, show]), quest(&"n", [notary])], data)
	r.notify(O.TALK, &"notary")
	assert_int(r.state.stage(&"appt")).is_equal(1)
	assert_array(data.key_items).is_equal([StampBook.SLIP])
	r.give_stamp(&"x")
	assert_int(r.state.stage(&"appt")).is_equal(1)
	r.give_stamp(&"y")
	assert_int(r.state.stage(&"appt")).is_equal(2)


func test_completing_sets_the_stages_flags() -> void:
	var s := stage(O.TALK, &"miller")
	s.set_flags = [&"mill_wheel_stopped"]
	var r := _rules([quest(&"q", [s])])
	r.notify(O.TALK, &"miller")
	assert_bool(r.data.flag(&"mill_wheel_stopped")).is_true()


func test_completing_clears_the_stages_clear_flags_without_an_event() -> void:
	var data := SaveData.new()
	data.set_flag(&"mill_wheel_stopped", true)
	var s := stage(O.TALK, &"count")
	s.clear_flags = [&"mill_wheel_stopped"]
	var r := _rules([quest(&"q", [s]),
		quest(&"other", [stage(O.FLAG, &"mill_wheel_stopped")])], data)
	r.notify(O.TALK, &"count")
	assert_bool(r.data.flag(&"mill_wheel_stopped")).is_false()
	assert_bool(r.state.is_done(&"q")).is_true()
	# Clearing a flag is not a FLAG event: the other quest did not start.
	assert_int(r.state.stage(&"other")).is_equal(-1)


# --- chained and already-met stages ---

func test_a_flag_set_by_one_quest_completes_anothers_flag_stage() -> void:
	var miller := stage(O.TALK, &"miller")
	miller.set_flags = [&"mill_wheel_stopped"]
	var r := _rules([quest(&"a", [miller]),
		quest(&"b", [stage(O.TALK, &"vampire"), stage(O.FLAG, &"mill_wheel_stopped"),
			stage(O.TALK, &"vampire")])])
	r.notify(O.TALK, &"vampire")
	assert_int(r.notify(O.TALK, &"miller")).is_equal(2)
	assert_int(r.state.stage(&"b")).is_equal(2)


func test_a_flag_stage_already_met_completes_when_it_becomes_current() -> void:
	var data := SaveData.new()
	data.set_flag(&"gate_open", true)
	var r := _rules([quest(&"q", [stage(O.TALK, &"a"), stage(O.FLAG, &"gate_open"),
		stage(O.TALK, &"b")])], data)
	assert_int(r.notify(O.TALK, &"a")).is_equal(2)
	assert_int(r.state.stage(&"q")).is_equal(2)


func test_a_collect_stage_completes_on_an_item_given_or_already_held() -> void:
	var give := stage(O.TALK, &"a")
	give.give_items = [&"slip"]
	var r := _rules([quest(&"giver", [give]),
		quest(&"wants", [stage(O.TALK, &"b"), stage(O.COLLECT, &"slip"), stage(O.TALK, &"b")])])
	r.notify(O.TALK, &"b")
	r.notify(O.TALK, &"a")
	assert_int(r.state.stage(&"wants")).is_equal(2)
	var held := SaveData.new()
	held.key_items = [&"slip"]
	var r2 := _rules([quest(&"wants", [stage(O.TALK, &"b"), stage(O.COLLECT, &"slip"),
		stage(O.TALK, &"b")])], held)
	r2.notify(O.TALK, &"b")
	assert_int(r2.state.stage(&"wants")).is_equal(2)


# --- dialogue's advance ---

func test_advance_starts_a_quest_at_stage_zero_and_pays_nothing() -> void:
	var first := stage(O.TALK, &"clerk")
	first.reward_cores = 3
	var r := _rules([quest(&"q", [first, stage(O.TALK, &"clerk")])])
	assert_bool(r.advance(&"q")).is_true()
	assert_int(r.state.stage(&"q")).is_equal(0)
	assert_int(r.data.wallet.cores).is_equal(0)


func test_advance_completes_the_current_stage_and_pays_it() -> void:
	var first := stage(O.REACH, &"shelf")
	first.reward_cores = 3
	var r := _rules([quest(&"q", [first, stage(O.TALK, &"clerk")])])
	r.advance(&"q")
	assert_bool(r.advance(&"q")).is_true()
	assert_int(r.state.stage(&"q")).is_equal(1)
	assert_int(r.data.wallet.cores).is_equal(3)


func test_advance_ignores_unknown_and_done_quests() -> void:
	var r := _rules([quest(&"q", [stage(O.TALK, &"a")])])
	assert_bool(r.advance(&"nope")).is_false()
	assert_dict(r.data.quests).is_empty()
	r.notify(O.TALK, &"a")
	assert_bool(r.advance(&"q")).is_false()


# --- Errands ---

func test_errands_show_one_line_per_active_quest_in_start_order() -> void:
	var r := _rules([_errand(), quest(&"other", [stage(O.TALK, &"x", "Say hello."),
		stage(O.CLEAR, &"3", "Clear the yard.")], "Other Errand")])
	assert_array(r.errand_lines()).is_equal([QuestRules.NO_ERRANDS])
	r.notify(O.TALK, &"x")
	r.notify(O.TALK, &"clerk")
	assert_array(r.errand_lines()).is_equal(["Other Errand: Clear the yard.", "Errand: Fetch it."])
	r.notify(O.REACH, &"shelf")
	assert_array(r.errand_lines()).is_equal(["Other Errand: Clear the yard.", "Errand: Bring it back."])
	r.notify(O.CLEAR, &"3")
	assert_array(r.errand_lines()).is_equal(["Errand: Bring it back."])


func test_errands_list_the_key_items_held() -> void:
	var data := SaveData.new()
	data.key_items = [&"appointment_slip", &"foreclosure_seal"]
	assert_array(_rules([], data).errand_lines()).is_equal(
		["Key items: Appointment Slip, Foreclosure Seal"])


# --- the catalog ---

func test_the_catalog_loads_and_every_quest_in_it_is_valid() -> void:
	var catalog: QuestCatalog = load("res://src/data/quest_catalog.tres") as QuestCatalog
	assert_object(catalog).is_not_null()
	assert_array(catalog.quests).is_not_empty()
	for d: QuestDef in catalog.quests:
		assert_array(Array(d.validate(SaveData.HERO_IDS))).override_failure_message(
			"%s: %s" % [d.quest_id, d.validate(SaveData.HERO_IDS)]).is_empty()


func test_the_lab_errand_has_three_stages_and_pays_one_core() -> void:
	var d: QuestDef = (load("res://src/data/quest_catalog.tres") as QuestCatalog) \
		.quest(&"quest_lab_errand")
	assert_object(d).is_not_null()
	assert_int(d.stages.size()).is_equal(3)
	var r := _rules([d])
	r.notify(O.TALK, &"lab_clerk")
	r.notify(O.REACH, &"lab_shelf")
	assert_array(r.data.key_items).is_equal([&"lab_kettle"])
	r.notify(O.TALK, &"lab_clerk")
	assert_bool(r.state.is_done(&"quest_lab_errand")).is_true()
	assert_array(r.data.key_items).is_empty()
	assert_int(r.data.wallet.cores).is_equal(1)
	assert_bool(r.data.flag(&"lab_errand_done")).is_true()


func test_quest_progress_round_trips_in_the_save() -> void:
	var r := _rules([_errand()])
	r.notify(O.TALK, &"clerk")
	r.data.key_items = [&"appointment_slip"]
	var loaded: SaveData = SaveCodec.decode(SaveCodec.encode(r.data)).data
	assert_dict(loaded.quests).is_equal({&"errand": {"stage": 1, "done": false}})
	assert_array(loaded.key_items).is_equal([&"appointment_slip"])


# --- the F2 line ---

func test_the_f2_line_lists_active_quest_stages_or_nothing() -> void:
	var r := _rules([_errand(), quest(&"other", [stage(O.TALK, &"x")])])
	assert_str(DebugReadout.quests_line(r)).is_empty()
	r.notify(O.TALK, &"clerk")
	assert_str(DebugReadout.quests_line(r)).is_equal("Quests: errand 2/3")
	r.notify(O.TALK, &"x")
	assert_str(DebugReadout.quests_line(r)).is_equal("Quests: errand 2/3")
	assert_str(DebugReadout.quests_line(null)).is_empty()
