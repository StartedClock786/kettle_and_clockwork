extends GdUnitTestSuite
## Slice 4.5 chunk 0, plan section 4.9: save version 4. The new keys default
## and round-trip; bad values are clamped or dropped; an older save starts
## with an empty purse and with the Gunsmith's stall at the lowest level that
## sells every move it already owns.

const SLICE3_V2_SAVE: String = "res://test/fixtures/slice3_save_v2.json"


func _decode(text: String) -> SaveDecodeResult:
	var r: SaveDecodeResult = SaveCodec.decode(text)
	assert_int(r.status).is_equal(SaveDecodeResult.Status.OK)
	return r


func _v3_owning(ids: Array) -> SaveData:
	return _decode(JSON.stringify({"version": 3, "upgrades_owned": ids})).data


func _full() -> SaveData:
	var d: SaveData = SaveFixture.full_save()
	d.purse_extensions = [&"citadel"]
	d.wallet.coin_limit = Wallet.limit_for(1)
	d.wallet.add_coins(412)
	d.set_stall_level(&"gunsmith", 2)
	d.campfire_level = 3
	d.tonics = 2
	d.salts = 1
	d.until_rest = [&"soup", &"candle"]
	d.health_certificates = [&"citadel"]
	d.soup_pots = [&"citadel"]
	d.gags_owned = [GagItems.SHOE, GagItems.EEL]
	return d


func test_new_game_defaults() -> void:
	var d := SaveData.new()
	assert_int(d.wallet.coins).is_equal(0)
	assert_int(d.stall_level(&"gunsmith")).is_equal(1)
	assert_int(d.campfire_level).is_equal(1)
	assert_int(d.tonics).is_equal(0)
	assert_int(d.salts).is_equal(0)
	for list: Array in [d.until_rest, d.health_certificates, d.purse_extensions,
			d.soup_pots, d.gags_owned]:
		assert_array(list).is_empty()


func test_lists_are_not_shared_between_saves() -> void:
	var a := SaveData.new()
	var b := SaveData.new()
	a.until_rest.append(&"soup")
	a.gags_owned.append(GagItems.EEL)
	a.set_stall_level(&"gunsmith", 3)
	assert_array(b.until_rest).is_empty()
	assert_array(b.gags_owned).is_empty()
	assert_int(b.stall_level(&"gunsmith")).is_equal(1)


func test_round_trip_keeps_every_new_key() -> void:
	var d: SaveData = _full()
	var back: SaveData = _decode(SaveCodec.encode(d)).data
	assert_int(back.wallet.coins).is_equal(412)
	assert_int(back.wallet.coin_limit).is_equal(450)
	assert_int(back.stall_level(&"gunsmith")).is_equal(2)
	assert_int(back.campfire_level).is_equal(3)
	assert_int(back.tonics).is_equal(2)
	assert_int(back.salts).is_equal(1)
	assert_array(back.until_rest).is_equal([&"soup", &"candle"])
	assert_array(back.health_certificates).is_equal([&"citadel"])
	assert_array(back.purse_extensions).is_equal([&"citadel"])
	assert_array(back.soup_pots).is_equal([&"citadel"])
	assert_array(back.gags_owned).is_equal([GagItems.SHOE, GagItems.EEL])
	assert_dict(SaveCodec.to_dict(back)).is_equal(SaveCodec.to_dict(d))


