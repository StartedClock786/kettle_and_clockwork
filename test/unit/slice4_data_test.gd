extends GdUnitTestSuite
## Slice 4 chunk 0: the new tuning resources load with the plan's defaults
## (sections 4.1, 4.6, 4.8 and 4.9); the cache catalog (4.2), hero spot
## catalog (4.7) and camp residents (4.3) hold the plan's rows; QuestDef
## validates the new start conditions and objective types.

const CITADEL_SCENE: String = "res://scenes/regions/citadel/citadel.tscn"

var _tuning: Node


func before_test() -> void:
	_tuning = auto_free(load("res://src/autoload/tuning.gd").new())
	_tuning.load_all()


# --- tuning defaults ---

func test_every_new_resource_loads_and_the_live_tuning_has_them() -> void:
	var live: Node = Engine.get_main_loop().root.get_node_or_null("Tuning")
	for key: StringName in [&"day_night", &"flare", &"quest_minigames", &"ame1",
			&"brassbottom", &"caches", &"hero_spots", &"camp_residents"]:
		assert_object(_tuning.get(key)).override_failure_message(key).is_not_null()
		assert_object(live.get(key)).override_failure_message(key).is_not_null()


func test_day_night_defaults() -> void:
	var t: DayNightTuning = _tuning.day_night
	assert_that(t.night_tint).is_equal(Color(0.42, 0.45, 0.62))
	assert_that(t.dark_street_tint).is_equal(Color(0.20, 0.22, 0.32))
	assert_that(t.dark_zone_tint).is_equal(Color(0.08, 0.08, 0.12))
	assert_float(t.hero_light_radius).is_equal(220.0)
	assert_float(t.crier_call_radius).is_equal(400.0)


func test_flare_defaults() -> void:
	var f: FlareTuning = _tuning.flare
	assert_float(f.flare_hold).is_equal(0.5)
	assert_float(f.speed).is_equal(360.0)
	assert_float(f.max_range).is_equal(320.0)
	assert_float(f.burst_radius).is_equal(120.0)
	assert_float(f.burst_damage).is_equal(6.0)
	assert_float(f.scare_time).is_equal(1.5)
	assert_float(f.cloud_burn_time).is_equal(6.0)
	assert_float(f.light_radius).is_equal(200.0)
	assert_float(f.light_time).is_equal(4.0)
	assert_float(f.ignite_radius).is_equal(120.0)
	assert_float(f.prototype_cooldown).is_equal(1.0)


func test_quest_minigame_defaults() -> void:
	var q: QuestMinigameTuning = _tuning.quest_minigames
	assert_float(q.pending_time).is_equal(4.0)
	assert_float(q.pending_stand_hp).is_equal(0.5)
	assert_float(q.coffin_cart_radius).is_equal(32.0)
	var down: Array = Array(q.clip_down)
	assert_int(down.size()).is_equal(4)
	for i: int in 4:
		assert_float(down[i]).is_equal_approx([3.0, 2.5, 3.5, 2.8][i], 0.0001)
	assert_float(q.clip_up).is_equal(1.6)
	assert_float(q.applause_max).is_equal(100.0)
	assert_int(q.chain_min).is_equal(3)
	assert_float(q.chain_bonus).is_equal(8.0)
	assert_float(q.heavy_kill_bonus).is_equal(10.0)
	assert_float(q.no_hit_bonus).is_equal(5.0)
	assert_float(q.no_hit_period).is_equal(10.0)
	assert_float(q.kill_bonus).is_equal(4.0)
	assert_float(q.drain_delay).is_equal(3.0)
	assert_float(q.drain_rate).is_equal(4.0)
	assert_float(q.rose_threshold).is_equal(60.0)
	assert_float(q.rose_interval).is_equal(6.0)
	assert_float(q.rose_heal).is_equal(10.0)
	assert_float(q.rose_drop_radius).is_equal(200.0)
	assert_float(q.cabbage_threshold).is_equal(25.0)
	assert_float(q.follow_speed).is_equal(120.0)
	assert_float(q.follow_wait_distance).is_equal(400.0)
	assert_float(q.warden_snuff_time).is_equal(1.5)
	assert_float(q.carry_speed_mult).is_equal(0.6)


