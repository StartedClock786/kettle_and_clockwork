extends GdUnitTestSuite
## Slice 3 chunk 12 (plan section 4.10): StampBook, the Appointment Slip. A
## stamp goes on only while the slip has fewer than 3 and once per source;
## stamps are the save's own list; the first stamp issues the slip (flag)
## unless the clerk already did, and the third fills it (flag).


func _book(data: SaveData = null) -> StampBook:
	return StampBook.new(data if data != null else SaveData.new())


func test_a_new_slip_is_empty() -> void:
	var b := _book()
	assert_int(b.count()).is_equal(0)
	assert_bool(b.is_full()).is_false()
	assert_bool(b.is_kept()).is_false()
	assert_array(b.sources()).is_empty()
	assert_int(StampBook.SLOTS).is_equal(3)


func test_a_stamp_goes_on_and_is_saved_per_source() -> void:
	var data := SaveData.new()
	var b := _book(data)
	assert_bool(b.give_stamp(&"notary_bakers_row")).is_true()
	assert_int(b.count()).is_equal(1)
	assert_bool(b.has_stamp(&"notary_bakers_row")).is_true()
	assert_array(data.stamps).is_equal([&"notary_bakers_row"])


func test_a_source_stamps_only_once() -> void:
	var b := _book()
	b.give_stamp(&"a")
	assert_bool(b.can_stamp(&"a")).is_false()
	assert_bool(b.give_stamp(&"a")).is_false()
	assert_array(b.sources()).is_equal([&"a"])


func test_no_stamp_once_the_slip_has_three() -> void:
	var b := _book()
	for src: StringName in [&"a", &"b", &"c"]:
		assert_bool(b.give_stamp(src)).is_true()
	assert_bool(b.is_full()).is_true()
	assert_bool(b.can_stamp(&"d")).is_false()
	assert_bool(b.give_stamp(&"d")).is_false()
	assert_array(b.sources()).is_equal([&"a", &"b", &"c"])


func test_an_empty_source_never_stamps() -> void:
	var b := _book()
	assert_bool(b.give_stamp(&"")).is_false()
	assert_int(b.count()).is_equal(0)


func test_the_book_works_on_the_saves_own_list() -> void:
	var data := SaveData.new()
	_book(data).give_stamp(&"a")
	# A second book on the same save sees it and refuses the same source.
	var other := _book(data)
	assert_int(other.count()).is_equal(1)
	assert_bool(other.give_stamp(&"a")).is_false()


func test_the_first_stamp_issues_the_slip() -> void:
	var data := SaveData.new()
	var b := _book(data)
	b.give_stamp(&"a")
	assert_array(b.raised).is_equal([StampBook.ISSUED_FLAG])
	assert_bool(data.flag(StampBook.ISSUED_FLAG)).is_true()
	b.give_stamp(&"b")
	assert_array(b.raised).is_empty()


func test_a_slip_the_clerk_issued_is_not_issued_again() -> void:
	var data := SaveData.new()
	data.set_flag(StampBook.ISSUED_FLAG, true)
	var b := _book(data)
	b.give_stamp(&"a")
	assert_array(b.raised).is_empty()


func test_the_third_stamp_fills_the_slip() -> void:
	var data := SaveData.new()
	var b := _book(data)
	b.give_stamp(&"a")
	b.give_stamp(&"b")
	assert_bool(data.flag(StampBook.FULL_FLAG)).is_false()
	b.give_stamp(&"c")
	assert_array(b.raised).is_equal([StampBook.FULL_FLAG])
	assert_bool(data.flag(StampBook.FULL_FLAG)).is_true()


func test_a_refused_stamp_raises_nothing() -> void:
	var b := _book()
	b.give_stamp(&"a")
	b.give_stamp(&"a")
	assert_array(b.raised).is_empty()


func test_kept_reads_the_appointment_flag() -> void:
	var data := SaveData.new()
	data.set_flag(StampBook.KEPT_FLAG, true)
	assert_bool(_book(data).is_kept()).is_true()


func test_the_flag_and_item_names_match_the_plan() -> void:
	assert_str(String(StampBook.KEPT_FLAG)).is_equal("appointment_kept")
	assert_str(String(StampBook.SLIP)).is_equal("appointment_slip")


func test_stamps_round_trip_in_the_save() -> void:
	var data := SaveData.new()
	var b := _book(data)
	b.give_stamp(&"a")
	b.give_stamp(&"b")
	var back: SaveData = SaveCodec.decode(SaveCodec.encode(data)).data
	assert_array(back.stamps).is_equal([&"a", &"b"])
	assert_bool(back.flag(StampBook.ISSUED_FLAG)).is_true()
	assert_bool(_book(back).give_stamp(&"a")).is_false()


# --- F2 (section 4.15) ---

func test_the_f2_stamps_line() -> void:
	var data := SaveData.new()
	var b := _book(data)
	assert_str(DebugReadout.stamps_line(b)).is_equal("")
	b.give_stamp(&"notary_bakers_row")
	b.give_stamp(&"debug_1")
	assert_str(DebugReadout.stamps_line(b)).is_equal("Stamps: 2/3 (notary_bakers_row, debug_1)")
	b.give_stamp(&"debug_2")
	data.set_flag(StampBook.KEPT_FLAG, true)
	assert_str(DebugReadout.stamps_line(b)) \
		.is_equal("Stamps: 3/3 (notary_bakers_row, debug_1, debug_2), appointment kept")
