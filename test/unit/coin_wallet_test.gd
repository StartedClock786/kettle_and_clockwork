extends GdUnitTestSuite
## Slice 4.5 chunk 0, plan sections 2 (row 19) and 3: Brass Coins in the
## wallet, the purse's limit, and costs that mix coins with the rest.


func test_a_new_wallet_holds_no_coins_and_takes_350() -> void:
	var w := Wallet.new()
	assert_int(w.coins).is_equal(0)
	assert_int(w.coin_limit).is_equal(350)
	assert_int(w.coin_room()).is_equal(350)


func test_each_extension_adds_100() -> void:
	assert_array([0, 1, 6, -1].map(func(n: int) -> int: return Wallet.limit_for(n))) \
			.is_equal([350, 450, 950, 350])


func test_the_purse_stops_exactly_at_its_limit_and_says_what_it_took() -> void:
	var w := Wallet.new()
	assert_int(w.add_coins(345)).is_equal(345)
	assert_int(w.add_coins(9)).is_equal(5)
	assert_int(w.coins).is_equal(350)
	assert_int(w.add_coins(9)).is_equal(0)
	assert_int(w.add_coins(-4)).is_equal(0)
	assert_int(w.coins).is_equal(350)


func test_a_lowered_limit_takes_nothing_away() -> void:
	var w := Wallet.new()
	w.add_coins(300)
	w.coin_limit = 100
	assert_int(w.coins).is_equal(300)
	assert_int(w.coin_room()).is_equal(0)
	assert_int(w.add_coins(5)).is_equal(0)
	assert_int(w.coins).is_equal(300)


func test_a_mixed_cost_spends_all_or_nothing() -> void:
	var cost: Dictionary = {&"cores": 1, &"brass_scrap": 2, &"coins": 8}
	var w := Wallet.new()
	w.add_cores(1)
	w.add_material(Wallet.BRASS_SCRAP, 2)
	w.add_coins(7)
	assert_bool(w.can_afford(cost)).is_false()
	assert_bool(w.spend(cost)).is_false()
	assert_array([w.cores, w.material(Wallet.BRASS_SCRAP), w.coins]).is_equal([1, 2, 7])
	w.add_coins(3)
	assert_bool(w.spend(cost)).is_true()
	assert_array([w.cores, w.material(Wallet.BRASS_SCRAP), w.coins]).is_equal([0, 0, 2])


func test_coins_are_not_a_material() -> void:
	var w := Wallet.new()
	w.add_coins(12)
	assert_int(w.amount_of(Wallet.COINS)).is_equal(12)
	assert_dict(w.materials).is_empty()


func test_a_price_in_coins_reads_as_brass() -> void:
	assert_str(ShopRules.cost_text({&"coins": 8, &"brass_scrap": 2, &"cores": 1})) \
			.is_equal("1 Core, 2 Brass Scrap, 8 Brass")
	assert_str(ShopRules.cost_text({&"coins": 1})).is_equal("1 Brass")