func test_ame1_defaults() -> void:
	var a: Ame1Stats = _tuning.ame1
	assert_float(a.max_hp).is_equal(420.0)
	assert_float(a.move_speed).is_equal(70.0)
	assert_float(a.sweep_arc_deg).is_equal(150.0)
	assert_float(a.sweep_radius).is_equal(90.0)
	assert_float(a.sweep_telegraph).is_equal(0.7)
	assert_float(a.sweep_damage).is_equal(20.0)
	assert_float(a.refile_time).is_equal(2.0)
	assert_int(a.guard_count).is_equal(2)
	assert_float(a.guard_interval).is_equal(12.0)
	assert_float(a.file_time).is_equal(3.0)
	assert_float(a.file_damage_taken_mult).is_equal(1.5)


func test_brassbottom_defaults() -> void:
	var b: BrassbottomStats = _tuning.brassbottom
	assert_float(b.max_hp).is_equal(600.0)
	assert_float(b.move_speed).is_equal(40.0)
	assert_float(b.chop_telegraph).is_equal(1.0)
	assert_float(b.chop_length).is_equal(140.0)
	assert_float(b.chop_damage).is_equal(30.0)
	assert_float(b.stuck_time).is_equal(1.5)
	assert_float(b.stuck_damage_taken_mult).is_equal(1.5)
	assert_float(b.cleave_arc_deg).is_equal(180.0)
	assert_float(b.cleave_radius).is_equal(100.0)
	assert_float(b.cleave_telegraph).is_equal(0.8)
	assert_float(b.cleave_damage).is_equal(20.0)
	assert_float(b.stagger_time).is_equal(1.5)
	assert_float(b.salute_time).is_equal(0.6)


func test_tuning_copies_are_private() -> void:
	var other: Node = auto_free(load("res://src/autoload/tuning.gd").new())
	other.load_all()
	_tuning.flare.burst_radius = 999.0
	_tuning.caches.caches[0].district = &"nowhere"
	assert_float(other.flare.burst_radius).is_equal(120.0)
	assert_str(String(other.caches.caches[0].district)).is_equal("wharf")


# --- caches (section 4.2) ---

func test_the_cache_catalog_is_valid() -> void:
	assert_array(Array(_tuning.caches.validate())).is_empty()


func test_24_caches_21_receipts_14_by_day_7_by_night_and_3_cores() -> void:
	var cat: CacheCatalog = _tuning.caches
	assert_int(cat.caches.size()).is_equal(24)
	var receipts: Array[CacheDef] = cat.receipts()
	assert_int(receipts.size()).is_equal(21)
	var night: int = 0
	for c: CacheDef in receipts:
		assert_int(c.phase).is_not_equal(CacheDef.Phase.BOTH)
		if c.phase == CacheDef.Phase.NIGHT:
			night += 1
	assert_int(night).is_equal(7)
	var cores: Array[StringName] = []
	for c: CacheDef in cat.caches:
		if c.contents == CacheDef.Contents.CORE:
			cores.append(c.cache_id)
	assert_array(cores).contains_exactly_in_any_order(
			[&"behind_the_falls", &"hedge_maze_heart", &"tally_gears"])


func test_caches_per_district_follow_the_plan() -> void:
	var want: Dictionary = {&"wharf": 5, &"bakers_row": 4, &"garrison_steps": 4,
		&"bureau_terrace": 3, &"gilded_heights": 3, &"outer_ward": 3, &"keep": 2}
	var cat: CacheCatalog = _tuning.caches
	for d: StringName in want:
		assert_int(cat.in_district(d).size()).override_failure_message(d).is_equal(want[d])


func test_six_caches_are_in_gag_shops() -> void:
	var shops: Array[String] = []
	for c: CacheDef in _tuning.caches.caches:
		if c.interior != "":
			shops.append(c.interior)
	assert_array(shops).contains_exactly_in_any_order(["The Leaky Ledger",
		"Previously Confiscated Hats", "Madame Fortuna's Futures", "Dents In & Out",
		"The Ministry of Queues", "The Croquet Club"])


func test_every_catalogued_cache_is_placed_once_outdoors_or_in_its_gag_shop() -> void:
	# Chunk 17 placed the 8 new spots: 2 outdoors, 6 inside their gag shops.
	var placed: Dictionary = _scene_cache_ids()
	var reserved: int = 0
	var shops: int = 0
	for c: CacheDef in _tuning.caches.caches:
		if not c.new_spot:
			reserved += 1
		if c.interior == "":
			assert_bool(placed.has(c.cache_id)).override_failure_message(c.cache_id).is_true()
			continue
		shops += 1
		assert_bool(placed.has(c.cache_id)).override_failure_message(c.cache_id).is_false()
		var shop: String = "res://scenes/regions/citadel/interiors/%s.tscn" % c.cache_id
		var text: String = FileAccess.get_file_as_string(shop)
		assert_str(text).override_failure_message(shop).contains("cache_id = &\"%s\"" % c.cache_id)
		assert_str(text).contains("text = \"%s\"" % c.interior)
	assert_int(reserved).is_equal(16)
	assert_int(shops).is_equal(6)


