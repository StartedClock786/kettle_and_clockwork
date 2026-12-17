extends GdUnitTestSuite
## Slice 4 chunk 9 (plan section 4.8 quest 4, "MilitiaLog"): who is Zealot
## Militia (a counted, non-garlic Walker placed in tiers 3 to 6, never a
## quest enemy), which kill is Tobin (the first militia kill at or past 34,
## or the next one after F1 Tag Tobin now; once only), what is saved (his
## kill number and the credited hero) and the quest's name.

const TIERS: Array[StringName] = [&"garrison_steps", &"bureau_terrace", &"gilded_heights", &"outer_ward"]
const NOT_TIERS: Array[StringName] = [&"wharf", &"bakers_row", &"keep", &""]


func test_militia_is_a_counted_non_garlic_walker_in_tiers_3_to_6() -> void:
	assert_array(MilitiaLog.DISTRICTS).is_equal(TIERS)
	for d: StringName in TIERS:
		assert_bool(MilitiaLog.is_militia(&"walker", 0, false, true, d)) \
			.override_failure_message(String(d)).is_true()
	for d: StringName in NOT_TIERS:
		assert_bool(MilitiaLog.is_militia(&"walker", 0, false, true, d)) \
			.override_failure_message(String(d)).is_false()


func test_garlic_walkers_are_not_militia() -> void:
	for kind: int in [GarlicRules.Kind.RING, GarlicRules.Kind.BULLETS, GarlicRules.Kind.CENSER]:
		assert_bool(MilitiaLog.is_militia(&"walker", kind, false, true, &"garrison_steps")).is_false()


func test_quest_enemies_and_uncounted_enemies_are_not_militia() -> void:
	assert_bool(MilitiaLog.is_militia(&"walker", 0, true, true, &"garrison_steps")).is_false()
	assert_bool(MilitiaLog.is_militia(&"walker", 0, true, false, &"garrison_steps")).is_false()
	assert_bool(MilitiaLog.is_militia(&"walker", 0, false, false, &"garrison_steps")).is_false()


func test_other_bases_are_not_militia() -> void:
	for id: StringName in [&"shielded", &"shooter", &"heavy", &"flyer", &"digger",
			&"garlic_censer_monk", &"clockwork_sentry", &"loot_runner"]:
		assert_bool(MilitiaLog.is_militia(id, 0, false, true, &"garrison_steps")) \
			.override_failure_message(String(id)).is_false()


func test_tobin_is_the_first_militia_kill_at_or_past_34() -> void:
	assert_int(MilitiaLog.TOBIN_FROM).is_equal(34)
	assert_bool(MilitiaLog.is_tobin(1, false)).is_false()
	assert_bool(MilitiaLog.is_tobin(33, false)).is_false()
	assert_bool(MilitiaLog.is_tobin(34, false)).is_true()
	assert_bool(MilitiaLog.is_tobin(35, false)).is_true()
	assert_bool(MilitiaLog.is_tobin(120, false)).is_true()
	# Only one Tobin.
	assert_bool(MilitiaLog.is_tobin(34, true)).is_false()
	assert_bool(MilitiaLog.is_tobin(50, true)).is_false()


func test_forced_tags_the_next_militia_kill_whatever_its_number() -> void:
	assert_bool(MilitiaLog.is_tobin(1, false, true)).is_true()
	assert_bool(MilitiaLog.is_tobin(33, false, true)).is_true()
	assert_bool(MilitiaLog.is_tobin(5, true, true)).is_false()
	assert_bool(MilitiaLog.is_tobin(0, false, true)).is_false()


func test_record_saves_the_kill_number_and_hero_once() -> void:
	var r := RegionState.new(&"citadel")
	assert_bool(MilitiaLog.record(r, 33, &"brute")).is_false()
	assert_int(r.tobin_kill).is_equal(0)
	assert_str(String(r.tobin_hero)).is_empty()
	assert_bool(MilitiaLog.record(r, 37, &"vampire")).is_true()
	assert_int(r.tobin_kill).is_equal(37)
	assert_str(String(r.tobin_hero)).is_equal("vampire")
	# Later kills change nothing, forced or not.
	assert_bool(MilitiaLog.record(r, 38, &"brute")).is_false()
	assert_bool(MilitiaLog.record(r, 39, &"gunslinger", true)).is_false()
	assert_int(r.tobin_kill).is_equal(37)
	assert_str(String(r.tobin_hero)).is_equal("vampire")
	assert_bool(MilitiaLog.record(null, 40, &"brute")).is_false()


func test_record_forced_below_34() -> void:
	var r := RegionState.new(&"citadel")
	assert_bool(MilitiaLog.record(r, 12, &"gunslinger", true)).is_true()
	assert_int(r.tobin_kill).is_equal(12)
	assert_str(String(r.tobin_hero)).is_equal("gunslinger")


func test_reads_from_the_save_and_the_title_carries_his_number() -> void:
	var data := SaveData.new()
	assert_int(MilitiaLog.tobin_kill(data)).is_equal(0)
	assert_str(String(MilitiaLog.tobin_hero(data))).is_empty()
	assert_int(MilitiaLog.tobin_kill(null)).is_equal(0)
	assert_str(MilitiaLog.title(0)).is_equal("Kill #34")
	data.region(&"citadel").tobin_kill = 41
	data.region(&"citadel").tobin_hero = &"brute"
	assert_int(MilitiaLog.tobin_kill(data)).is_equal(41)
	assert_str(String(MilitiaLog.tobin_hero(data))).is_equal("brute")
	assert_str(MilitiaLog.title(41)).is_equal("Kill #41")
	assert_str(MilitiaLog.title(34)).is_equal("Kill #34")


func test_the_hero_is_read_only_with_a_kill_on_record() -> void:
	var data := SaveData.new()
	data.region(&"citadel").tobin_hero = &"brute"
	assert_str(String(MilitiaLog.tobin_hero(data))).is_empty()


func test_the_f2_line_shows_tobins_number_once_tagged() -> void:
	assert_str(DebugReadout.tobin_line(0)).is_empty()
	assert_str(DebugReadout.tobin_line(37)).is_equal("Tobin: kill #37")
