extends GdUnitTestSuite
## Slice 2 plan section 4.6: buying Gunsmith upgrades.

const Fx = preload("res://test/unit/gunsmith_catalog_fixture.gd")

var _u: UpgradeState


func before_test() -> void:
	_u = UpgradeState.new(Fx.catalog())


func test_catalog_has_the_four_gunsmith_upgrades_in_order() -> void:
	assert_array(_u.ids()).contains_exactly(
			[Fx.RICOCHET_2, Fx.RICOCHET_3, Fx.HEAVY_ROUNDS, Fx.WIDE_VOLLEY])
	assert_bool(_u.spec(Fx.WIDE_VOLLEY).optional).is_true()
	assert_bool(_u.spec(Fx.RICOCHET_2).optional).is_false()


func test_nothing_owned_at_start() -> void:
	for id: StringName in _u.ids():
		assert_bool(_u.is_owned(id)).is_false()


func test_ricochet_3_is_locked_without_ricochet_2() -> void:
	var w := Fx.rich_wallet()
	assert_bool(_u.is_unlocked(Fx.RICOCHET_3)).is_false()
	assert_bool(_u.can_buy(Fx.RICOCHET_3, w)).is_false()
	assert_bool(_u.buy(Fx.RICOCHET_3, w)).is_false()
	assert_int(w.cores).is_equal(10)
	assert_bool(_u.buy(Fx.RICOCHET_2, w)).is_true()
	assert_bool(_u.is_unlocked(Fx.RICOCHET_3)).is_true()
	assert_bool(_u.can_buy(Fx.RICOCHET_3, w)).is_true()


func test_buying_spends_the_exact_cost() -> void:
	var w := Fx.rich_wallet()
	assert_bool(_u.buy(Fx.RICOCHET_2, w)).is_true()
	assert_int(w.cores).is_equal(9)
	assert_int(w.material(&"brass_scrap")).is_equal(18)
	assert_bool(_u.buy(Fx.WIDE_VOLLEY, w)).is_true()
	assert_int(w.cores).is_equal(8)
	assert_int(w.material(&"wax_seal")).is_equal(4)
	assert_int(w.material(&"brass_scrap")).is_equal(18)


func test_owned_upgrade_is_not_rebuyable() -> void:
	var w := Fx.rich_wallet()
	assert_bool(_u.buy(Fx.HEAVY_ROUNDS, w)).is_true()
	assert_bool(_u.can_buy(Fx.HEAVY_ROUNDS, w)).is_false()
	assert_bool(_u.buy(Fx.HEAVY_ROUNDS, w)).is_false()
	assert_int(w.cores).is_equal(9)
	assert_int(_u.owned.size()).is_equal(1)


func test_cannot_buy_when_short_and_nothing_changes() -> void:
	var w := Wallet.new()
	w.add_cores(1)
	w.add_coins(8)
	w.add_material(&"brass_scrap", 1)
	assert_bool(_u.can_buy(Fx.RICOCHET_2, w)).is_false()
	assert_bool(_u.buy(Fx.RICOCHET_2, w)).is_false()
	assert_bool(_u.is_owned(Fx.RICOCHET_2)).is_false()
	assert_int(w.cores).is_equal(1)
	assert_int(w.material(&"brass_scrap")).is_equal(1)
	assert_int(w.coins).is_equal(8)


func test_wide_volley_needs_a_wax_seal() -> void:
	var w := Wallet.new()
	w.add_cores(5)
	w.add_coins(8)
	w.add_material(&"brass_scrap", 10)
	assert_bool(_u.can_buy(Fx.WIDE_VOLLEY, w)).is_false()
	w.add_material(&"wax_seal", 1)
	assert_bool(_u.can_buy(Fx.WIDE_VOLLEY, w)).is_true()


func test_required_upgrades_never_need_wax_seal() -> void:
	for id: StringName in _u.ids():
		var s: UpgradeSpec = _u.spec(id)
		if not s.optional:
			assert_bool(s.cost.has(&"wax_seal")).override_failure_message(
					"%s needs a Wax Seal" % id).is_false()


func test_unknown_upgrade_cannot_be_bought() -> void:
	var w := Fx.rich_wallet()
	assert_bool(_u.can_buy(&"nope", w)).is_false()
	assert_bool(_u.buy(&"nope", w)).is_false()
	assert_int(w.cores).is_equal(10)


func test_three_required_upgrades_cost_three_cores_seven_scrap_and_28_brass() -> void:
	var w := Wallet.new()
	w.add_cores(3)
	w.add_coins(28)
	w.add_material(&"brass_scrap", 7)
	assert_bool(_u.buy(Fx.RICOCHET_2, w)).is_true()
	assert_bool(_u.buy(Fx.RICOCHET_3, w)).is_true()
	assert_bool(_u.buy(Fx.HEAVY_ROUNDS, w)).is_true()
	assert_int(w.cores).is_equal(0)
	assert_int(w.material(&"brass_scrap")).is_equal(0)
	assert_int(w.coins).is_equal(0)
