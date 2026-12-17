extends GdUnitTestSuite
## Slice 4 chunk 12 (plan section 4.8 quest 7, sections 2 and 4.6): *Light
## Tax* from the real catalog, run through QuestRules and [LightTax]. It
## cannot start before all four Gunsmith upgrades; Gus starts it; each
## piece is handed over only by night during the pieces stage and only
## once; the bench's talk counts only with the Gunslinger; the lamps light
## and go out only during the lamps stage (the eighth gives the formula and
## lights the row for good); the prototypes run in the bench and lamps
## stages only; the quest ends only on the Flare Round's purchase (and at
## once if it was bought first); the notice's choice pays nothing; the
## quest survives a save at every stage. Also the chunk's F1 sliders.

const O := QuestStageDef.Objective
const QUEST: StringName = &"quest_light_tax"
## The plan's stages: objective, target, count, Errands line.
const STAGES: Array = [
	[O.TALK, &"gus", 0, "Gus has made everything he knows. The Lamplighters once had a flare round; the Citadel confiscated the formula."],
	[O.HAVE_ALL, &"", 0, "After dark, find the formula's pieces: Old Hettie's flint (Baker's Row), brass casings (Wick & Wax), the confiscated formula (the Half-Sunk Customs House)."],
	[O.TALK, &"gus_bench", 0, "Bring the pieces to Gus's travelling bench on Baker's Row, at night. Bring the Gunslinger."],
	[O.COUNT, &"lamps_lit", 8, "Light all 8 lamp-posts of Baker's Row with the prototype flares (hold E). Lamp Wardens snuff them."],
	[O.FLAG, &"upgrade_gs_flare_round", 0, "Baker's Row is lit. Gus has the formula on his bench: buy the Flare Round from him."],
]
const NIGHT: StringName = DayPhase.NIGHT
const DAY: StringName = DayPhase.DAY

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


func _own_upgrades() -> void:
	for u: StringName in LightTax.GUNSMITH_UPGRADES:
		_data.upgrades_owned.append(u)


## Starts the quest (the four upgrades, then Gus's talk).
func _start() -> void:
	_own_upgrades()
	_rules.notify(O.TALK, LightTax.GUS)


## Gives every piece as the three talks do (by night).
func _pieces() -> void:
	for giver: StringName in [LightTax.HETTIE, LightTax.CHANDLER, LightTax.CLERK]:
		var item: StringName = LightTax.handover_item(_data, giver, NIGHT)
		assert_str(String(item)).override_failure_message(String(giver)).is_not_empty()
		_data.key_items.append(item)
		_rules.notify(O.COLLECT, item)


## To the lamps stage.
func _to_lamps() -> void:
	_start()
	_pieces()
	_rules.notify(O.TALK, LightTax.BENCH)
	assert_int(_stage()).is_equal(LightTax.LAMPS_STAGE)


func test_the_catalog_has_the_quest_as_the_plan_lists_it() -> void:
	var d: QuestDef = _rules.def(QUEST)
	assert_object(d).is_not_null()
	assert_str(d.display_name).is_equal("Light Tax")
	assert_int(d.stages.size()).is_equal(LightTax.STAGE_COUNT)
	for i: int in STAGES.size():
		var s: QuestStageDef = d.stages[i]
		assert_int(s.objective).override_failure_message("stage %d" % i).is_equal(STAGES[i][0])
		assert_str(String(s.target_id)).is_equal(String(STAGES[i][1]))
		assert_int(s.target_count).is_equal(STAGES[i][2])
		assert_str(s.short_text).is_equal(STAGES[i][3])
		assert_int(s.reward_cores).override_failure_message("stage %d" % i).is_equal(0)
		assert_str(String(s.reward_stamp)).is_empty()
	assert_array(d.stages[1].target_items).contains_exactly(LightTax.PIECES)
	assert_array(d.stages[2].take_items).contains_exactly(LightTax.PIECES)
	assert_array(d.stages[3].give_items).contains_exactly([LightTax.FORMULA])
	assert_array(d.stages[3].set_flags).contains_exactly([LightTax.ROW_LIT])
	assert_array(d.start_conditions.upgrades_owned).contains_exactly(LightTax.GUNSMITH_UPGRADES)
	assert_array(d.validate()).is_empty()
	assert_str(String(QuestRules.choice_flag(QUEST, LightTax.PAY))).is_equal("choice_light_tax_paid")


