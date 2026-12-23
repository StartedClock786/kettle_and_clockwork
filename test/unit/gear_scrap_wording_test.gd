extends GdUnitTestSuite
## Slice 4.5 chunk 1 (plan section 4.7): the material a player reads as Gear
## Scrap. Its save id stays brass_scrap.

const ROOTS: Array[String] = ["res://src", "res://scenes", "res://dialogue"]


func _files(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for sub: String in DirAccess.get_directories_at(dir):
		out.append_array(_files(dir.path_join(sub)))
	for file: String in DirAccess.get_files_at(dir):
		if file.get_extension() in ["gd", "tscn", "tres", "dialogue"]:
			out.append(dir.path_join(file))
	return out


func test_no_file_says_brass_scrap() -> void:
	var bad: Array[String] = []
	var seen: int = 0
	for root: String in ROOTS:
		for path: String in _files(root):
			seen += 1
			if FileAccess.get_file_as_string(path).to_lower().contains("brass scrap"):
				bad.append(path)
	assert_int(seen).is_greater(100)
	assert_array(bad).is_empty()


func test_every_place_that_names_it_says_gear_scrap() -> void:
	assert_str(PickupRules.kind_name(PickupRules.Kind.BRASS_SCRAP)).is_equal("Gear Scrap")
	assert_str(ShopRules.cost_text({&"brass_scrap": 2})).is_equal("2 Gear Scrap")
	var w := Wallet.new()
	w.add_material(Wallet.BRASS_SCRAP, 2)
	assert_str(String(WalletFlash.lines_for(w)[2][0])).is_equal("Gear Scrap 2")
	assert_str(String(Wallet.BRASS_SCRAP)).is_equal("brass_scrap")


func test_the_debug_wallet_line_shows_brass_and_tonics() -> void:
	var w := Wallet.new()
	w.add_coins(24)
	assert_str(DebugReadout.wallet_line(w, 2)).ends_with("24 Brass, 2 Tonics")