## Every cache_id a CacheSpot holds in the Citadel scene (read as text, so
## the test does not build the whole region).
func _scene_cache_ids() -> Dictionary:
	var ids: Dictionary = {}
	var text: String = FileAccess.get_file_as_string(CITADEL_SCENE)
	var re := RegEx.create_from_string("cache_id = &\"([a-z0-9_]+)\"")
	for m: RegExMatch in re.search_all(text):
		ids[StringName(m.get_string(1))] = true
	return ids


func test_validate_finds_bad_caches() -> void:
	var cat := CacheCatalog.new()
	var a := CacheDef.new()
	a.cache_id = &"a"
	a.district = &"wharf"
	var dup := CacheDef.new()
	dup.cache_id = &"a"
	dup.district = &"moon"
	var empty := CacheDef.new()
	empty.district = &"keep"
	cat.caches = [a, dup, empty]
	var errors: PackedStringArray = cat.validate()
	assert_int(errors.size()).is_equal(3)


# --- hero spots (section 4.7) ---

func test_the_hero_spot_catalog_is_valid() -> void:
	assert_array(Array(_tuning.hero_spots.validate())).is_empty()


func test_eight_spots_two_per_hero_or_move() -> void:
	var cat: HeroSpotCatalog = _tuning.hero_spots
	assert_int(cat.spots.size()).is_equal(8)
	for hero: StringName in [&"duelist", &"engineer", &"necromancer", &"gunslinger"]:
		assert_int(cat.for_hero(hero).size()).override_failure_message(hero).is_equal(2)
	for s: HeroSpotDef in cat.for_hero(&"gunslinger"):
		assert_str(String(s.move)).is_equal("flare_round")
		assert_bool(s.base_move).is_false()


func test_spot_rewards_are_four_cores_two_shortcuts_two_gags() -> void:
	var count: Dictionary = {}
	var flags: Array[StringName] = []
	for s: HeroSpotDef in _tuning.hero_spots.spots:
		count[s.reward] = int(count.get(s.reward, 0)) + 1
		if s.reward == HeroSpotDef.Reward.SHORTCUT:
			flags.append(s.shortcut_flag)
	assert_int(count[HeroSpotDef.Reward.CORE]).is_equal(4)
	assert_int(count[HeroSpotDef.Reward.SHORTCUT]).is_equal(2)
	assert_int(count[HeroSpotDef.Reward.GAG]).is_equal(2)
	assert_array(flags).contains_exactly_in_any_order([&"shortcut_postern", &"shortcut_hedge_gate"])


func test_the_bakers_row_alley_is_a_flare_spot() -> void:
	var s: HeroSpotDef = _tuning.hero_spots.get_def(&"flare_bakers_alley")
	assert_object(s).is_not_null()
	assert_str(String(s.district)).is_equal("bakers_row")
	assert_str(String(s.open_flag())).is_equal("spot_flare_bakers_alley")


func test_spots_are_not_caches() -> void:
	for s: HeroSpotDef in _tuning.hero_spots.spots:
		assert_object(_tuning.caches.get_def(s.spot_id)).is_null()


func test_hero_spot_validate_finds_problems() -> void:
	var cat := HeroSpotCatalog.new()
	var s := HeroSpotDef.new()
	s.spot_id = &"x"
	s.district = &"wharf"
	s.reward = HeroSpotDef.Reward.SHORTCUT
	cat.spots = [s]
	# No hero or move, and a shortcut without a flag.
	assert_int(cat.validate().size()).is_equal(2)


# --- camp residents (section 4.3) ---

func test_the_camp_resident_catalog_is_valid_and_complete() -> void:
	var cat: CampResidentCatalog = _tuning.camp_residents
	assert_array(Array(cat.validate())).is_empty()
	assert_array(cat.ids()).contains_exactly([&"ivy", &"hero_34", &"mortimer", &"florian",
		&"ame1_intern", &"horace", &"gus_lantern", &"bell_hammer", &"the_refund", &"agnes"])


