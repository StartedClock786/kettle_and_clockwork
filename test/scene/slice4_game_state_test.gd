extends GdUnitTestSuite
## Slice 4 chunk 0: GameState with the version 3 save. The Lamplighter's
## Formula puts the Flare Round on the Gunsmith's shelf the moment it is
## held (the upgrade state reads the save's own key items), and a Slice 3
## save on disk continues with its stamps swapped and is written back as
## version 3.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const FLARE: StringName = &"gs_flare_round"
const FORMULA: StringName = &"lamplighters_formula"
const FOUR: Array[StringName] = [&"gs_ricochet_2", &"gs_ricochet_3",
	&"gs_heavy_rounds", &"gs_wide_volley"]
const SLICE3_V2_SAVE: String = "res://test/fixtures/slice3_save_v2.json"

var _dir: String


func before_test() -> void:
	_dir = create_temp_dir("slice4_game_state_%d" % Time.get_ticks_usec())


func after_test() -> void:
	SaveStoreTestHelper.remove_tree(_dir)


func _gs() -> Node:
	var gs: Node = auto_free(GAME_STATE.new())
	gs.configure(SaveStore.new(_dir))
	add_child(gs)
	return gs


func test_the_formula_puts_the_flare_round_on_the_shelf_at_once() -> void:
	var gs: Node = _gs()
	gs.new_game()
	gs.data.upgrades_owned.append_array(FOUR)
	gs.add_cores(3)
	gs.add_material(Wallet.BRASS_SCRAP, 3)
	gs.add_coins(20)
	gs.data.set_stall_level(&"gunsmith", 3)
	assert_bool(gs.upgrades.is_on_shelf(FLARE)).is_false()
	assert_bool(gs.buy_upgrade(FLARE)).is_false()
	assert_bool(gs.give_key_item(FORMULA)).is_true()
	assert_bool(gs.upgrades.is_on_shelf(FLARE)).is_true()
	assert_bool(gs.buy_upgrade(FLARE)).is_true()
	assert_int(gs.wallet().cores).is_equal(0)
	assert_array(gs.data.upgrades_owned).contains([FLARE])


func test_taking_the_formula_takes_it_off_the_shelf() -> void:
	var gs: Node = _gs()
	gs.new_game()
	gs.give_key_item(FORMULA)
	assert_bool(gs.upgrades.is_on_shelf(FLARE)).is_true()
	gs.take_key_item(FORMULA)
	assert_bool(gs.upgrades.is_on_shelf(FLARE)).is_false()


func test_the_shelf_follows_the_formula_after_continue() -> void:
	var d := SaveData.new()
	d.key_items = [FORMULA]
	SaveStore.new(_dir).write(d)
	var gs: Node = _gs()
	assert_bool(gs.continue_game()).is_true()
	assert_bool(gs.upgrades.is_on_shelf(FLARE)).is_true()


func test_a_slice3_save_continues_and_is_written_back_as_the_current_version() -> void:
	SaveStoreTestHelper.write_raw(_dir.path_join("save_slot_1.json"),
		FileAccess.get_file_as_string(SLICE3_V2_SAVE))
	var gs: Node = _gs()
	assert_bool(gs.continue_game()).is_true()
	assert_array(gs.data.stamps).is_equal([&"collateral", &"off_with_his_head"])
	assert_int(gs.stamp_book().count()).is_equal(2)
	assert_bool(gs.stamp_book().can_stamp(&"notary_bakers_row")).is_false()
	assert_bool(gs.stamp_book().can_stamp(StampBook.PENDING_DECEASED)).is_true()
	assert_array(gs.data.roster).is_equal([&"brute", &"gunslinger", &"vampire"])
	assert_int(gs.save()).is_equal(OK)
	var file: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string(_dir.path_join("save_slot_1.json")))
	assert_int(int(file["version"])).is_equal(4)
	assert_array(file["stamps"]).is_equal(["collateral", "off_with_his_head"])
	assert_str(file["time_phase"]).is_equal("day")
