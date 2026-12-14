extends GdUnitTestSuite
## Slice 3 chunk 0, plan section 4.14 and definition of done 3: a Slice 2
## save file on disk continues in Slice 3 with its wallet, upgrades, kill
## counts and Test Field progress, and the next save writes version 2.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")

var _dir: String


func before_test() -> void:
	_dir = create_temp_dir("save_migration_%d" % Time.get_ticks_usec())
	SaveStoreTestHelper.write_raw(_dir.path_join("save_slot_1.json"), FileAccess.get_file_as_string(SaveFixture.SLICE2_V1_SAVE))


func after_test() -> void:
	SaveStoreTestHelper.remove_tree(_dir)


func _gs() -> Node:
	var gs: Node = auto_free(GAME_STATE.new())
	gs.configure(SaveStore.new(_dir))
	add_child(gs)
	return gs


func _file() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(_dir.path_join("save_slot_1.json")))


func test_continue_keeps_everything_from_slice2() -> void:
	var gs: Node = _gs()
	assert_bool(gs.continue_game()).is_true()
	assert_int(gs.wallet().cores).is_equal(3)
	assert_int(gs.wallet().shards).is_equal(7)
	assert_int(gs.wallet().material(Wallet.BRASS_SCRAP)).is_equal(5)
	assert_array(gs.data.upgrades_owned).is_equal([&"gs_ricochet_2", &"gs_heavy_rounds"])
	var field: RegionState = gs.region(&"test_field")
	assert_int(field.kill_count).is_equal(93)
	assert_int(field.shards_dropped).is_equal(51)
	assert_array(field.clusters_first_cleared).is_equal([&"1", &"4", &"8"])
	assert_array(field.challenges_completed).is_equal([&"test_field_c4"])
	assert_bool(field.runner_caught).is_true()
	assert_str(String(gs.data.respawn_campfire)).is_equal("field")
	assert_array(gs.data.roster).is_equal(SaveData.STARTER_HEROES)


func test_the_file_stays_version_one_until_the_next_save() -> void:
	var gs: Node = _gs()
	gs.continue_game()
	assert_int(int(_file()["version"])).is_equal(1)
	assert_int(gs.save()).is_equal(OK)
	var after: Dictionary = _file()
	assert_int(int(after["version"])).is_equal(SaveData.VERSION)
	assert_array(after["roster"]).is_equal(["brute", "gunslinger"])
	assert_int(int(after["regions"]["test_field"]["kill_count"])).is_equal(93)


func test_a_migrated_save_continues_identically() -> void:
	var gs: Node = _gs()
	gs.continue_game()
	gs.save()
	var first: Dictionary = SaveCodec.to_dict(gs.data)
	var again: Node = _gs()
	assert_bool(again.continue_game()).is_true()
	assert_dict(SaveCodec.to_dict(again.data)).is_equal(first)