func test_resident_conditions_and_phases() -> void:
	var cat: CampResidentCatalog = _tuning.camp_residents
	assert_array(cat.get_def(&"ivy").requires_quests_done).is_equal([&"quest_collateral"])
	assert_int(cat.get_def(&"mortimer").phase).is_equal(CampResidentDef.Phase.NIGHT)
	assert_int(cat.get_def(&"gus_lantern").phase).is_equal(CampResidentDef.Phase.NIGHT)
	assert_int(cat.get_def(&"florian").phase).is_equal(CampResidentDef.Phase.DAY)
	assert_array(cat.get_def(&"ame1_intern").requires_flags) \
			.is_equal([&"choice_death_and_taxes_intern"])
	assert_array(cat.get_def(&"the_refund").requires_flags).is_equal([&"receipts_complete"])
	assert_array(cat.get_def(&"the_refund").requires_quests_done).is_empty()


func test_a_resident_without_a_condition_is_invalid() -> void:
	var cat := CampResidentCatalog.new()
	var r := CampResidentDef.new()
	r.resident_id = &"squatter"
	cat.residents = [r]
	assert_int(cat.validate().size()).is_equal(1)


# --- QuestDef additions (section 3 rules 2 and 3) ---

func _stage(o: QuestStageDef.Objective, target: StringName = &"t") -> QuestStageDef:
	var s := QuestStageDef.new()
	s.objective = o
	s.target_id = target
	s.short_text = "Do it."
	return s


func _quest(stages: Array[QuestStageDef]) -> QuestDef:
	var q := QuestDef.new()
	q.quest_id = &"q"
	q.display_name = "Q"
	q.stages = stages
	return q


func test_the_new_objectives_come_after_the_old_ones() -> void:
	# Saved .tres files store the enum as a number; the six old ones keep theirs.
	assert_int(QuestStageDef.Objective.FLAG).is_equal(5)
	assert_int(QuestStageDef.Objective.HAVE_ALL).is_equal(6)
	assert_int(QuestStageDef.Objective.COUNT).is_equal(7)


func test_have_all_needs_items_not_a_target() -> void:
	var s := _stage(QuestStageDef.Objective.HAVE_ALL, &"")
	assert_array(Array(_quest([s]).validate())).is_not_empty()
	s.target_items = [&"cabbage", &"jam", &"trapdoor_key"]
	assert_array(Array(_quest([s]).validate())).is_empty()


func test_have_all_items_count_as_held_for_later_stages() -> void:
	var have := _stage(QuestStageDef.Objective.HAVE_ALL, &"")
	have.target_items = [&"cabbage"]
	var show := _stage(QuestStageDef.Objective.TALK, &"dimble")
	show.take_items = [&"cabbage"]
	assert_array(Array(_quest([have, show]).validate())).is_empty()


func test_count_needs_a_counter_and_a_target_count() -> void:
	var s := _stage(QuestStageDef.Objective.COUNT, &"lamps_lit")
	assert_array(Array(_quest([s]).validate())).is_not_empty()
	s.target_count = 8
	assert_array(Array(_quest([s]).validate())).is_empty()
	s.target_id = &""
	assert_array(Array(_quest([s]).validate())).is_not_empty()


func test_start_conditions_default_to_none() -> void:
	assert_object(QuestDef.new().start_conditions).is_null()
	assert_bool(QuestStartConditions.new().is_empty()).is_true()
	var c := QuestStartConditions.new()
	c.phase = QuestStartConditions.PhaseRule.NIGHT
	assert_bool(c.is_empty()).is_false()


func test_an_unknown_kill_rule_is_invalid() -> void:
	var q := _quest([_stage(QuestStageDef.Objective.TALK, &"nell")])
	q.start_conditions = QuestStartConditions.new()
	q.start_conditions.kill_rule = &"tobin_tagged"
	assert_array(Array(q.validate())).is_empty()
	q.start_conditions.kill_rule = &"bob"
	assert_array(Array(q.validate())).is_not_empty()


func test_every_existing_quest_is_still_valid() -> void:
	var catalog: Resource = load("res://src/data/quest_catalog.tres")
	for q: QuestDef in catalog.get(&"quests"):
		assert_array(Array(q.validate([&"brute", &"gunslinger", &"vampire"]))) \
				.override_failure_message(String(q.quest_id)).is_empty()
