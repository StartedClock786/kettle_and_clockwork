extends GdUnitTestSuite
## Slice 2 plan sections 4.2 and 4.6: automatic Shard-to-Core conversion,
## materials and atomic spending.

var _w: Wallet


func before_test() -> void:
	_w = Wallet.new()


func test_new_wallet_is_empty() -> void:
	assert_int(_w.shards).is_equal(0)
	assert_int(_w.cores).is_equal(0)
	assert_int(_w.material(Wallet.BRASS_SCRAP)).is_equal(0)


func test_nine_plus_one_shard_makes_a_core() -> void:
	_w.add_shards(9)
	assert_int(_w.cores).is_equal(0)
	assert_int(_w.shards).is_equal(9)
	assert_int(_w.add_shards(1)).is_equal(1)
	assert_int(_w.cores).is_equal(1)
	assert_int(_w.shards).is_equal(0)


func test_twenty_five_shards_make_two_cores_and_five_left() -> void:
	assert_int(_w.add_shards(25)).is_equal(2)
	assert_int(_w.cores).is_equal(2)
	assert_int(_w.shards).is_equal(5)


func test_challenge_payout_carries_into_a_core() -> void:
	_w.add_shards(7)
	_w.add_shards(5)  # challenge_shards default
	assert_int(_w.cores).is_equal(1)
	assert_int(_w.shards).is_equal(2)


func test_one_at_a_time_never_reaches_ten() -> void:
	for i: int in 37:
		_w.add_shards(1)
		assert_int(_w.shards).is_less(Wallet.SHARDS_PER_CORE)
	assert_int(_w.cores).is_equal(3)
	assert_int(_w.shards).is_equal(7)


func test_non_positive_amounts_are_ignored() -> void:
	_w.add_shards(0)
	_w.add_shards(-4)
	_w.add_cores(-1)
	_w.add_material(Wallet.BRASS_SCRAP, -2)
	assert_int(_w.shards).is_equal(0)
	assert_int(_w.cores).is_equal(0)
	assert_int(_w.material(Wallet.BRASS_SCRAP)).is_equal(0)


func test_cores_and_materials_add_up() -> void:
	_w.add_cores(2)
	_w.add_material(Wallet.BRASS_SCRAP, 3)
	_w.add_material(Wallet.BRASS_SCRAP, 1)
	_w.add_material(Wallet.WAX_SEAL, 1)
	assert_int(_w.cores).is_equal(2)
	assert_int(_w.material(Wallet.BRASS_SCRAP)).is_equal(4)
	assert_int(_w.material(Wallet.WAX_SEAL)).is_equal(1)


func test_can_afford() -> void:
	_w.add_cores(1)
	_w.add_material(Wallet.BRASS_SCRAP, 2)
	assert_bool(_w.can_afford({&"cores": 1, &"brass_scrap": 2})).is_true()
	assert_bool(_w.can_afford({&"cores": 1, &"brass_scrap": 3})).is_false()
	assert_bool(_w.can_afford({&"cores": 2})).is_false()
	assert_bool(_w.can_afford({&"wax_seal": 1})).is_false()
	assert_bool(_w.can_afford({})).is_true()


func test_spend_takes_the_exact_cost() -> void:
	_w.add_cores(3)
	_w.add_material(Wallet.BRASS_SCRAP, 5)
	_w.add_shards(4)
	assert_bool(_w.spend({&"cores": 1, &"brass_scrap": 2})).is_true()
	assert_int(_w.cores).is_equal(2)
	assert_int(_w.material(Wallet.BRASS_SCRAP)).is_equal(3)
	assert_int(_w.shards).is_equal(4)


func test_spend_fails_atomically_when_a_material_is_short() -> void:
	_w.add_cores(1)
	_w.add_material(Wallet.BRASS_SCRAP, 1)
	assert_bool(_w.spend({&"cores": 1, &"brass_scrap": 2})).is_false()
	assert_int(_w.cores).is_equal(1)
	assert_int(_w.material(Wallet.BRASS_SCRAP)).is_equal(1)


func test_spend_fails_atomically_when_cores_are_short() -> void:
	_w.add_material(Wallet.BRASS_SCRAP, 3)
	_w.add_material(Wallet.WAX_SEAL, 1)
	assert_bool(_w.spend({&"brass_scrap": 2, &"wax_seal": 1, &"cores": 1})).is_false()
	assert_int(_w.material(Wallet.BRASS_SCRAP)).is_equal(3)
	assert_int(_w.material(Wallet.WAX_SEAL)).is_equal(1)