func test_the_quest_cannot_start_before_all_four_upgrades() -> void:
	assert_bool(_rules.can_start(QUEST)).is_false()
	for i: int in 3:
		_data.upgrades_owned.append(LightTax.GUNSMITH_UPGRADES[i])
		assert_bool(_rules.can_start(QUEST)).is_false()
		_rules.notify(O.TALK, LightTax.GUS)
		assert_bool(LightTax.is_started(_data)).is_false()
		assert_bool(LightTax.gus_has_word(_rules)).is_false()
	assert_bool(_rules.advance(QUEST)).is_false()
	_data.upgrades_owned.append(LightTax.GUNSMITH_UPGRADES[3])
	assert_bool(_rules.can_start(QUEST)).is_true()
	assert_bool(LightTax.gus_has_word(_rules)).is_true()
	_rules.notify(O.TALK, LightTax.GUS)
	assert_int(_stage()).is_equal(LightTax.PIECES_STAGE)
	assert_bool(LightTax.gus_has_word(_rules)).is_false()


func test_each_piece_comes_only_by_night_in_the_pieces_stage_and_once() -> void:
	for giver: StringName in LightTax.GIVERS:
		assert_str(String(LightTax.handover_item(_data, giver, NIGHT))).is_empty()
	_start()
	for giver: StringName in LightTax.GIVERS:
		assert_str(String(LightTax.handover_item(_data, giver, DAY))).is_empty()
		var item: StringName = LightTax.handover_item(_data, giver, NIGHT)
		assert_str(String(item)).is_equal(String(LightTax.GIVERS[giver]))
		_data.key_items.append(item)
		assert_str(String(LightTax.handover_item(_data, giver, NIGHT))).is_empty()
	assert_str(String(LightTax.handover_item(_data, &"edmund", NIGHT))).is_empty()


func test_the_pieces_complete_the_stage_in_any_order() -> void:
	var orders: Array = [[0, 1, 2], [2, 1, 0], [1, 2, 0]]
	for order: Array in orders:
		before_test()
		_start()
		for k: int in order:
			assert_int(_stage()).is_equal(LightTax.PIECES_STAGE)
			var item: StringName = LightTax.PIECES[k]
			_data.key_items.append(item)
			_rules.notify(O.COLLECT, item)
		assert_int(_stage()).override_failure_message(str(order)).is_equal(LightTax.BENCH_STAGE)


func test_the_bench_counts_only_with_the_gunslinger_and_takes_the_pieces() -> void:
	_start()
	_pieces()
	assert_str(String(LightTax.bench_event([&"brute", &"vampire"]))).is_empty()
	assert_str(String(LightTax.bench_event([&"brute", &"gunslinger"]))).is_equal("gus_bench")
	_rules.notify(O.TALK, LightTax.bench_event([&"brute"]))
	assert_int(_stage()).is_equal(LightTax.BENCH_STAGE)
	_rules.notify(O.TALK, LightTax.bench_event([&"gunslinger", &"brute"]))
	assert_int(_stage()).is_equal(LightTax.LAMPS_STAGE)
	for item: StringName in LightTax.PIECES:
		assert_bool(_data.key_items.has(item)).is_false()


func test_the_bench_stands_from_the_pieces_through_the_lamps() -> void:
	assert_bool(LightTax.bench_present(_data)).is_false()
	_start()
	assert_bool(LightTax.bench_present(_data)).is_true()
	_pieces()
	assert_bool(LightTax.bench_present(_data)).is_true()
	_rules.notify(O.TALK, LightTax.BENCH)
	assert_bool(LightTax.bench_present(_data)).is_true()
	for i: int in LampRow.COUNT:
		LightTax.light(_rules, i)
	assert_bool(LightTax.bench_present(_data)).is_false()


