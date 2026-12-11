extends GdUnitTestSuite
## Slice 3 chunk 14 (plan section 4.12, section 3 rule 2): the Foreclosed
## Bridge quest from the real catalog, run through QuestRules. The Seal is
## taken and the bridge's flag set only by quest data, only once, and only
## when the Bridge-Keeper is talked to while the Seal is held.

const O := QuestStageDef.Objective
const QUEST: StringName = &"quest_bridge_seal"

var _data: SaveData
var _rules: QuestRules


func before_test() -> void:
	_data = SaveData.new()
	var catalog: QuestCatalog = load("res://src/data/quest_catalog.tres") as QuestCatalog
	_rules = QuestRules.new(_data, catalog.quests)


func _give_seal() -> void:
	_data.key_items.append(BossArena.SEAL)
	_rules.notify(O.COLLECT, BossArena.SEAL)


func test_the_catalog_has_the_bridge_quest() -> void:
	var catalog: QuestCatalog = load("res://src/data/quest_catalog.tres") as QuestCatalog
	var d: QuestDef = catalog.quest(QUEST)
	assert_object(d).is_not_null()
	assert_str(d.display_name).is_equal("The Foreclosed Bridge")
	assert_array(Array(d.validate(SaveData.HERO_IDS))).is_empty()
	assert_int(d.stages.size()).is_equal(2)
	assert_int(d.stages[0].objective).is_equal(O.COLLECT)
	assert_str(String(d.stages[0].target_id)).is_equal("foreclosure_seal")
	assert_int(d.stages[1].objective).is_equal(O.TALK)
	assert_str(String(d.stages[1].target_id)).is_equal(String(BridgeKeeper.NPC_ID))
	assert_str(String(BridgeKeeper.QUEST)).is_equal(String(QUEST))
	# It pays nothing: the bridge is the reward.
	for s: QuestStageDef in d.stages:
		assert_int(s.reward_cores + s.reward_shards).is_equal(0)
		assert_str(String(s.reward_stamp)).is_empty()
		assert_str(String(s.recruit_hero)).is_empty()
		assert_array(Array(s.give_items)).is_empty()


func test_talking_to_the_keeper_without_the_seal_does_nothing() -> void:
	assert_int(_rules.notify(O.TALK, BridgeKeeper.NPC_ID)).is_equal(0)
	assert_int(_rules.state.stage(QUEST)).is_equal(-1)
	assert_bool(_data.flag(Drawbridge.CITADEL_FLAG)).is_false()


func test_the_seal_starts_the_quest_at_the_keeper_stage() -> void:
	_give_seal()
	assert_int(_rules.state.stage(QUEST)).is_equal(1)
	assert_bool(_rules.state.is_done(QUEST)).is_false()
	assert_array(Array(_rules.errand_lines())).contains([
		"The Foreclosed Bridge: Take the Foreclosure Seal to the Bridge-Keeper at Floodgate Wharf."])


func test_the_keeper_takes_the_seal_and_sets_the_flag_once() -> void:
	_give_seal()
	assert_int(_rules.notify(O.TALK, BridgeKeeper.NPC_ID)).is_equal(1)
	assert_bool(_data.key_items.has(BossArena.SEAL)).is_false()
	assert_bool(_data.flag(Drawbridge.CITADEL_FLAG)).is_true()
	assert_bool(_rules.state.is_done(QUEST)).is_true()
	# Done for good: another talk and another Seal change nothing.
	_data.key_items.append(BossArena.SEAL)
	assert_int(_rules.notify(O.COLLECT, BossArena.SEAL)).is_equal(0)
	assert_int(_rules.notify(O.TALK, BridgeKeeper.NPC_ID)).is_equal(0)
	assert_bool(_data.key_items.has(BossArena.SEAL)).is_true()


func test_the_quest_is_paid_once_across_a_save_and_reload() -> void:
	_give_seal()
	_rules.notify(O.TALK, BridgeKeeper.NPC_ID)
	var codec := SaveCodec.new()
	var back: SaveData = codec.decode(codec.encode(_data)).data
	var catalog: QuestCatalog = load("res://src/data/quest_catalog.tres") as QuestCatalog
	var again := QuestRules.new(back, catalog.quests)
	back.key_items.append(BossArena.SEAL)
	again.notify(O.COLLECT, BossArena.SEAL)
	assert_int(again.notify(O.TALK, BridgeKeeper.NPC_ID)).is_equal(0)
	assert_bool(back.key_items.has(BossArena.SEAL)).is_true()
	assert_bool(back.flag(Drawbridge.CITADEL_FLAG)).is_true()


func test_dialogue_starting_the_quest_with_the_seal_held_moves_it_to_the_keeper() -> void:
	# The keeper's dialogue starts an unstarted quest when the Seal is held
	# (a Seal from a save older than the quest); the talk then completes it.
	_data.key_items.append(BossArena.SEAL)
	assert_bool(_rules.advance(QUEST)).is_true()
	assert_int(_rules.state.stage(QUEST)).is_equal(1)
	assert_bool(_data.key_items.has(BossArena.SEAL)).is_true()
	_rules.notify(O.TALK, BridgeKeeper.NPC_ID)
	assert_bool(_data.flag(Drawbridge.CITADEL_FLAG)).is_true()
	assert_bool(_data.key_items.has(BossArena.SEAL)).is_false()


func test_dialogue_starting_the_quest_without_the_seal_takes_nothing() -> void:
	assert_bool(_rules.advance(QUEST)).is_true()
	assert_int(_rules.state.stage(QUEST)).is_equal(0)
	assert_bool(_data.flag(Drawbridge.CITADEL_FLAG)).is_false()
