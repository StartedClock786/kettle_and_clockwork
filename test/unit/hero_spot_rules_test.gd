extends GdUnitTestSuite
## Slice 4 chunk 5 (plan section 4.7): hero spots' pure rules. A spot is open
## to its hero once recruited (or a stand-in) with the move: base moves at
## once, learned ones through their upgrade (a stand-in owns its moves);
## the reward is due once.


func test_spot_flag() -> void:
	assert_str(String(HeroSpotRules.spot_flag(&"flare_bakers_alley"))).is_equal("spot_flare_bakers_alley")
	var def := HeroSpotDef.new()
	def.spot_id = &"x"
	assert_str(String(def.open_flag())).is_equal(String(HeroSpotRules.spot_flag(&"x")))


func test_owns_move() -> void:
	var none: Array[StringName] = []
	var flare: Array[StringName] = [&"gs_flare_round"]
	assert_bool(HeroSpotRules.owns_move(&"parry", true, false, none)).is_true()
	assert_bool(HeroSpotRules.owns_move(&"flare_round", false, false, none)).is_false()
	assert_bool(HeroSpotRules.owns_move(&"flare_round", false, false, flare)).is_true()
	assert_bool(HeroSpotRules.owns_move(&"power_coupling", false, false, flare)).is_false()
	assert_bool(HeroSpotRules.owns_move(&"power_coupling", false, true, none)).is_true()


func test_open_on_a_save() -> void:
	var data := SaveData.new()
	# The Gunslinger is a starter; the flare needs its upgrade.
	assert_bool(HeroSpotRules.open_on(data, &"gunslinger", &"flare_round", false)).is_false()
	data.upgrades_owned.append(&"gs_flare_round")
	assert_bool(HeroSpotRules.open_on(data, &"gunslinger", &"flare_round", false)).is_true()
	# A later hero: not recruited, nothing opens.
	assert_bool(HeroSpotRules.open_on(data, &"duelist", &"parry", true)).is_false()
	assert_bool(HeroSpotRules.open_on(data, &"engineer", &"power_coupling", false)).is_false()
	# Stand-ins open base and learned moves alike.
	data.set_flag(QuestGate.standin_flag(&"duelist"), true)
	data.set_flag(QuestGate.standin_flag(&"engineer"), true)
	assert_bool(HeroSpotRules.open_on(data, &"duelist", &"parry", true)).is_true()
	assert_bool(HeroSpotRules.open_on(data, &"engineer", &"power_coupling", false)).is_true()
	assert_bool(HeroSpotRules.open_on(data, &"necromancer", &"raise_squad", true)).is_false()
	assert_bool(HeroSpotRules.open_on(null, &"duelist", &"parry", true)).is_false()
	assert_bool(HeroSpotRules.open_on(data, &"", &"parry", true)).is_false()


func test_a_real_later_hero_needs_the_upgrade_for_a_learned_move() -> void:
	var data := SaveData.new()
	data.roster.append(&"engineer")
	data.set_flag(QuestGate.standin_flag(&"engineer"), true)
	# In the roster, not a stand-in: no Power Coupling upgrade yet.
	assert_bool(HeroSpotRules.open_on(data, &"engineer", &"power_coupling", false)).is_false()
	assert_bool(HeroSpotRules.open_on(data, &"engineer", &"turret", true)).is_true()


func test_reward_due_once() -> void:
	assert_bool(HeroSpotRules.reward_due(true, true, false)).is_true()
	assert_bool(HeroSpotRules.reward_due(true, true, true)).is_false()
	assert_bool(HeroSpotRules.reward_due(false, true, false)).is_false()
	assert_bool(HeroSpotRules.reward_due(true, false, false)).is_false()


func test_every_catalogued_spots_move_is_base_or_learned_through_an_upgrade_or_a_stand_in() -> void:
	var cat: HeroSpotCatalog = load("res://src/data/hero_spot_catalog.tres") as HeroSpotCatalog
	for def: HeroSpotDef in cat.spots:
		if def.hero == &"gunslinger":
			assert_bool(HeroSpotRules.MOVE_UPGRADES.has(def.move)).override_failure_message(String(def.spot_id)).is_true()
		else:
			assert_bool(QuestGate.STANDIN_HEROES.has(def.hero)).is_true()
