extends GdUnitTestSuite
## Slice 2 plan section 3 rule 3 and section 4.6: upgradeable stats are the
## live base value plus owned upgrades.

const Fx = preload("res://test/unit/gunsmith_catalog_fixture.gd")

var _base: Dictionary
var _u: UpgradeState
var _w: Wallet
var _r: StatResolver


func before_test() -> void:
	_base = Fx.base_values()
	_u = UpgradeState.new(Fx.catalog())
	_w = Fx.rich_wallet()
	_r = StatResolver.new(func(key: StringName) -> float: return _base[key], _u)


func test_base_values_with_nothing_owned() -> void:
	assert_int(_r.int_value(Fx.MAX_BOUNCES)).is_equal(1)
	assert_float(_r.value(Fx.SHOT_DAMAGE)).is_equal(10.0)
	assert_int(_r.int_value(Fx.VOLLEY_COUNT)).is_equal(5)
	assert_float(_r.value(Fx.VOLLEY_FAN)).is_equal(60.0)


func test_ricochet_2_and_3_give_two_and_three_bounces() -> void:
	_u.buy(Fx.RICOCHET_2, _w)
	assert_int(_r.int_value(Fx.MAX_BOUNCES)).is_equal(2)
	_u.buy(Fx.RICOCHET_3, _w)
	assert_int(_r.int_value(Fx.MAX_BOUNCES)).is_equal(3)


func test_heavier_rounds_give_twelve_damage() -> void:
	_u.buy(Fx.HEAVY_ROUNDS, _w)
	assert_float(_r.value(Fx.SHOT_DAMAGE)).is_equal_approx(12.0, 1e-9)
	assert_int(_r.int_value(Fx.MAX_BOUNCES)).is_equal(1)


func test_wide_volley_gives_seven_shots_over_eighty_degrees() -> void:
	_u.buy(Fx.WIDE_VOLLEY, _w)
	assert_int(_r.int_value(Fx.VOLLEY_COUNT)).is_equal(7)
	assert_float(_r.value(Fx.VOLLEY_FAN)).is_equal_approx(80.0, 1e-9)


func test_resolver_follows_a_changed_base_value() -> void:
	# The F1 panel edits the base; owned upgrades stay on top of it.
	_base[Fx.SHOT_DAMAGE] = 20.0
	assert_float(_r.value(Fx.SHOT_DAMAGE)).is_equal(20.0)
	_u.buy(Fx.HEAVY_ROUNDS, _w)
	assert_float(_r.value(Fx.SHOT_DAMAGE)).is_equal_approx(24.0, 1e-9)
	_base[Fx.SHOT_DAMAGE] = 5.0
	assert_float(_r.value(Fx.SHOT_DAMAGE)).is_equal_approx(6.0, 1e-9)
	_u.buy(Fx.RICOCHET_2, _w)
	_base[Fx.MAX_BOUNCES] = 4.0
	assert_int(_r.int_value(Fx.MAX_BOUNCES)).is_equal(5)


func test_adds_apply_before_mults() -> void:
	var specs: Array[UpgradeSpec] = [
		UpgradeSpec.new(&"m", {}, [StatMod.new(&"x", 0.0, 2.0)] as Array[StatMod]),
		UpgradeSpec.new(&"a", {}, [StatMod.new(&"x", 3.0)] as Array[StatMod]),
	]
	var u := UpgradeState.new(specs)
	var r := StatResolver.new(func(_k: StringName) -> float: return 1.0, u)
	u.buy(&"m", _w)
	u.buy(&"a", _w)
	assert_float(r.value(&"x")).is_equal(8.0)  # (1 + 3) x 2
