extends GdUnitTestSuite
## Slice 2 plan sections 2 and 4.8: New Game defaults of the save.


func test_new_save_defaults() -> void:
	var d := SaveData.new()
	# Version 5 since the eel lady stages (save_v4_test.gd has version 4).
	assert_int(d.version).is_equal(5)
	assert_int(d.wallet.shards).is_equal(0)
	assert_int(d.wallet.cores).is_equal(0)
	assert_array(d.upgrades_owned).is_empty()
	assert_array(d.campfires_discovered).is_equal([&"camp"])
	assert_str(String(d.respawn_campfire)).is_equal("camp")
	assert_array(d.region_ids()).is_empty()


func test_gunsmith_is_recruited_by_default_in_slice_2() -> void:
	assert_bool(SaveData.new().flag(SaveData.FLAG_GUNSMITH_RECRUITED)).is_true()
	assert_bool(SaveData.new().flag(SaveData.FLAG_FIRST_POOP_SEEN)).is_false()
	assert_bool(SaveData.new().flag(SaveData.FLAG_KETTLE_SPOT_SEEN)).is_false()


func test_flags_of_two_saves_are_independent() -> void:
	var a := SaveData.new()
	a.set_flag(SaveData.FLAG_FIRST_POOP_SEEN, true)
	assert_bool(SaveData.new().flag(SaveData.FLAG_FIRST_POOP_SEEN)).is_false()
	assert_bool(SaveData.DEFAULT_FLAGS[SaveData.FLAG_FIRST_POOP_SEEN]).is_false()


func test_region_is_created_once_and_remembered_in_order() -> void:
	var d := SaveData.new()
	var r: RegionState = d.region(&"test_field")
	assert_object(d.region(&"test_field")).is_same(r)
	assert_str(String(r.region_id)).is_equal("test_field")
	d.region(&"castle_outskirts")
	assert_array(d.region_ids()).is_equal([&"test_field", &"castle_outskirts"])


func test_discover_campfire_once() -> void:
	var d := SaveData.new()
	assert_bool(d.discover_campfire(&"field")).is_true()
	assert_bool(d.discover_campfire(&"field")).is_false()
	assert_bool(d.discover_campfire(&"camp")).is_false()
	assert_array(d.campfires_discovered).is_equal([&"camp", &"field"])
