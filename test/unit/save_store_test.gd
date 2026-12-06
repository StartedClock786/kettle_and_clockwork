extends GdUnitTestSuite
## Slice 2 plan section 4.8 and section 3, rule 4: the save file on disk.
## Every test uses its own temporary directory, never the real user:// slot.

var _dir: String
var _store: SaveStore


func before_test() -> void:
	_dir = create_temp_dir("save_store_%d" % Time.get_ticks_usec())
	_store = SaveStore.new(_dir)


func after_test() -> void:
	SaveStoreTestHelper.remove_tree(_dir)


func _write_raw(text: String) -> void:
	SaveStoreTestHelper.write_raw(_store.path(), text)


func _read_raw(path: String) -> String:
	return FileAccess.get_file_as_string(path)


func test_store_uses_the_injected_directory() -> void:
	assert_str(_store.path()).is_equal(_dir.path_join("save_slot_1.json"))
	assert_str(_store.temp_path()).is_equal(_dir.path_join("save_slot_1.json.tmp"))
	assert_str(_store.corrupt_path()).is_equal(_dir.path_join("save_slot_1.corrupt.json"))


func test_default_store_is_the_user_slot() -> void:
	assert_str(SaveStore.new().path()).is_equal("user://save_slot_1.json")


func test_missing_save() -> void:
	assert_bool(_store.exists()).is_false()
	assert_int(_store.read().status).is_equal(SaveDecodeResult.Status.MISSING)


func test_write_then_read_round_trips_every_field() -> void:
	assert_int(_store.write(SaveFixture.full_save())).is_equal(OK)
	assert_bool(_store.exists()).is_true()
	var r: SaveDecodeResult = _store.read()
	assert_bool(r.is_ok()).is_true()
	assert_dict(SaveCodec.to_dict(r.data)).is_equal(SaveCodec.to_dict(SaveFixture.full_save()))


func test_write_leaves_no_temp_file() -> void:
	_store.write(SaveFixture.full_save())
	assert_bool(FileAccess.file_exists(_store.temp_path())).is_false()


func test_write_replaces_the_previous_save() -> void:
	_store.write(SaveFixture.full_save())
	_store.write(SaveData.new())
	assert_dict(SaveCodec.to_dict(_store.read().data)).is_equal(SaveCodec.to_dict(SaveData.new()))


func test_write_creates_a_missing_directory() -> void:
	var nested := SaveStore.new(_dir.path_join("a/b"))
	assert_int(nested.write(SaveData.new())).is_equal(OK)
	assert_bool(nested.exists()).is_true()


func test_failed_temp_write_leaves_the_old_save_intact() -> void:
	_store.write(SaveFixture.full_save())
	var before: String = _read_raw(_store.path())
	# A directory where the temp file should go makes opening it fail.
	DirAccess.make_dir_absolute(_store.temp_path())
	var err: Error = _store.write(SaveData.new())
	assert_int(err).is_not_equal(OK)
	assert_str(_read_raw(_store.path())).is_equal(before)
	assert_dict(SaveCodec.to_dict(_store.read().data)).is_equal(
		SaveCodec.to_dict(SaveFixture.full_save()))


func test_failed_temp_write_without_an_old_save_creates_nothing() -> void:
	DirAccess.make_dir_absolute(_store.temp_path())
	assert_int(_store.write(SaveData.new())).is_not_equal(OK)
	assert_bool(_store.exists()).is_false()


func test_corrupt_save_is_renamed_and_reported() -> void:
	_write_raw("{ this is not json")
	var r: SaveDecodeResult = _store.read()
	assert_int(r.status).is_equal(SaveDecodeResult.Status.CORRUPT)
	assert_bool(_store.exists()).is_false()
	assert_bool(FileAccess.file_exists(_store.corrupt_path())).is_true()
	assert_str(_read_raw(_store.corrupt_path())).is_equal("{ this is not json")


func test_json_that_is_not_an_object_counts_as_corrupt() -> void:
	_write_raw("[1, 2, 3]")
	assert_int(_store.read().status).is_equal(SaveDecodeResult.Status.CORRUPT)
	assert_bool(FileAccess.file_exists(_store.corrupt_path())).is_true()


func test_a_newer_corrupt_file_replaces_an_older_one() -> void:
	_write_raw("first bad")
	_store.read()
	_write_raw("second bad")
	_store.read()
	assert_str(_read_raw(_store.corrupt_path())).is_equal("second bad")


func test_too_new_save_is_refused_and_left_untouched() -> void:
	var d: Dictionary = SaveCodec.to_dict(SaveFixture.full_save())
	d["version"] = SaveData.VERSION + 1
	var text: String = JSON.stringify(d)
	_write_raw(text)
	var r: SaveDecodeResult = _store.read()
	assert_int(r.status).is_equal(SaveDecodeResult.Status.TOO_NEW)
	assert_bool(_store.exists()).is_true()
	assert_str(_read_raw(_store.path())).is_equal(text)
	assert_bool(FileAccess.file_exists(_store.corrupt_path())).is_false()


func test_delete_removes_the_save_and_any_temp_file() -> void:
	_store.write(SaveData.new())
	var f: FileAccess = FileAccess.open(_store.temp_path(), FileAccess.WRITE)
	f.store_string("partial")
	f.close()
	assert_bool(_store.delete()).is_true()
	assert_bool(_store.exists()).is_false()
	assert_bool(FileAccess.file_exists(_store.temp_path())).is_false()


func test_delete_without_a_save_is_fine() -> void:
	assert_bool(_store.delete()).is_true()


func test_only_save_store_touches_file_access_in_game_code() -> void:
	var offenders: Array[String] = []
	for path: String in _gd_files("res://src"):
		if path == "res://src/save/save_store.gd":
			continue
		if FileAccess.get_file_as_string(path).contains("FileAccess"):
			offenders.append(path)
	assert_array(offenders).is_empty()


static func _gd_files(root: String) -> Array[String]:
	var out: Array[String] = []
	for sub: String in DirAccess.get_directories_at(root):
		out.append_array(_gd_files(root.path_join(sub)))
	for f: String in DirAccess.get_files_at(root):
		if f.ends_with(".gd"):
			out.append(root.path_join(f))
	return out