func test_prototypes_run_only_in_the_bench_and_lamps_stages_on_bakers_row() -> void:
	var row := Vector2(2000, 5800)
	var garrison := Vector2(2000, 5000)
	assert_bool(LightTax.prototype_armed(_data, row)).is_false()
	_start()
	assert_bool(LightTax.prototype_armed(_data, row)).is_false()
	_pieces()
	assert_int(_stage()).is_equal(LightTax.BENCH_STAGE)
	assert_bool(LightTax.prototype_armed(_data, row)).is_true()
	assert_bool(LightTax.prototype_armed(_data, garrison)).is_false()
	_rules.notify(O.TALK, LightTax.BENCH)
	assert_bool(LightTax.prototype_armed(_data, row)).is_true()
	assert_bool(LightTax.prototype_armed(_data, garrison)).is_false()
	for i: int in LampRow.COUNT:
		LightTax.light(_rules, i)
	assert_int(_stage()).is_equal(LightTax.SHELF_STAGE)
	assert_bool(LightTax.prototype_armed(_data, row)).is_false()
	_rules.notify(O.FLAG, LightTax.BOUGHT)
	_data.set_flag(LightTax.BOUGHT, true)
	assert_bool(LightTax.prototype_armed(_data, row)).is_false()


func test_lamps_light_and_go_out_only_during_the_lamps_stage() -> void:
	assert_bool(LightTax.light(_rules, 0)).is_false()
	_start()
	_pieces()
	assert_bool(LightTax.light(_rules, 0)).is_false()
	_rules.notify(O.TALK, LightTax.BENCH)
	assert_bool(LightTax.light(_rules, 0)).is_true()
	assert_bool(LightTax.light(_rules, 0)).is_false()
	assert_bool(LightTax.lamp_lit(_data, 0)).is_true()
	assert_int(_data.counter(LightTax.LAMPS)).is_equal(1)
	assert_bool(LightTax.light(_rules, 5)).is_true()
	assert_int(_data.counter(LightTax.LAMPS)).is_equal(2)
	# A Warden snuffs one; with none standing nothing goes out.
	assert_bool(LightTax.snuff(_rules, 5, 0)).is_false()
	assert_bool(LightTax.snuff(_rules, 5, 2)).is_true()
	assert_bool(LightTax.lamp_lit(_data, 5)).is_false()
	assert_int(_data.counter(LightTax.LAMPS)).is_equal(1)
	assert_bool(LightTax.snuff(_rules, 5, 2)).is_false()
	assert_bool(LightTax.light(_rules, -1)).is_false()
	assert_bool(LightTax.light(_rules, LampRow.COUNT)).is_false()


func test_the_eighth_lamp_gives_the_formula_and_lights_the_row_for_good() -> void:
	_to_lamps()
	for i: int in LampRow.COUNT - 1:
		LightTax.light(_rules, i)
	# Snuffing and relighting does not complete early.
	LightTax.snuff(_rules, 2, 4)
	LightTax.light(_rules, 2)
	assert_int(_stage()).is_equal(LightTax.LAMPS_STAGE)
	assert_bool(_data.key_items.has(LightTax.FORMULA)).is_false()
	assert_bool(LightTax.row_lit(_data)).is_false()
	LightTax.light(_rules, LampRow.COUNT - 1)
	assert_int(_stage()).is_equal(LightTax.SHELF_STAGE)
	assert_bool(_data.key_items.has(LightTax.FORMULA)).is_true()
	assert_bool(LightTax.row_lit(_data)).is_true()
	for i: int in LampRow.COUNT:
		assert_bool(LightTax.lamp_lit(_data, i)).is_true()
	# Nothing can snuff them now.
	assert_bool(LightTax.snuff(_rules, 0, 4)).is_false()
	assert_bool(LightTax.gus_has_word(_rules)).is_true()
	assert_array(_paid).is_empty()


