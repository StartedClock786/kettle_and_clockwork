extends GdUnitTestSuite
## Slice 4 chunk 3 (plan section 3 rule 2, section 2): QuestGate. Every
## start condition kind (flag, hero, stand-in hero, upgrades, boss, phase,
## kill rule) blocks a start until it holds; stand-ins count as recruited
## but never join the roster; Pretend active changes only the hero checks
## read.

const Reason := QuestGate.Reason


static func _def(cond: QuestStartConditions) -> QuestDef:
	var d := QuestDef.new()
	d.quest_id = &"q"
	d.display_name = "Q"
	d.start_conditions = cond
	return d


func _gate(data: SaveData = null) -> QuestGate:
	return QuestGate.new(data if data != null else SaveData.new())


func test_no_conditions_always_start() -> void:
	var g := _gate()
	assert_bool(g.can_start(_def(null))).is_true()
	assert_bool(g.can_start(_def(QuestStartConditions.new()))).is_true()
	assert_bool(QuestStartConditions.new().is_empty()).is_true()


func test_a_null_quest_cannot_start() -> void:
	assert_bool(_gate().can_start(null)).is_false()


func test_flags_must_all_be_set() -> void:
	var c := QuestStartConditions.new()
	c.flags = [&"a", &"b"]
	var g := _gate()
	assert_array(g.failing(_def(c))).is_equal([Reason.FLAG])
	g.data.set_flag(&"a", true)
	assert_bool(g.can_start(_def(c))).is_false()
	g.data.set_flag(&"b", true)
	assert_bool(g.can_start(_def(c))).is_true()


func test_a_hero_condition_needs_the_hero_recruited() -> void:
	var c := QuestStartConditions.new()
	c.heroes = [&"vampire"]
	var g := _gate()
	assert_array(g.failing(_def(c))).is_equal([Reason.HERO])
	g.data.roster.append(&"vampire")
	assert_bool(g.can_start(_def(c))).is_true()


func test_a_stand_in_counts_as_recruited_but_not_in_the_roster() -> void:
	var c := QuestStartConditions.new()
	c.heroes = [&"duelist"]
	var g := _gate()
	assert_bool(g.can_start(_def(c))).is_false()
	g.data.set_flag(QuestGate.standin_flag(&"duelist"), true)
	assert_bool(g.can_start(_def(c))).is_true()
	assert_bool(g.is_recruited(&"duelist")).is_true()
	assert_bool(g.is_standin(&"duelist")).is_true()
	assert_array(g.data.roster).not_contains([&"duelist"])


func test_a_stand_in_flag_does_nothing_for_a_starter_hero() -> void:
	var g := _gate()
	g.data.set_flag(QuestGate.standin_flag(&"vampire"), true)
	assert_bool(g.is_recruited(&"vampire")).is_false()


func test_the_stand_in_flag_name() -> void:
	assert_str(String(QuestGate.standin_flag(&"engineer"))).is_equal("standin_engineer")
	assert_array(QuestGate.STANDIN_HEROES).is_equal([&"duelist", &"engineer", &"necromancer"])


func test_every_listed_upgrade_must_be_owned() -> void:
	var c := QuestStartConditions.new()
	c.upgrades_owned = [&"gs_ricochet_2", &"gs_heavy_rounds"]
	var g := _gate()
	g.data.upgrades_owned = [&"gs_ricochet_2"]
	assert_array(g.failing(_def(c))).is_equal([Reason.UPGRADE])
	g.data.upgrades_owned.append(&"gs_heavy_rounds")
	assert_bool(g.can_start(_def(c))).is_true()


func test_the_boss_condition_reads_the_tax_collectors_flag() -> void:
	var c := QuestStartConditions.new()
	c.boss_defeated = true
	var g := _gate()
	assert_array(g.failing(_def(c))).is_equal([Reason.BOSS])
	g.data.set_flag(&"boss_tax_collector_defeated", true)
	assert_bool(g.can_start(_def(c))).is_true()
	assert_bool(g.boss_beaten()).is_true()


func test_the_phase_condition() -> void:
	var night := QuestStartConditions.new()
	night.phase = QuestStartConditions.PhaseRule.NIGHT
	var day := QuestStartConditions.new()
	day.phase = QuestStartConditions.PhaseRule.DAY
	var g := _gate()
	assert_bool(g.can_start(_def(day))).is_true()
	assert_array(g.failing(_def(night))).is_equal([Reason.PHASE])
	g.data.time_phase = SaveData.PHASE_NIGHT
	assert_bool(g.can_start(_def(night))).is_true()
	assert_bool(g.can_start(_def(day))).is_false()


func test_the_tobin_kill_rule_needs_a_tagged_kill() -> void:
	var c := QuestStartConditions.new()
	c.kill_rule = &"tobin_tagged"
	var g := _gate()
	assert_array(g.failing(_def(c))).is_equal([Reason.KILL_RULE])
	g.data.region(&"citadel").tobin_kill = 34
	assert_bool(g.can_start(_def(c))).is_true()


func test_an_unknown_kill_rule_never_holds() -> void:
	assert_bool(_gate().kill_rule_holds(&"nonsense")).is_false()
	assert_bool(_gate().kill_rule_holds(&"")).is_true()


func test_every_failing_condition_is_listed_in_order() -> void:
	var c := QuestStartConditions.new()
	c.flags = [&"f"]
	c.heroes = [&"necromancer"]
	c.upgrades_owned = [&"u"]
	c.boss_defeated = true
	c.phase = QuestStartConditions.PhaseRule.NIGHT
	c.kill_rule = &"tobin_tagged"
	assert_array(_gate().failing(_def(c))).is_equal(
		[Reason.FLAG, Reason.HERO, Reason.UPGRADE, Reason.BOSS, Reason.PHASE, Reason.KILL_RULE])


func test_pretend_active_cycles_and_reads_instead_of_the_real_hero() -> void:
	var g := _gate()
	assert_str(String(g.active_hero(&"brute"))).is_equal("brute")
	assert_str(String(g.cycle_pretend())).is_equal("duelist")
	assert_str(String(g.active_hero(&"brute"))).is_equal("duelist")
	assert_str(String(g.cycle_pretend())).is_equal("engineer")
	assert_str(String(g.cycle_pretend())).is_equal("necromancer")
	assert_str(String(g.cycle_pretend())).is_equal("")
	assert_str(String(g.active_hero(&"gunslinger"))).is_equal("gunslinger")


func test_pretend_active_changes_nothing_in_the_save() -> void:
	var data := SaveData.new()
	var before: String = SaveCodec.encode(data)
	var g := _gate(data)
	g.cycle_pretend()
	assert_array(data.roster).is_equal(SaveData.STARTER_HEROES)
	assert_array(data.party).is_equal(SaveData.STARTER_HEROES)
	assert_bool(data.flag(QuestGate.standin_flag(&"duelist"))).is_false()
	assert_str(SaveCodec.encode(data)).is_equal(before)
