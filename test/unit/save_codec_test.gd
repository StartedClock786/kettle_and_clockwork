extends GdUnitTestSuite
## Slice 2 plan section 4.8: SaveData <-> JSON. Round trip of every field,
## defaults for missing keys, unknown keys ignored, newer versions refused,
## corrupt text reported. Pure: no files.


func assert_same(a: SaveData, b: SaveData) -> void:
	assert_int(b.wallet.shards).is_equal(a.wallet.shards)
	assert_int(b.wallet.cores).is_equal(a.wallet.cores)
	for id: StringName in SaveData.MATERIAL_IDS:
		assert_int(b.wallet.material(id)).is_equal(a.wallet.material(id))
	assert_array(b.upgrades_owned).is_equal(a.upgrades_owned)
	for id: StringName in SaveData.DEFAULT_FLAGS:
		assert_bool(b.flag(id)).override_failure_message(String(id)).is_equal(a.flag(id))
	# Slice 3: flags are an open dictionary; version 2 keys.
	assert_dict(b.flags).is_equal(a.flags)
	assert_array(b.roster).is_equal(a.roster)
	assert_array(b.party).is_equal(a.party)
	assert_dict(b.quests).is_equal(a.quests)
	assert_array(b.key_items).is_equal(a.key_items)
	assert_array(b.stamps).is_equal(a.stamps)
	assert_array(b.carriage_stops_unlocked).is_equal(a.carriage_stops_unlocked)
	assert_array(b.districts_visited).is_equal(a.districts_visited)
	assert_array(b.campfires_discovered).is_equal(a.campfires_discovered)
	assert_str(String(b.respawn_campfire)).is_equal(String(a.respawn_campfire))
	assert_array(b.region_ids()).is_equal(a.region_ids())
	for id: StringName in a.regions:
		var ra: RegionState = a.regions[id]
		var rb: RegionState = b.regions[id]
		assert_str(String(rb.region_id)).is_equal(String(id))
		assert_int(rb.kill_count).is_equal(ra.kill_count)
		assert_int(rb.shards_dropped).is_equal(ra.shards_dropped)
		assert_bool(rb.bark_fired).is_equal(ra.bark_fired)
		assert_bool(rb.runner_caught).is_equal(ra.runner_caught)
		assert_array(rb.clusters_first_cleared).is_equal(ra.clusters_first_cleared)
		assert_array(rb.challenges_completed).is_equal(ra.challenges_completed)


func _decode_ok(text: String) -> SaveData:
	var r: SaveDecodeResult = SaveCodec.decode(text)
	assert_int(r.status).is_equal(SaveDecodeResult.Status.OK)
	return r.data


# --- round trip ---

func test_round_trip_keeps_every_field() -> void:
	var original: SaveData = SaveFixture.full_save()
	assert_same(original, _decode_ok(SaveCodec.encode(original)))


func test_round_trip_of_a_new_game_keeps_defaults() -> void:
	assert_same(SaveData.new(), _decode_ok(SaveCodec.encode(SaveData.new())))


func test_round_trip_keeps_shards_dropped_apart_from_kill_count() -> void:
	var d := SaveData.new()
	d.region(&"test_field").kill_count = 42
	d.region(&"test_field").shards_dropped = 29
	var back: SaveData = _decode_ok(SaveCodec.encode(d))
	assert_int(back.region(&"test_field").shards_dropped).is_equal(29)
	assert_int(back.region(&"test_field").kill_count).is_equal(42)


func test_round_trip_returns_typed_names() -> void:
	var back: SaveData = _decode_ok(SaveCodec.encode(SaveFixture.full_save()))
	assert_bool(back.upgrades_owned[0] is StringName).is_true()
	assert_bool(back.campfires_discovered[0] is StringName).is_true()
	assert_bool(back.respawn_campfire is StringName).is_true()
	assert_bool(back.region(&"test_field").clusters_first_cleared[0] is StringName).is_true()


func test_written_file_matches_the_plan_schema() -> void:
	var d: Dictionary = SaveCodec.to_dict(SaveData.new())
	assert_array(d.keys()).contains_exactly_in_any_order([
		"version", "wallet", "upgrades_owned", "flags",
		"campfires_discovered", "respawn_campfire", "regions",
		# Version 2 (Slice 3 section 4.14).
		"roster", "party", "quests", "key_items", "stamps",
		"carriage_stops_unlocked", "districts_visited",
		# Version 3 (Slice 4 section 4.12).
		"time_phase", "caches_opened", "poops_dropped", "counters",
		# Version 4 (Slice 4.5 section 4.9).
		"stall_levels", "campfire_level", "tonics", "salts", "until_rest",
		"health_certificates", "purse_extensions", "soup_pots", "gags_owned",
		# Slice 5.5 (section 2 row 14), an added key.
		"quest_followed",
		# Version 5 (Eel Lady Plan).
		"eel_lady",
		# Version 6 (Mud Kid Plan).
		"mud_kid"])
	assert_int(d["version"]).is_equal(SaveData.VERSION)
	assert_array((d["wallet"] as Dictionary).keys()).contains_exactly_in_any_order(
		["shards", "cores", "coins", "materials"])
	assert_dict(d["wallet"]["materials"]).is_equal({"brass_scrap": 0, "wax_seal": 0})
	assert_dict(d["flags"]).is_equal({"merchant_gunsmith_recruited": true,
		"first_poop_seen": false, "kettle_spot_seen": false})
	assert_array(d["campfires_discovered"]).is_equal(["camp"])
	assert_str(d["respawn_campfire"]).is_equal("camp")
	var region: Dictionary = SaveCodec.to_dict(SaveFixture.full_save())["regions"]["test_field"]
	assert_array(region.keys()).contains_exactly_in_any_order([
		"kill_count", "shards_dropped", "bark_fired", "runner_caught",
		"clusters_first_cleared", "challenges_completed", "tobin_kill", "tobin_hero"])


