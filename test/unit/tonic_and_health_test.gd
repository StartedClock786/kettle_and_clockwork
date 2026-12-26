extends GdUnitTestSuite
## Slice 4.5 chunk 4 (plan sections 2 and 4.6), the pure half: changing max
## HP and the HUD's tonic pip. The belt's and the max HP rules themselves are
## in camp_economy_rules_test; play is in test/slow/tonic_test.gd.


func test_a_rise_gives_the_hp_at_once() -> void:
	var h := Health.new(140.0)
	h.damage(40.0)
	h.set_max(147.0)
	assert_float(h.max_hp).is_equal(147.0)
	assert_float(h.current).is_equal(107.0)


func test_a_drop_takes_only_what_no_longer_fits() -> void:
	var h := Health.new(161.0)
	h.set_max(140.0)
	assert_float(h.current).is_equal(140.0)
	h.set_max(161.0)
	h.current = 50.0
	h.set_max(140.0)
	assert_float(h.current).is_equal(50.0)


func test_a_downed_hero_stays_down() -> void:
	var h := Health.new(100.0)
	h.damage(100.0)
	h.set_max(130.0)
	assert_float(h.current).is_equal(0.0)
	assert_bool(h.is_dead()).is_true()


func test_the_same_max_changes_nothing() -> void:
	var h := Health.new(100.0)
	h.current = 30.0
	h.set_max(100.0)
	assert_float(h.current).is_equal(30.0)


func test_the_pip_shows_only_with_a_tonic_and_its_gap() -> void:
	var tuning: Node = auto_free(load("res://src/autoload/tuning.gd").new())
	tuning.load_all()
	var party := PartyState.new(tuning.hero(&"brute"), tuning.hero(&"gunslinger"))
	assert_bool(HudModel.from_party(party).shows_tonics()).is_false()
	var belt := TonicBelt.new()
	var m: HudModel = HudModel.from_party(party, false, 2, belt)
	assert_bool(m.shows_tonics()).is_true()
	assert_int(m.tonics).is_equal(2)
	assert_bool(m.tonic_ready).is_true()
	belt.drink(2, 10.0, 100.0)
	belt.step(0.25)
	m = HudModel.from_party(party, false, 1, belt)
	assert_bool(m.tonic_ready).is_false()
	assert_float(m.tonic_fraction).is_equal_approx(0.75, 0.001)
