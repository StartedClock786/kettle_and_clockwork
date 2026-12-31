extends GdUnitTestSuite
## Slice 4 chunk 0, plan section 4.12: save version 3. The new keys default
## and round-trip; a Slice 3 (version 2) save loads with its stand-in stamps
## swapped for the stamp quests', the notary quests dropped, the phase at day,
## no caches opened, and Horace due if the first poop was seen; a kept
## appointment stays kept; a Slice 2 (version 1) save migrates too.

const SLICE3_V2_SAVE: String = "res://test/fixtures/slice3_save_v2.json"


func _decode(text: String) -> SaveDecodeResult:
	var r: SaveDecodeResult = SaveCodec.decode(text)
	assert_int(r.status).is_equal(SaveDecodeResult.Status.OK)
	return r


func _v2_text() -> String:
	return FileAccess.get_file_as_string(SLICE3_V2_SAVE)


func _v2_root() -> Dictionary:
	return JSON.parse_string(_v2_text())


# Slice 4.5: the current version is 4 (save_v4_test.gd); every version 3 key
# below is still read and written the same way.
func test_the_version_is_four() -> void:
	assert_int(SaveData.VERSION).is_equal(6)
	assert_int(SaveCodec.to_dict(SaveData.new())["version"]).is_equal(6)


func test_new_game_defaults_of_the_new_keys() -> void:
	var d := SaveData.new()
	assert_str(String(d.time_phase)).is_equal("day")
	assert_array(d.caches_opened).is_empty()
	assert_int(d.poops_dropped).is_equal(0)
	assert_dict(d.counters).is_empty()
	assert_int(d.counter(&"lamps_lit")).is_equal(0)
	var r: RegionState = d.region(&"citadel")
	assert_int(r.tobin_kill).is_equal(0)
	assert_str(String(r.tobin_hero)).is_empty()


func test_new_game_lists_are_not_shared_between_saves() -> void:
	var a := SaveData.new()
	var b := SaveData.new()
	a.caches_opened.append(&"mill_race")
	a.set_counter(&"x", 2)
	assert_array(b.caches_opened).is_empty()
	assert_dict(b.counters).is_empty()


func test_round_trip_keeps_every_new_key() -> void:
	var d := SaveData.new()
	d.time_phase = SaveData.PHASE_NIGHT
	d.caches_opened = [&"mill_race", &"tally_gears"]
	d.poops_dropped = 12
	d.set_counter(&"pending_ticket", 9814)
	d.set_counter(&"lamps_lit", 3)
	var r: RegionState = d.region(&"citadel")
	r.tobin_kill = 37
	r.tobin_hero = &"vampire"
	var back: SaveData = _decode(SaveCodec.encode(d)).data
	assert_str(String(back.time_phase)).is_equal("night")
	assert_array(back.caches_opened).is_equal([&"mill_race", &"tally_gears"])
	assert_int(back.poops_dropped).is_equal(12)
	assert_int(back.counter(&"pending_ticket")).is_equal(9814)
	assert_int(back.counter(&"lamps_lit")).is_equal(3)
	assert_bool(back.counters.keys()[0] is StringName).is_true()
	assert_int(back.region(&"citadel").tobin_kill).is_equal(37)
	assert_str(String(back.region(&"citadel").tobin_hero)).is_equal("vampire")
	assert_dict(SaveCodec.to_dict(back)).is_equal(SaveCodec.to_dict(d))


func test_written_counters_hold_whole_numbers() -> void:
	var d := SaveData.new()
	d.set_counter(&"pending_ticket", 9812)
	var text: String = SaveCodec.encode(d)
	assert_str(text).contains("\"pending_ticket\": 9812")
	assert_str(text).not_contains("9812.0")


