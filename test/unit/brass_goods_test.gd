extends GdUnitTestSuite
## Slice 4.5 chunk 5 (plan section 4.6), the pure half: who sells what, when
## it runs out, the Ledger's lines, the hat's tag and the Smelling Salts on a
## party. Play is in test/slow/brass_shop_test.gd.

const C: StringName = &"citadel"


func test_every_good_is_sold_by_exactly_one_keeper() -> void:
	var sold: Array[StringName] = []
	for shop: StringName in BrassGoods.SHOPS[C]:
		assert_bool(WorldMap.has_scene(shop)).override_failure_message(String(shop)).is_true()
		assert_str(String(BrassGoods.region_of(shop))).is_equal("citadel")
		sold.append_array(BrassGoods.for_shop(shop))
	sold.append_array(BrassGoods.POT_GOODS)
	assert_int(sold.size()).is_equal(16)
	assert_array(sold).contains_exactly_in_any_order(BrassGoods.NAMES.keys())


func test_the_other_keepers_sell_nothing() -> void:
	assert_array(BrassGoods.for_shop(&"madame_fortuna")).is_empty()
	assert_str(String(BrassGoods.region_of(&"madame_fortuna"))).is_empty()


func test_every_good_has_its_plan_price_and_an_effect() -> void:
	var e := EconomyTuning.new()
	var prices: Dictionary = {
		BrassGoods.TONIC: 10, BrassGoods.SALTS: 30, BrassGoods.CERTIFICATE: 60,
		BrassGoods.PURSE: 30, BrassGoods.POT: 30, BrassGoods.SOUP: 5, BrassGoods.CANDLE: 5,
		BrassGoods.EELS: 2, BrassGoods.EEL_LICENCE: 3, BrassGoods.MUD_IOU: 3,
		GagItems.EEL: 5, GagItems.HAT: 10, GagItems.SHOE: 15, GagItems.DENT: 1,
		GagItems.STAMP: 10, GagItems.WIG: 15,
	}
	for id: StringName in BrassGoods.NAMES:
		assert_int(e.good_price(id)).override_failure_message(String(id)).is_equal(prices[id])
		assert_str(e.good_effect(id)).is_not_empty()
	assert_int(e.good_price(&"nonsense")).is_equal(0)


func test_giving_stops_at_each_goods_limit() -> void:
	var data := SaveData.new()
	for i: int in 3:
		assert_bool(BrassGoods.give(data, BrassGoods.TONIC, C, 3)).is_true()
	assert_bool(BrassGoods.give(data, BrassGoods.TONIC, C, 3)).is_false()
	assert_int(data.tonics).is_equal(3)
	assert_bool(BrassGoods.give(data, BrassGoods.SOUP, C, 3)).is_false()  # no pot yet
	assert_bool(BrassGoods.give(data, BrassGoods.MUD_IOU, C, 3)).is_false()  # not signed yet
	data.mud_kid.stage = MudKid.MEDICINE
	for id: StringName in BrassGoods.NAMES:
		if id in [BrassGoods.TONIC, BrassGoods.SOUP]:
			continue
		assert_bool(BrassGoods.give(data, id, C, 3)).override_failure_message(String(id)).is_true()
		assert_bool(BrassGoods.give(data, id, C, 3)).override_failure_message(String(id)).is_false()
	assert_bool(BrassGoods.give(data, BrassGoods.SOUP, C, 3)).is_true()
	assert_bool(BrassGoods.give(data, BrassGoods.SOUP, C, 3)).is_false()
	assert_array(data.health_certificates).is_equal([C])
	assert_array(data.purse_extensions).is_equal([C])
	assert_array(data.soup_pots).is_equal([C])
	assert_int(data.salts).is_equal(1)
	assert_array(data.gags_owned).contains_exactly_in_any_order(GagItems.IDS)


func test_nothing_lasting_where_the_region_sells_none_and_nothing_unknown() -> void:
	var data := SaveData.new()
	for id: StringName in BrassGoods.LASTING:
		assert_bool(BrassGoods.give(data, id, &"test_field", 3)).is_false()
	assert_bool(BrassGoods.give(data, &"nonsense", C, 3)).is_false()
	assert_array(data.gags_owned).is_empty()


