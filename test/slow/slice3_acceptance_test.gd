extends "res://test/slow/main_path_driver.gd"
## Slice 3 chunk 20 (plan section 6, chunk 20): a Slice 2 end-of-slice save
## continues into the Citadel with everything kept. The main-path runs that were
## here are Slice 4's main path since its chunk 8 (the three stamp quests), so
## they live in slice4_acceptance_test.gd (Slice 4 chunk 19); the driver both
## share is main_path_driver.gd.


# --- migration (plan chunk 20: a Slice 2 end-of-slice save continues) ---

## Continue at the Test Field Campfire, out through its gate to camp,
## through camp's kettle pad into the Citadel, a stop and a stamp: the next
## save is version 2 and holds every Slice 2 value. Gates are stepped on and
## talks opened by placement here (the main path walks them).
func test_a_slice2_save_continues_into_the_citadel_with_everything_kept() -> void:
	SaveStoreTestHelper.write_raw(_dir.path_join("save_slot_1.json"),
		FileAccess.get_file_as_string(SaveFixture.SLICE2_V1_SAVE))
	var slice2: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveFixture.SLICE2_V1_SAVE))
	assert_bool(_gs.continue_game()).is_true()
	_router.start_game()
	# Continue lands at the Slice 2 save's respawn: the Test Field Campfire.
	assert_str(String(_router.current_scene_id)).is_equal(String(WorldMap.TEST_FIELD))
	assert_array(_p().party_ids()).is_equal([&"brute", &"gunslinger"] as Array[StringName])
	# Out through the Test Field's gate to camp, and through camp's kettle pad
	# (now the Gilded Citadel) into the city.
	await _through(_region().get_node("WestGate") as RegionGate)
	assert_str(String(_router.current_scene_id)).is_equal(String(WorldMap.CAMP))
	assert_array(_campfire_items(&"camp")).is_equal(["Rest", "Party", "Ledger"])
	await _through(_region().get_node("KettleDoor") as RegionGate)
	assert_str(String(_router.current_scene_id)).is_equal(String(WorldMap.CITADEL))
	await _physics(2)
	# Slice 3 progress on top of it: a carriage stop and a stamp.
	await _talk_placed(_region().carriage_stop(&"citadel_wharf").coachman())
	(_region().get_node("TuningPanel") as TuningPanel).add_stamp()
	assert_bool(_gs.is_stop_unlocked(&"citadel_wharf")).is_true()
	assert_array(_gs.data.stamps).is_equal([&"debug_1"] as Array[StringName])
	assert_int(_gs.save()).is_equal(OK)
	# The file is the current version and every Slice 2 value is still in it.
	var file: Dictionary = _file()
	assert_int(int(file["version"])).is_equal(SaveData.VERSION)
	# Version 4 adds an empty purse; every Slice 2 wallet value is kept.
	assert_int(int(file["wallet"]["coins"])).is_equal(0)
	for key: String in slice2["wallet"]:
		assert_that(file["wallet"][key]).override_failure_message("wallet." + key) \
			.is_equal(slice2["wallet"][key])
	assert_array(file["upgrades_owned"]).is_equal(slice2["upgrades_owned"])
	# Every Slice 2 region value is kept (Slice 4 adds keys of its own).
	for region_id: String in slice2["regions"]:
		for key: String in slice2["regions"][region_id]:
			assert_that(file["regions"][region_id][key]) \
				.override_failure_message("%s.%s" % [region_id, key]) \
				.is_equal(slice2["regions"][region_id][key])
	for flag: String in slice2["flags"]:
		assert_bool(bool(file["flags"][flag])).override_failure_message(flag) \
			.is_equal(bool(slice2["flags"][flag]))
	assert_array(file["campfires_discovered"]).contains(slice2["campfires_discovered"])
	assert_str(String(file["respawn_campfire"])).is_equal("field")
	assert_array(file["roster"]).is_equal(["brute", "gunslinger"])
	assert_array(file["party"]).is_equal(["brute", "gunslinger"])
	assert_array(file["carriage_stops_unlocked"]).contains(["camp", "citadel_wharf"])
	assert_array(file["districts_visited"]).contains(["wharf"])
	# And Continue restores it to the letter.
	var saved: Dictionary = SaveCodec.to_dict(_gs.data)
	var again: Node = _new_game_state()
	assert_bool(again.continue_game()).is_true()
	assert_object(SaveCodec.to_dict(again.data)).is_equal(saved)
	assert_int(again.region(WorldMap.TEST_FIELD).kill_count).is_equal(93)
	assert_bool(again.region(WorldMap.TEST_FIELD).runner_caught).is_true()
	again.queue_free()