func test_the_quest_ends_only_on_the_purchase() -> void:
	_to_lamps()
	for i: int in LampRow.COUNT:
		LightTax.light(_rules, i)
	for ev: Array in [[O.TALK, LightTax.GUS], [O.TALK, LightTax.BENCH], [O.TALK, LightTax.NOTICE],
			[O.COLLECT, LightTax.FORMULA], [O.FLAG, LightTax.ROW_LIT]]:
		_rules.notify(ev[0], ev[1])
		assert_bool(LightTax.is_done(_data)).override_failure_message(str(ev)).is_false()
	_data.set_flag(LightTax.BOUGHT, true)
	_rules.notify(O.FLAG, LightTax.BOUGHT)
	assert_bool(LightTax.is_done(_data)).is_true()
	assert_bool(LightTax.gus_has_word(_rules)).is_false()
	assert_bool(LightTax.row_lit(_data)).is_true()
	assert_bool(_data.key_items.has(LightTax.FORMULA)).is_true()


func test_a_flare_round_bought_first_ends_the_quest_when_its_stage_comes() -> void:
	_data.set_flag(LightTax.BOUGHT, true)
	_to_lamps()
	for i: int in LampRow.COUNT:
		LightTax.light(_rules, i)
	assert_bool(LightTax.is_done(_data)).is_true()


func test_the_notice_choice_pays_nothing() -> void:
	for option: StringName in LightTax.OPTIONS:
		before_test()
		_to_lamps()
		for i: int in LampRow.COUNT:
			LightTax.light(_rules, i)
		var cores: int = _data.wallet.cores
		var ctx := DialogueContext.make("gunslinger", _data)
		ctx.choose(String(QUEST), String(option), ["paid", "burnt"])
		assert_str(String(LightTax.choice(_data))).is_equal(String(option))
		assert_int(_data.wallet.cores).is_equal(cores)
		assert_int(_stage()).is_equal(LightTax.SHELF_STAGE)
	assert_array(_paid).is_empty()


func test_the_quest_survives_a_save_at_every_stage() -> void:
	var texts: Array[String] = []
	_own_upgrades()
	texts.append(SaveCodec.encode(_data))
	_rules.notify(O.TALK, LightTax.GUS)
	texts.append(SaveCodec.encode(_data))
	_pieces()
	texts.append(SaveCodec.encode(_data))
	_rules.notify(O.TALK, LightTax.BENCH)
	LightTax.light(_rules, 3)
	LightTax.light(_rules, 6)
	texts.append(SaveCodec.encode(_data))
	for i: int in LampRow.COUNT:
		LightTax.light(_rules, i)
	texts.append(SaveCodec.encode(_data))
	for text: String in texts:
		var back: SaveData = SaveCodec.decode(text).data
		assert_str(SaveCodec.encode(back)).is_equal(text)
	var mid: SaveData = SaveCodec.decode(texts[3]).data
	assert_int(LightTax.stage(mid)).is_equal(LightTax.LAMPS_STAGE)
	assert_bool(LightTax.lamp_lit(mid, 3)).is_true()
	assert_bool(LightTax.lamp_lit(mid, 6)).is_true()
	assert_bool(LightTax.lamp_lit(mid, 0)).is_false()
	assert_int(mid.counter(LightTax.LAMPS)).is_equal(2)


func test_the_light_tax_sliders_are_on_the_panel() -> void:
	var keys: Array[String] = []
	for p: TuningParam in TuningParams.slice4():
		keys.append(p.key)
	assert_array(keys).contains(["quest_minigames/warden_snuff_time",
		"quest_minigames/warden_attack_radius", "flare/prototype_cooldown"])
	var t: QuestMinigameTuning = load("res://src/data/quest_minigame_tuning.tres") as QuestMinigameTuning
	assert_float(t.warden_snuff_time).is_equal(1.5)
	assert_float(t.warden_attack_radius).is_equal(60.0)