func test_written_text_is_json_with_whole_numbers() -> void:
	var text: String = SaveCodec.encode(SaveFixture.full_save())
	assert_str(text).contains("\"kill_count\": 93")
	assert_str(text).not_contains("93.0")


# --- missing keys take defaults ---

func test_empty_object_is_a_new_game() -> void:
	assert_same(SaveData.new(), _decode_ok("{}"))


func test_missing_version_loads() -> void:
	var r: SaveDecodeResult = SaveCodec.decode("{\"wallet\": {\"cores\": 2}}")
	assert_bool(r.is_ok()).is_true()
	assert_int(r.data.wallet.cores).is_equal(2)


func test_each_missing_key_takes_its_default() -> void:
	var full: Dictionary = SaveCodec.to_dict(SaveFixture.full_save())
	var fresh := SaveData.new()
	for key: String in full:
		if key == "version":
			continue
		var d: Dictionary = full.duplicate(true)
		d.erase(key)
		var back: SaveData = _decode_ok(JSON.stringify(d))
		match key:
			"wallet":
				assert_int(back.wallet.cores).is_equal(0)
				assert_int(back.wallet.shards).is_equal(0)
				assert_int(back.wallet.material(Wallet.BRASS_SCRAP)).is_equal(0)
			"upgrades_owned":
				assert_array(back.upgrades_owned).is_empty()
			"flags":
				for id: StringName in SaveData.DEFAULT_FLAGS:
					assert_bool(back.flag(id)).is_equal(fresh.flag(id))
			"campfires_discovered":
				# The respawn Campfire is always discovered.
				assert_array(back.campfires_discovered).contains_exactly_in_any_order(
					[&"camp", &"field"])
			"respawn_campfire":
				assert_str(String(back.respawn_campfire)).is_equal("camp")
			"regions":
				assert_array(back.region_ids()).is_empty()
			"roster":
				assert_array(back.roster).is_equal(SaveData.STARTER_HEROES)
				# The party may only hold recruited heroes: the Vampire goes.
				assert_array(back.party).is_equal([&"brute"])
			"party":
				assert_array(back.party).is_equal(fresh.party)
			"quests":
				assert_dict(back.quests).is_empty()
			"key_items":
				assert_array(back.key_items).is_empty()
			"stamps":
				assert_array(back.stamps).is_empty()
			"carriage_stops_unlocked":
				assert_array(back.carriage_stops_unlocked).is_equal([&"camp"])
			"districts_visited":
				assert_array(back.districts_visited).is_empty()
		# Everything else stayed.
		if key != "wallet":
			assert_int(back.wallet.cores).is_equal(3)
		if key != "regions":
			assert_int(back.region(&"test_field").kill_count).is_equal(93)


func test_missing_region_fields_take_defaults() -> void:
	var back: SaveData = _decode_ok("{\"regions\": {\"test_field\": {\"kill_count\": 12}}}")
	var r: RegionState = back.region(&"test_field")
	assert_int(r.kill_count).is_equal(12)
	assert_int(r.shards_dropped).is_equal(0)
	assert_bool(r.bark_fired).is_false()
	assert_bool(r.runner_caught).is_false()
	assert_array(r.clusters_first_cleared).is_empty()
	assert_array(r.challenges_completed).is_empty()


func test_missing_flag_takes_its_default() -> void:
	var back: SaveData = _decode_ok("{\"flags\": {\"first_poop_seen\": true}}")
	assert_bool(back.flag(SaveData.FLAG_FIRST_POOP_SEEN)).is_true()
	assert_bool(back.flag(SaveData.FLAG_GUNSMITH_RECRUITED)).is_true()
	assert_bool(back.flag(SaveData.FLAG_KETTLE_SPOT_SEEN)).is_false()


func test_missing_material_is_zero() -> void:
	var back: SaveData = _decode_ok("{\"wallet\": {\"materials\": {\"wax_seal\": 1}}}")
	assert_int(back.wallet.material(Wallet.WAX_SEAL)).is_equal(1)
	assert_int(back.wallet.material(Wallet.BRASS_SCRAP)).is_equal(0)


# --- unknown keys ignored ---