func test_bad_values_are_clamped_or_dropped() -> void:
	var d: SaveData = _decode(JSON.stringify({"version": 4,
		"wallet": {"coins": 9999},
		"stall_levels": {"gunsmith": 9, "fishmonger": 2},
		"campfire_level": 0, "tonics": 50, "salts": 3,
		"until_rest": ["soup", "porridge", "soup", 4],
		"health_certificates": ["citadel", "citadel", "atlantis"],
		"purse_extensions": "lots", "soup_pots": ["atlantis"],
		"gags_owned": ["left_shoe", "right_shoe"]})).data
	assert_int(d.wallet.coins).is_equal(350)
	assert_int(d.stall_level(&"gunsmith")).is_equal(3)
	assert_bool(d.stall_levels.has(&"fishmonger")).is_false()
	assert_int(d.campfire_level).is_equal(1)
	assert_int(d.tonics).is_equal(3)
	assert_int(d.salts).is_equal(1)
	assert_array(d.until_rest).is_equal([&"soup"])
	assert_array(d.health_certificates).is_equal([&"citadel"])
	assert_array(d.purse_extensions).is_empty()
	assert_array(d.soup_pots).is_empty()
	assert_array(d.gags_owned).is_equal([GagItems.SHOE])


func test_negative_and_wrongly_typed_values_take_defaults() -> void:
	var d: SaveData = _decode(JSON.stringify({"version": 4, "wallet": {"coins": -5},
		"stall_levels": 3, "campfire_level": "high", "tonics": -1, "salts": null})).data
	assert_int(d.wallet.coins).is_equal(0)
	assert_int(d.stall_level(&"gunsmith")).is_equal(1)
	assert_int(d.campfire_level).is_equal(1)
	assert_int(d.tonics).is_equal(0)
	assert_int(d.salts).is_equal(0)


# --- migration ---

func test_an_old_save_gets_the_stall_level_its_moves_imply() -> void:
	assert_int(_v3_owning([]).stall_level(&"gunsmith")).is_equal(1)
	assert_int(_v3_owning(["gs_ricochet_2", "gs_heavy_rounds", "gs_wide_volley"]) \
		.stall_level(&"gunsmith")).is_equal(1)
	assert_int(_v3_owning(["gs_ricochet_2", "gs_ricochet_3"]) \
		.stall_level(&"gunsmith")).is_equal(2)
	assert_int(_v3_owning(["gs_ricochet_2", "gs_ricochet_3", "gs_heavy_rounds",
		"gs_wide_volley", "gs_flare_round"]).stall_level(&"gunsmith")).is_equal(3)


func test_every_owned_move_is_sold_at_the_migrated_level() -> void:
	# The migration's own table agrees with the catalog.
	var catalog: UpgradeCatalog = load("res://src/data/upgrade_catalog.tres")
	for def: UpgradeDef in catalog.upgrades:
		var d: SaveData = _v3_owning([String(def.id)])
		assert_int(d.stall_level(&"gunsmith")).override_failure_message(def.id) \
				.is_equal(StallRules.level_for(def.tier))


func test_an_old_save_starts_with_an_empty_purse_and_keeps_its_wallet() -> void:
	var r: SaveDecodeResult = _decode(FileAccess.get_file_as_string(SLICE3_V2_SAVE))
	assert_int(r.file_version).is_equal(2)
	assert_int(r.data.wallet.coins).is_equal(0)
	assert_int(r.data.wallet.cores).is_equal(5)
	assert_int(r.data.campfire_level).is_equal(1)
	# The older steps still run first.
	assert_array(r.data.stamps).is_equal([&"collateral", &"off_with_his_head"])


func test_a_version1_save_runs_through_every_step() -> void:
	var r: SaveDecodeResult = _decode(FileAccess.get_file_as_string(SaveFixture.SLICE2_V1_SAVE))
	assert_int(r.file_version).is_equal(1)
	assert_int(r.data.poops_dropped).is_equal(1)
	assert_int(r.data.stall_level(&"gunsmith")).is_equal(1)
	assert_int(r.data.wallet.coins).is_equal(0)


func test_a_version4_save_is_not_migrated_again() -> void:
	# Level 1 with a master owned cannot happen in play; it is left alone.
	var d: SaveData = _decode(JSON.stringify({"version": 4,
		"upgrades_owned": ["gs_flare_round"], "stall_levels": {"gunsmith": 1}})).data
	assert_int(d.stall_level(&"gunsmith")).is_equal(1)
