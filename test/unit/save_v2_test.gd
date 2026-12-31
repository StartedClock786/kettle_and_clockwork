extends GdUnitTestSuite
## Slice 3 chunk 0, plan section 4.14: save version 2. A version 1 (Slice 2)
## save loads with all its data and the new keys at their defaults and is
## written back as version 2; the new keys round-trip; flags are open.


func _decode_ok(text: String) -> SaveData:
	var r: SaveDecodeResult = SaveCodec.decode(text)
	assert_int(r.status).is_equal(SaveDecodeResult.Status.OK)
	return r.data


func _v1_text() -> String:
	return FileAccess.get_file_as_string(SaveFixture.SLICE2_V1_SAVE)


# Slice 4.5: the current version is 4 (save_v4_test.gd); every version 2 key
# below is still read and written the same way.
func test_the_version_is_four() -> void:
	assert_int(SaveData.VERSION).is_equal(6)
	assert_int(SaveCodec.to_dict(SaveData.new())["version"]).is_equal(6)


func test_new_game_defaults_of_the_new_keys() -> void:
	var d := SaveData.new()
	assert_array(d.roster).is_equal([&"brute", &"gunslinger"])
	assert_array(d.party).is_equal([&"brute", &"gunslinger"])
	assert_dict(d.quests).is_empty()
	assert_array(d.key_items).is_empty()
	assert_array(d.stamps).is_empty()
	assert_array(d.carriage_stops_unlocked).is_equal([&"camp"])
	assert_array(d.districts_visited).is_empty()


func test_new_game_lists_are_not_shared_between_saves() -> void:
	var a := SaveData.new()
	var b := SaveData.new()
	a.roster.append(&"vampire")
	a.party.reverse()
	a.carriage_stops_unlocked.append(&"market")
	assert_array(b.roster).is_equal(SaveData.STARTER_HEROES)
	assert_array(b.party).is_equal(SaveData.STARTER_HEROES)
	assert_array(b.carriage_stops_unlocked).is_equal([&"camp"])
	assert_array(SaveData.STARTER_HEROES).is_equal([&"brute", &"gunslinger"])


# --- migration ---

func test_a_slice2_save_loads_with_all_its_data() -> void:
	var r: SaveDecodeResult = SaveCodec.decode(_v1_text())
	assert_int(r.status).is_equal(SaveDecodeResult.Status.OK)
	assert_int(r.file_version).is_equal(1)
	var want: SaveData = SaveFixture.migrated_to_v3(SaveFixture.slice2_save())
	assert_dict(SaveCodec.to_dict(r.data)).is_equal(SaveCodec.to_dict(want))
	assert_int(r.data.wallet.cores).is_equal(3)
	assert_int(r.data.region(&"test_field").kill_count).is_equal(93)
	assert_array(r.data.upgrades_owned).is_equal([&"gs_ricochet_2", &"gs_heavy_rounds"])


func test_a_slice2_save_gets_the_new_keys_at_their_defaults() -> void:
	var d: SaveData = _decode_ok(_v1_text())
	var fresh := SaveData.new()
	assert_array(d.roster).is_equal(fresh.roster)
	assert_array(d.party).is_equal(fresh.party)
	assert_dict(d.quests).is_empty()
	assert_array(d.key_items).is_empty()
	assert_array(d.stamps).is_empty()
	assert_array(d.carriage_stops_unlocked).is_equal([&"camp"])
	assert_array(d.districts_visited).is_empty()


func test_a_slice2_save_is_written_back_as_the_current_version() -> void:
	var d: SaveData = _decode_ok(_v1_text())
	var written: Dictionary = SaveCodec.to_dict(d)
	assert_int(written["version"]).is_equal(6)
	assert_bool(written.has("roster")).is_true()
	var again: SaveDecodeResult = SaveCodec.decode(SaveCodec.encode(d))
	assert_int(again.file_version).is_equal(6)
	assert_dict(SaveCodec.to_dict(again.data)).is_equal(written)


func test_every_slice2_key_is_still_written() -> void:
	var v1: Dictionary = JSON.parse_string(_v1_text())
	var written: Dictionary = SaveCodec.to_dict(_decode_ok(_v1_text()))
	for key: String in v1:
		assert_bool(written.has(key)).override_failure_message(key).is_true()
		if key in ["flags", "regions", "wallet"]:
			# Slice 4: the migration may add a flag and regions and the wallet gain keys;
			# every Slice 2 value inside them is still written as it was.
			_assert_kept(written[key], v1[key], key)
		elif key != "version":
			# Through JSON both ways, so whole numbers compare as JSON numbers.
			var round_trip: Variant = JSON.parse_string(JSON.stringify(written[key], "", false))
			assert_str(JSON.stringify(round_trip, "", true)).override_failure_message(key) \
					.is_equal(JSON.stringify(v1[key], "", true))


func _assert_kept(written: Dictionary, old: Dictionary, path: String) -> void:
	for k: String in old:
		assert_bool(written.has(k)).override_failure_message(path + "." + k).is_true()
		if old[k] is Dictionary:
			_assert_kept(written[k], old[k], path + "." + k)
		else:
			var round_trip: Variant = JSON.parse_string(JSON.stringify(written[k], "", false))
			assert_str(JSON.stringify(round_trip, "", true)).override_failure_message(path + "." + k) \
					.is_equal(JSON.stringify(old[k], "", true))


# --- version 2 round trip ---