func test_unknown_keys_are_ignored_at_every_level() -> void:
	var d: Dictionary = SaveCodec.to_dict(SaveFixture.full_save())
	d["mystery"] = {"a": 1}
	d["wallet"]["gems"] = 99
	d["wallet"]["materials"]["unobtainium"] = 4
	d["flags"]["some_future_flag"] = true
	d["regions"]["test_field"]["boss_mood"] = "grumpy"
	# Unsorted, so the regions keep their visit order.
	var back: SaveData = _decode_ok(JSON.stringify(d, "", false))
	assert_bool(back.wallet.materials.has(&"unobtainium")).is_false()
	# Slice 3 rule change (plan section 2): flags are an open dictionary, so
	# an unknown flag is kept. Every other unknown key is still ignored.
	assert_bool(back.flag(&"some_future_flag")).is_true()
	back.flags.erase(&"some_future_flag")
	assert_same(SaveFixture.full_save(), back)
	assert_dict(SaveCodec.to_dict(back)).is_equal(SaveCodec.to_dict(SaveFixture.full_save()))


# --- wrong types and bad values ---

func test_wrong_types_take_defaults() -> void:
	var back: SaveData = _decode_ok(JSON.stringify({
		"wallet": "lots",
		"upgrades_owned": "gs_ricochet_2",
		"flags": [true],
		"campfires_discovered": 5,
		"respawn_campfire": 12,
		"regions": {"test_field": {"kill_count": "ten", "bark_fired": 1,
			"clusters_first_cleared": [1, "2", null, "2", ""]}, "broken": 7},
	}))
	assert_int(back.wallet.cores).is_equal(0)
	assert_array(back.upgrades_owned).is_empty()
	assert_bool(back.flag(SaveData.FLAG_GUNSMITH_RECRUITED)).is_true()
	assert_array(back.campfires_discovered).is_equal([&"camp"])
	assert_str(String(back.respawn_campfire)).is_equal("camp")
	assert_int(back.region(&"test_field").kill_count).is_equal(0)
	assert_bool(back.region(&"test_field").bark_fired).is_false()
	assert_array(back.region(&"test_field").clusters_first_cleared).is_equal([&"2"])
	assert_bool(back.has_region(&"broken")).is_false()


func test_negative_counts_become_zero() -> void:
	var back: SaveData = _decode_ok(JSON.stringify({
		"wallet": {"shards": -3, "cores": -1, "materials": {"brass_scrap": -2}},
		"regions": {"test_field": {"kill_count": -5, "shards_dropped": -1}},
	}))
	assert_int(back.wallet.shards).is_equal(0)
	assert_int(back.wallet.cores).is_equal(0)
	assert_int(back.wallet.material(Wallet.BRASS_SCRAP)).is_equal(0)
	assert_int(back.region(&"test_field").kill_count).is_equal(0)
	assert_int(back.region(&"test_field").shards_dropped).is_equal(0)


func test_ten_or_more_shards_become_cores_on_load() -> void:
	var back: SaveData = _decode_ok("{\"wallet\": {\"shards\": 23, \"cores\": 1}}")
	assert_int(back.wallet.shards).is_equal(3)
	assert_int(back.wallet.cores).is_equal(3)


func test_duplicate_names_are_kept_once() -> void:
	var back: SaveData = _decode_ok(
		"{\"upgrades_owned\": [\"gs_ricochet_2\", \"gs_ricochet_2\"], " +
		"\"campfires_discovered\": [\"camp\", \"camp\", \"field\"]}")
	assert_array(back.upgrades_owned).is_equal([&"gs_ricochet_2"])
	assert_array(back.campfires_discovered).is_equal([&"camp", &"field"])


func test_respawn_campfire_is_always_discovered() -> void:
	var back: SaveData = _decode_ok(
		"{\"campfires_discovered\": [\"camp\"], \"respawn_campfire\": \"field\"}")
	assert_array(back.campfires_discovered).contains([&"field"])


# --- version ---

func test_current_version_loads() -> void:
	var r: SaveDecodeResult = SaveCodec.decode("{\"version\": %d}" % SaveData.VERSION)
	assert_bool(r.is_ok()).is_true()
	assert_int(r.file_version).is_equal(SaveData.VERSION)


func test_higher_version_is_refused() -> void:
	var d: Dictionary = SaveCodec.to_dict(SaveFixture.full_save())
	d["version"] = SaveData.VERSION + 1
	var r: SaveDecodeResult = SaveCodec.decode(JSON.stringify(d))
	assert_int(r.status).is_equal(SaveDecodeResult.Status.TOO_NEW)
	assert_object(r.data).is_null()
	assert_int(r.file_version).is_equal(SaveData.VERSION + 1)


# --- corrupt ---

func test_corrupt_texts_are_reported() -> void:
	for text: String in ["", "{", "not json", "{\"wallet\": }", "[1, 2]", "42",
			"\"a string\"", "null"]:
		var r: SaveDecodeResult = SaveCodec.decode(text)
		assert_int(r.status).override_failure_message("'%s'" % text) \
			.is_equal(SaveDecodeResult.Status.CORRUPT)
		assert_object(r.data).is_null()