func test_wrong_values_of_the_new_keys_take_defaults() -> void:
	var back: SaveData = _decode(JSON.stringify({
		"time_phase": "dusk", "caches_opened": "x", "poops_dropped": -3,
		"counters": {"a": "two", "b": 2.0, "": 1, "c": -4},
		"regions": {"citadel": {"tobin_kill": "34", "tobin_hero": "brute"}}})).data
	assert_str(String(back.time_phase)).is_equal("day")
	assert_array(back.caches_opened).is_empty()
	assert_int(back.poops_dropped).is_equal(0)
	assert_dict(back.counters).is_equal({&"b": 2, &"c": 0})
	assert_int(back.region(&"citadel").tobin_kill).is_equal(0)
	assert_str(String(back.region(&"citadel").tobin_hero)).is_empty()


func test_version_seven_is_refused() -> void:
	var r: SaveDecodeResult = SaveCodec.decode("{\"version\": 7}")
	assert_int(r.status).is_equal(SaveDecodeResult.Status.TOO_NEW)
	assert_int(r.file_version).is_equal(7)


# --- migration from Slice 3 (version 2) ---

func test_a_slice3_save_swaps_the_notary_stamps_for_the_quests() -> void:
	var r: SaveDecodeResult = _decode(_v2_text())
	assert_int(r.file_version).is_equal(2)
	assert_array(r.data.stamps).is_equal([&"collateral", &"off_with_his_head"])


func test_a_slice3_save_drops_the_notary_quests_and_keeps_the_others() -> void:
	var d: SaveData = _decode(_v2_text()).data
	assert_dict(d.quests).is_equal({
		&"quest_vampire_rescue": {"stage": 6, "done": true},
		&"quest_appointment": {"stage": 1, "done": false}})


func test_a_slice3_save_gets_the_new_keys() -> void:
	var d: SaveData = _decode(_v2_text()).data
	assert_str(String(d.time_phase)).is_equal("day")
	assert_array(d.caches_opened).is_empty()
	assert_dict(d.counters).is_empty()
	# The first poop was seen: the count starts at 1 and Horace is due.
	assert_int(d.poops_dropped).is_equal(1)
	assert_bool(d.flag(SaveMigration.OVER_QUOTA_DUE_CITADEL)).is_true()
	assert_int(d.region(&"citadel").tobin_kill).is_equal(0)


func test_a_slice3_save_keeps_everything_else() -> void:
	var root: Dictionary = _v2_root()
	var d: SaveData = _decode(_v2_text()).data
	var written: Dictionary = SaveCodec.to_dict(d)
	for key: String in root:
		assert_bool(written.has(key)).override_failure_message(key).is_true()
		if key in ["version", "stamps", "quests", "regions", "flags"]:
			continue
		var round_trip: Variant = JSON.parse_string(JSON.stringify(written[key], "", false))
		if key == "wallet":
			# Version 4 adds the coins; everything else in the wallet is kept.
			assert_int(int(round_trip["coins"])).is_equal(0)
			round_trip.erase("coins")
		assert_str(JSON.stringify(round_trip, "", true)).override_failure_message(key) \
				.is_equal(JSON.stringify(root[key], "", true))
	for flag: String in root["flags"]:
		assert_bool(d.flag(StringName(flag))).override_failure_message(flag) \
				.is_equal(bool(root["flags"][flag]))
	var citadel: RegionState = d.region(&"citadel")
	assert_int(citadel.kill_count).is_equal(57)
	assert_array(citadel.clusters_first_cleared).is_equal([&"wharf_c1", &"wharf_c2", &"garrison_c3"])
	assert_array(citadel.challenges_completed).is_equal([&"citadel_wharf_c1"])
	assert_int(d.wallet.cores).is_equal(5)
	assert_array(d.roster).is_equal([&"brute", &"gunslinger", &"vampire"])


