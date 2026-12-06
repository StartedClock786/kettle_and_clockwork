extends GdUnitTestSuite


func test_starts_full() -> void:
	var h := Health.new(100.0)
	assert_float(h.current).is_equal(100.0)
	assert_bool(h.is_dead()).is_false()
	assert_float(h.fraction()).is_equal(1.0)


func test_damage_reduces_hp() -> void:
	var h := Health.new(100.0)
	assert_float(h.damage(30.0)).is_equal(30.0)
	assert_float(h.current).is_equal(70.0)


func test_damage_clamps_at_zero_and_reports_actual() -> void:
	var h := Health.new(50.0)
	assert_float(h.damage(80.0)).is_equal(50.0)
	assert_float(h.current).is_equal(0.0)
	assert_bool(h.is_dead()).is_true()


func test_damage_when_dead_does_nothing() -> void:
	var h := Health.new(10.0)
	h.damage(10.0)
	assert_float(h.damage(5.0)).is_equal(0.0)
	assert_float(h.current).is_equal(0.0)


func test_heal_clamps_at_max() -> void:
	var h := Health.new(100.0)
	h.damage(20.0)
	assert_float(h.heal(50.0)).is_equal(20.0)
	assert_float(h.current).is_equal(100.0)


func test_negative_amounts_are_ignored() -> void:
	var h := Health.new(100.0)
	h.damage(-10.0)
	assert_float(h.current).is_equal(100.0)
	h.damage(40.0)
	h.heal(-10.0)
	assert_float(h.current).is_equal(60.0)


func test_heal_full_revives() -> void:
	var h := Health.new(80.0)
	h.damage(999.0)
	h.heal_full()
	assert_bool(h.is_dead()).is_false()
	assert_float(h.current).is_equal(80.0)


func test_fraction() -> void:
	var h := Health.new(200.0)
	h.damage(50.0)
	assert_float(h.fraction()).is_equal_approx(0.75, 0.0001)
