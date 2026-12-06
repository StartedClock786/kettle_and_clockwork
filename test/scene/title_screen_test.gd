extends GdUnitTestSuite
## Slice 2 plan section 4.1 and 4.8: the title screen. Continue only if the
## save loads; New Game asks to confirm when a save exists; corrupt and
## too-new saves show a message. Uses its own GameState on a temp directory.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const TITLE: String = "res://scenes/ui/title.tscn"

var _dir: String
var _gs: Node


func before_test() -> void:
	_dir = create_temp_dir("title_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)


func after_test() -> void:
	SaveStoreTestHelper.remove_tree(_dir)


func _store() -> SaveStore:
	return SaveStore.new(_dir)


func _title() -> TitleScreen:
	var t: TitleScreen = auto_free(TitleScreen.new()) as TitleScreen
	t.game_state = _gs
	t.change_scene_on_start = false
	add_child(t)
	return t


func _started(t: TitleScreen) -> Array[int]:
	var count: Array[int] = [0]
	t.game_started.connect(func() -> void: count[0] += 1)
	return count


func _write_too_new() -> String:
	var d: Dictionary = SaveCodec.to_dict(SaveFixture.full_save())
	d["version"] = SaveData.VERSION + 1
	var text: String = JSON.stringify(d)
	SaveStoreTestHelper.write_raw(_store().path(), text)
	return text


# --- Continue visibility ---

func test_continue_hidden_without_a_save() -> void:
	var t: TitleScreen = _title()
	assert_bool(t.continue_button.visible).is_false()
	assert_bool(t.new_game_button.visible).is_true()
	assert_bool(t.message_label.visible).is_false()


func test_continue_shown_with_a_save() -> void:
	_store().write(SaveData.new())
	var t: TitleScreen = _title()
	assert_bool(t.continue_button.visible).is_true()


func test_continue_hidden_and_message_shown_for_a_corrupt_save() -> void:
	SaveStoreTestHelper.write_raw(_store().path(), "{{{")
	var t: TitleScreen = _title()
	assert_bool(t.continue_button.visible).is_false()
	assert_bool(t.message_label.visible).is_true()
	assert_str(t.message_label.text).is_equal(TitleScreen.MSG_CORRUPT)
	assert_bool(FileAccess.file_exists(_store().corrupt_path())).is_true()
	assert_bool(_store().exists()).is_false()


func test_corrupt_save_offers_new_game_without_confirm() -> void:
	SaveStoreTestHelper.write_raw(_store().path(), "{{{")
	var t: TitleScreen = _title()
	var started: Array[int] = _started(t)
	t.press_new_game()
	assert_bool(t.is_confirming()).is_false()
	assert_int(started[0]).is_equal(1)


func test_continue_hidden_and_message_shown_for_a_too_new_save() -> void:
	var text: String = _write_too_new()
	var t: TitleScreen = _title()
	assert_bool(t.continue_button.visible).is_false()
	assert_str(t.message_label.text).is_equal(TitleScreen.MSG_TOO_NEW)
	t.press_continue()
	assert_str(FileAccess.get_file_as_string(_store().path())).is_equal(text)


func test_too_new_save_asks_before_new_game_replaces_it() -> void:
	var text: String = _write_too_new()
	var t: TitleScreen = _title()
	t.press_new_game()
	assert_bool(t.is_confirming()).is_true()
	t.cancel_new_game()
	assert_str(FileAccess.get_file_as_string(_store().path())).is_equal(text)


# --- Continue ---

func test_continue_starts_the_game_with_the_saved_data() -> void:
	_store().write(SaveFixture.full_save())
	var t: TitleScreen = _title()
	var started: Array[int] = _started(t)
	t.press_continue()
	assert_int(started[0]).is_equal(1)
	assert_bool(_gs.in_game).is_true()
	assert_int(_gs.region(&"test_field").kill_count).is_equal(93)


func test_continue_button_press_works_through_the_button() -> void:
	_store().write(SaveData.new())
	var t: TitleScreen = _title()
	var started: Array[int] = _started(t)
	t.continue_button.pressed.emit()
	assert_int(started[0]).is_equal(1)


func test_continue_when_the_save_vanished_starts_nothing_and_refreshes() -> void:
	_store().write(SaveData.new())
	var t: TitleScreen = _title()
	var started: Array[int] = _started(t)
	_store().delete()
	t.press_continue()
	assert_int(started[0]).is_equal(0)
	assert_bool(t.continue_button.visible).is_false()


# --- New Game ---

func test_new_game_without_a_save_starts_at_once() -> void:
	var t: TitleScreen = _title()
	var started: Array[int] = _started(t)
	t.press_new_game()
	assert_bool(t.is_confirming()).is_false()
	assert_int(started[0]).is_equal(1)
	assert_bool(_gs.in_game).is_true()
	assert_bool(_store().exists()).is_true()


func test_new_game_with_a_save_asks_to_confirm() -> void:
	_store().write(SaveFixture.full_save())
	var t: TitleScreen = _title()
	var started: Array[int] = _started(t)
	t.press_new_game()
	assert_bool(t.is_confirming()).is_true()
	assert_bool(t.confirm_box.visible).is_true()
	assert_bool(t.new_game_button.disabled).is_true()
	assert_bool(t.continue_button.disabled).is_true()
	assert_int(started[0]).is_equal(0)
	assert_bool(_gs.in_game).is_false()


func test_cancelling_keeps_the_save() -> void:
	_store().write(SaveFixture.full_save())
	var t: TitleScreen = _title()
	t.press_new_game()
	t.confirm_no.pressed.emit()
	assert_bool(t.is_confirming()).is_false()
	assert_bool(t.new_game_button.disabled).is_false()
	assert_int(_store().read().data.region(&"test_field").kill_count).is_equal(93)


func test_confirming_deletes_the_save_and_resets_kill_counts() -> void:
	_store().write(SaveFixture.full_save())
	var t: TitleScreen = _title()
	var started: Array[int] = _started(t)
	t.press_new_game()
	t.confirm_yes.pressed.emit()
	assert_int(started[0]).is_equal(1)
	assert_int(_gs.region(&"test_field").kill_count).is_equal(0)
	assert_int(_gs.region(&"test_field").shards_dropped).is_equal(0)
	var on_disk: SaveData = _store().read().data
	assert_bool(on_disk.has_region(&"test_field")).is_false()
	assert_int(on_disk.wallet.cores).is_equal(0)


func test_confirm_without_asking_does_nothing() -> void:
	_store().write(SaveFixture.full_save())
	var t: TitleScreen = _title()
	var started: Array[int] = _started(t)
	t.confirm_new_game()
	assert_int(started[0]).is_equal(0)
	assert_int(_store().read().data.wallet.cores).is_equal(3)


# --- scene wiring ---

func test_title_scene_uses_the_title_script() -> void:
	var packed: PackedScene = load(TITLE)
	var node: Node = auto_free(packed.instantiate())
	assert_bool(node is TitleScreen).is_true()
	assert_str((node as TitleScreen).start_scene).is_equal("res://scenes/main.tscn")
	assert_bool((node as TitleScreen).change_scene_on_start).is_true()


func test_project_starts_on_the_title_screen() -> void:
	assert_str(ProjectSettings.get_setting("application/run/main_scene")) \
		.is_equal("res://scenes/ui/title.tscn")


func test_start_scene_exists() -> void:
	var t: TitleScreen = auto_free(TitleScreen.new()) as TitleScreen
	assert_bool(ResourceLoader.exists(t.start_scene)).is_true()
