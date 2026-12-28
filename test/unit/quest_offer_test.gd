extends GdUnitTestSuite
## Who has a "?" over their head (Slice 5.5 plan section 2 row 17): the pure
## rule, [method QuestRules.offers], and the real catalog's givers.

const H := preload("res://test/unit/quest_rules_test.gd")
const O := QuestStageDef.Objective
## Everyone who gives a marked quest, and that quest.
const GIVERS: Dictionary = {
	&"tax_clerk": &"quest_appointment",
	&"edmund": &"quest_collateral",
	&"reaper": &"quest_death_and_taxes",
	&"florian": &"quest_en_garde",
	&"dossie": &"quest_heritage_tour",
	&"nell": &"quest_kill_34",
	&"gus": &"quest_light_tax",
	&"dimble": &"quest_off_with_his_head",
	&"horace": &"quest_over_quota",
	&"pettibone": &"quest_overtime",
	&"pendleworth": &"quest_pending_deceased",
	&"ambrose": &"quest_small_favour_1",
	&"agnes": &"quest_structurally_unsound",
}


func _catalog() -> Array[QuestDef]:
	return (load("res://src/data/quest_catalog.tres") as QuestCatalog).quests


## A save on which every start condition of [param d] holds.
func _ready_for(d: QuestDef) -> SaveData:
	var data := SaveData.new()
	var c: QuestStartConditions = d.start_conditions
	if c == null:
		return data
	for f: StringName in c.flags:
		data.set_flag(f, true)
	for h: StringName in c.heroes:
		data.set_flag(QuestGate.standin_flag(h), true)
	for u: StringName in c.upgrades_owned:
		data.upgrades_owned.append(u)
	if c.boss_defeated:
		data.set_flag(QuestGate.BOSS_FLAG, true)
	if c.phase == QuestStartConditions.PhaseRule.NIGHT:
		data.time_phase = SaveData.PHASE_NIGHT
	if c.kill_rule == QuestGate.KILL_TOBIN:
		var r := RegionState.new()
		r.tobin_kill = 34
		data.regions[&"citadel"] = r
	return data


func test_every_giver_offers_their_quest_until_it_starts() -> void:
	for npc: StringName in GIVERS:
		var d: QuestDef = QuestRules.new(null, _catalog()).def(GIVERS[npc])
		var rules := QuestRules.new(_ready_for(d), _catalog())
		assert_bool(rules.offers(npc)).override_failure_message("%s has no mark" % npc).is_true()
		rules.advance(d.quest_id)
		assert_bool(rules.offers(npc)).override_failure_message("%s keeps it" % npc).is_false()


func test_a_quest_that_cannot_start_yet_has_no_mark() -> void:
	var rules := QuestRules.new(null, _catalog())
	for npc: StringName in GIVERS:
		if rules.def(GIVERS[npc]).start_conditions != null \
				and not rules.can_start(GIVERS[npc]):
			assert_bool(rules.offers(npc)).override_failure_message(npc).is_false()
	for npc: StringName in [&"nell", &"gus", &"florian", &"pettibone"]:
		assert_bool(rules.offers(npc)).override_failure_message(npc).is_false()


func test_the_falls_and_the_wardrobe_give_nothing_away() -> void:
	for id: StringName in [&"quest_vampire_rescue", &"quest_skeleton_closet"]:
		var d: QuestDef = QuestRules.new(null, _catalog()).def(id)
		var rules := QuestRules.new(_ready_for(d), _catalog())
		assert_bool(rules.can_start(id)).is_true()
		assert_str(String(d.giver())).is_not_empty()
		assert_bool(rules.offers(d.giver())).is_false()


## A later region's quest must be put in the list above or marked as unmarked.
func test_every_quest_a_talk_starts_is_accounted_for() -> void:
	for d: QuestDef in _catalog():
		if d.giver() == &"" or d.unmarked or String(d.quest_id).begins_with("quest_lab_"):
			continue
		assert_that(GIVERS.get(d.giver())).is_equal(d.quest_id)


func test_someone_later_in_a_quest_has_no_mark() -> void:
	var rules := QuestRules.new(null, _catalog())
	for npc: StringName in [&"miller", &"bridge_keeper", &"ward_matron", &"ivy", &"nobody", &""]:
		assert_bool(rules.offers(npc)).override_failure_message(npc).is_false()


func test_the_mark_comes_back_for_the_next_quest() -> void:
	var second: QuestDef = H.quest(&"b", [H.stage(O.TALK, &"clerk")])
	second.start_conditions = QuestStartConditions.new()
	second.start_conditions.flags = [&"a_done"]
	var rules := QuestRules.new(null, [H.quest(&"a", [H.stage(O.TALK, &"clerk")]), second])
	assert_bool(rules.offers(&"clerk")).is_true()
	rules.notify(O.TALK, &"clerk")
	assert_bool(rules.offers(&"clerk")).is_false()
	rules.data.set_flag(&"a_done", true)
	assert_bool(rules.offers(&"clerk")).is_true()