func test_a_slice3_save_without_a_poop_owes_horace_nothing() -> void:
	var root: Dictionary = _v2_root()
	root["flags"]["first_poop_seen"] = false
	var d: SaveData = _decode(JSON.stringify(root)).data
	assert_int(d.poops_dropped).is_equal(0)
	assert_bool(d.flag(SaveMigration.OVER_QUOTA_DUE_CITADEL)).is_false()


func test_horace_is_not_due_again_once_over_quota_has_started() -> void:
	var root: Dictionary = _v2_root()
	root["quests"]["quest_over_quota"] = {"stage": 1, "done": false}
	var d: SaveData = _decode(JSON.stringify(root)).data
	assert_bool(d.flag(SaveMigration.OVER_QUOTA_DUE_CITADEL)).is_false()


func test_a_kept_appointment_stays_kept() -> void:
	var root: Dictionary = _v2_root()
	root["flags"]["appointment_kept"] = true
	root["flags"]["appointment_slip_full"] = true
	root["stamps"] = ["notary_bakers_row", "notary_bureau_terrace", "notary_gilded_heights"]
	root["key_items"] = []
	root["quests"]["quest_appointment"] = {"stage": 2, "done": true}
	var d: SaveData = _decode(JSON.stringify(root)).data
	assert_bool(d.flag(StampBook.KEPT_FLAG)).is_true()
	assert_bool(StampBook.new(d).is_kept()).is_true()
	assert_array(d.stamps).is_equal([&"collateral", &"pending_deceased", &"off_with_his_head"])
	assert_dict(d.quests[&"quest_appointment"]).is_equal({"stage": 2, "done": true})


func test_other_stamp_sources_are_kept_as_they_are() -> void:
	var root: Dictionary = _v2_root()
	root["stamps"] = ["debug_1", "notary_bureau_terrace"]
	var d: SaveData = _decode(JSON.stringify(root)).data
	assert_array(d.stamps).is_equal([&"debug_1", &"pending_deceased"])


func test_a_migrated_save_is_written_back_as_the_current_version() -> void:
	var d: SaveData = _decode(_v2_text()).data
	var written: Dictionary = SaveCodec.to_dict(d)
	assert_int(written["version"]).is_equal(6)
	var again: SaveDecodeResult = _decode(SaveCodec.encode(d))
	assert_int(again.file_version).is_equal(6)
	assert_dict(SaveCodec.to_dict(again.data)).is_equal(written)


func test_a_version3_save_is_not_migrated_again() -> void:
	# A version 3 save holding a notary id (it cannot, but if it did) and a
	# seen first poop with no Horace flag is left exactly as it is.
	var d := SaveData.new()
	d.stamps = [&"notary_bakers_row"]
	d.set_flag(SaveData.FLAG_FIRST_POOP_SEEN, true)
	d.quests[&"quest_notary_bakers_row"] = {"stage": 1, "done": true}
	var back: SaveData = _decode(SaveCodec.encode(d)).data
	assert_array(back.stamps).is_equal([&"notary_bakers_row"])
	assert_bool(back.quests.has(&"quest_notary_bakers_row")).is_true()
	assert_int(back.poops_dropped).is_equal(0)
	assert_bool(back.flag(SaveMigration.OVER_QUOTA_DUE_CITADEL)).is_false()


# --- migration from Slice 2 (version 1) ---

func test_a_slice2_save_migrates_to_the_current_version() -> void:
	var r: SaveDecodeResult = _decode(FileAccess.get_file_as_string(SaveFixture.SLICE2_V1_SAVE))
	assert_int(r.file_version).is_equal(1)
	assert_int(r.data.wallet.cores).is_equal(3)
	assert_int(r.data.region(&"test_field").kill_count).is_equal(93)
	assert_str(String(r.data.time_phase)).is_equal("day")
	assert_int(r.data.poops_dropped).is_equal(1)
	assert_bool(r.data.flag(SaveMigration.OVER_QUOTA_DUE_CITADEL)).is_true()
	assert_int(SaveCodec.to_dict(r.data)["version"]).is_equal(6)