func test_round_trip_keeps_every_new_key() -> void:
	var d: SaveData = SaveFixture.full_save()
	var back: SaveData = _decode_ok(SaveCodec.encode(d))
	assert_array(back.roster).is_equal([&"brute", &"gunslinger", &"vampire"])
	assert_array(back.party).is_equal([&"vampire", &"brute"])
	assert_dict(back.quests).is_equal(d.quests)
	assert_array(back.key_items).is_equal([&"appointment_slip"])
	assert_array(back.stamps).is_equal([&"notary_market", &"notary_docks"])
	assert_array(back.carriage_stops_unlocked).is_equal([&"camp", &"outskirts_gate", &"market"])
	assert_array(back.districts_visited).is_equal([&"gate_ward", &"market"])
	assert_bool(back.roster[2] is StringName).is_true()
	assert_bool(back.quests.keys()[0] is StringName).is_true()


func test_written_quests_hold_whole_numbers() -> void:
	var text: String = SaveCodec.encode(SaveFixture.full_save())
	assert_str(text).contains("\"stage\": 4")
	assert_str(text).not_contains("4.0")


# --- open flags (Slice 3 rule change) ---

func test_unknown_flags_are_kept() -> void:
	var d := SaveData.new()
	d.set_flag(&"bridge_citadel_lowered", true)
	d.set_flag(&"appointment_kept", false)
	var back: SaveData = _decode_ok(SaveCodec.encode(d))
	assert_bool(back.flag(&"bridge_citadel_lowered")).is_true()
	assert_bool(back.flags.has(&"appointment_kept")).is_true()
	assert_bool(back.flag(&"appointment_kept")).is_false()


func test_an_unset_flag_reads_false() -> void:
	assert_bool(SaveData.new().flag(&"never_set")).is_false()


func test_flags_that_are_not_true_or_false_are_dropped() -> void:
	var back: SaveData = _decode_ok(JSON.stringify({"flags": {
		"good": true, "count": 3, "name": "x", "": true, "first_poop_seen": "yes"}}))
	assert_bool(back.flag(&"good")).is_true()
	assert_bool(back.flags.has(&"count")).is_false()
	assert_bool(back.flags.has(&"name")).is_false()
	assert_bool(back.flags.has(&"")).is_false()
	assert_bool(back.flag(SaveData.FLAG_FIRST_POOP_SEEN)).is_false()


# --- reading rules for the new keys ---

func test_starters_are_always_in_the_roster_and_unknown_heroes_are_dropped() -> void:
	var back: SaveData = _decode_ok(JSON.stringify({
		"roster": ["vampire", "minotaur", "vampire", 4]}))
	assert_array(back.roster).is_equal([&"brute", &"gunslinger", &"vampire"])


func test_party_keeps_only_recruited_heroes_and_at_most_two() -> void:
	var back: SaveData = _decode_ok(JSON.stringify({
		"roster": ["brute", "gunslinger"],
		"party": ["vampire", "gunslinger", "gunslinger", "brute", "brute"]}))
	assert_array(back.party).is_equal([&"gunslinger", &"brute"])


func test_a_party_of_three_recruited_heroes_keeps_the_first_two() -> void:
	var back: SaveData = _decode_ok(JSON.stringify({
		"roster": ["brute", "gunslinger", "vampire"],
		"party": ["vampire", "brute", "gunslinger"]}))
	assert_array(back.party).is_equal([&"vampire", &"brute"])


func test_a_party_of_one_is_kept() -> void:
	var back: SaveData = _decode_ok(JSON.stringify({"party": ["gunslinger"]}))
	assert_array(back.party).is_equal([&"gunslinger"])


func test_an_empty_or_invalid_party_takes_the_default() -> void:
	for party: Variant in [[], ["minotaur"], "brute", null]:
		var back: SaveData = _decode_ok(JSON.stringify({"party": party}))
		assert_array(back.party).is_equal(SaveData.STARTER_HEROES)


func test_the_slip_holds_at_most_three_stamps_each_source_once() -> void:
	var back: SaveData = _decode_ok(JSON.stringify({
		"stamps": ["a", "b", "a", "c", "d"]}))
	assert_array(back.stamps).is_equal([&"a", &"b", &"c"])


func test_camp_stop_is_always_unlocked() -> void:
	var back: SaveData = _decode_ok(JSON.stringify({
		"carriage_stops_unlocked": ["market"]}))
	assert_array(back.carriage_stops_unlocked).is_equal([&"camp", &"market"])


func test_quests_take_defaults_for_bad_fields_and_skip_bad_entries() -> void:
	var back: SaveData = _decode_ok(JSON.stringify({"quests": {
		"a": {"stage": 2.0, "done": true},
		"b": {"stage": -1, "done": "yes"},
		"c": {},
		"d": 7,
		"": {"stage": 1}}}))
	assert_dict(back.quests).is_equal({
		&"a": {"stage": 2, "done": true},
		&"b": {"stage": 0, "done": false},
		&"c": {"stage": 0, "done": false}})


func test_wrong_types_of_the_new_keys_take_defaults() -> void:
	var back: SaveData = _decode_ok(JSON.stringify({
		"roster": "vampire", "party": 2, "quests": [1], "key_items": {"a": 1},
		"stamps": "x", "carriage_stops_unlocked": null, "districts_visited": 5}))
	assert_same(back, SaveData.new())


func test_version_seven_is_refused() -> void:
	var r: SaveDecodeResult = SaveCodec.decode("{\"version\": 7}")
	assert_int(r.status).is_equal(SaveDecodeResult.Status.TOO_NEW)


func assert_same(a: SaveData, b: SaveData) -> void:
	assert_dict(SaveCodec.to_dict(a)).is_equal(SaveCodec.to_dict(b))