func test_row_states() -> void:
	var data := SaveData.new()
	var state := func(id: StringName) -> int: return BrassGoods.row_state(data, id, C, 3, 5)
	data.wallet.coins = 4
	assert_int(state.call(BrassGoods.CANDLE)).is_equal(ShopRules.RowState.CANT_AFFORD)
	data.wallet.coins = 5
	assert_int(state.call(BrassGoods.CANDLE)).is_equal(ShopRules.RowState.AVAILABLE)
	assert_int(state.call(BrassGoods.SOUP)).is_equal(ShopRules.RowState.LOCKED)
	data.until_rest.append(BrassGoods.CANDLE)
	assert_int(state.call(BrassGoods.CANDLE)).is_equal(ShopRules.RowState.OWNED)


# --- the Ledger ---

func test_the_ledger_ticks_what_is_bought_and_lists_what_is_carried() -> void:
	var data := SaveData.new()
	data.region(C)
	var lines: Array[String] = AuditLedger.lines(data, LootCurve.new(), {}, {})
	assert_str(lines[-1]).is_equal(
		"  For sale: [ ] Certificate of Health, [ ] Purse Extension, [ ] Soup Pot")
	data.purse_extensions.append(C)
	data.tonics = 2
	data.salts = 1
	data.until_rest.assign([BrassGoods.SOUP, BrassGoods.CANDLE])
	lines = AuditLedger.lines(data, LootCurve.new(), {}, {})
	assert_array(lines.slice(-3)).is_equal([
		"  For sale: [ ] Certificate of Health, [x] Purse Extension, [ ] Soup Pot",
		"Carried: Tonic 2, Smelling Salts",
		"Until the next rest: Regulation Soup, Untaxed Candle",
	])


func test_a_region_that_sells_nothing_lasting_has_no_such_line() -> void:
	assert_str(BrassGoods.for_sale_line(SaveData.new(), &"test_field")).is_empty()


# --- the tag and the dialogue's question ---

func test_the_tag_grows_a_line_a_look_and_stops_at_its_last() -> void:
	assert_str(GagItems.tag_text(1)).is_equal(GagItems.TAG_LINES[0])
	for i: int in range(1, GagItems.TAG_LINES.size() + 1):
		assert_int(GagItems.tag_text(i).split("\n").size()).is_equal(i)
	assert_str(GagItems.tag_text(99)).is_equal("\n".join(GagItems.TAG_LINES))


func test_dialogue_can_ask_what_is_owned_and_only_that() -> void:
	var data := SaveData.new()
	var ctx := DialogueContext.make("brute", data)
	assert_bool(ctx.owns("eel_licensed")).is_false()
	assert_bool(ctx.owns("soup_pot")).is_false()
	data.gags_owned.append(GagItems.EEL)
	data.soup_pots.append(C)
	assert_bool(ctx.owns("eel_licensed")).is_true()
	assert_bool(ctx.owns("soup_pot")).is_true()
	assert_bool(ctx.owns("tonic")).is_false()


# --- the salts on a party ---

func test_a_revived_hero_stands_alone_and_safe_for_a_while() -> void:
	var party := PartyState.new(Tuning.hero(&"brute"), Tuning.hero(&"gunslinger"))
	party.slots[1].health.damage(999.0)
	party.slots[0].health.damage(999.0)
	assert_int(party.standing_count()).is_equal(0)
	party.revive_active(0.3, 1.5)
	assert_float(party.slots[0].health.current).is_equal_approx(42.0, 0.001)
	assert_bool(party.slots[1].is_dead()).is_true()
	assert_float(party.apply_damage(10.0)).is_equal(0.0)
	assert_float(party.apply_damage(10.0, true)).is_equal(0.0)
	party.tick(1.4)
	assert_float(party.apply_damage(10.0)).is_equal(0.0)
	party.tick(0.2)
	assert_float(party.apply_damage(10.0)).is_equal(10.0)
