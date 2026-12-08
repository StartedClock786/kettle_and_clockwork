extends GdUnitTestSuite
## Chunk 10: the tuning panel's value table (plan section 4.6): every listed
## key is present, reads and writes go to the right resource, and "Print
## values" contains every key in a form that pastes back into the .tres files.

const SECTION_4_6_GLOBALS: Array[String] = [
	"shield_absorb", "shield_break_duration", "shield_block_half_width", "bounce_range",
	"bounce_damage_mult", "max_bounces", "swap_cooldown", "aim_cone_half_angle",
	"aim_assist_range",
]
## Section 4.6 keys that live in a hero's stats rather than the globals.
const SECTION_4_6_HERO: Array[String] = ["charge_cone_deg"]

var _tuning: Node


func before_test() -> void:
	_tuning = auto_free(load("res://src/autoload/tuning.gd").new())
	_tuning.load_all()


func _g() -> GlobalTuning:
	return _tuning.globals as GlobalTuning


func _m() -> MatchupTable:
	return _tuning.matchups as MatchupTable


func _h() -> Dictionary:
	return _tuning.heroes as Dictionary


## The Slice 2 resources (loot, Runner, challenges).
func _x() -> Dictionary:
	return TuningParams.extra_from(_tuning)


func test_every_section_4_6_global_is_listed() -> void:
	var keys: Array[String] = TuningParams.keys()
	for key: String in SECTION_4_6_GLOBALS:
		assert_bool(keys.has(key)).override_failure_message("missing %s" % key).is_true()


func test_every_matchup_multiplier_is_listed() -> void:
	var keys: Array[String] = TuningParams.keys()
	for side: String in ["dealt", "taken"]:
		for hero: String in ["brute", "gunslinger"]:
			for enemy: String in ["walker", "shielded", "flyer", "digger"]:
				var key: String = "%s/%s/%s" % [side, hero, enemy]
				assert_bool(keys.has(key)).override_failure_message("missing %s" % key).is_true()
	assert_int(TuningParams.slice1().size()).is_equal(
		SECTION_4_6_GLOBALS.size() + SECTION_4_6_HERO.size() + 16)


func test_keys_are_unique() -> void:
	var seen: Dictionary = {}
	for key: String in TuningParams.keys():
		assert_bool(seen.has(key)).override_failure_message("duplicate %s" % key).is_false()
		seen[key] = true


func test_every_section_4_6_hero_key_is_listed_on_the_brute() -> void:
	for key: String in SECTION_4_6_HERO:
		var p: TuningParam = TuningParams.find(key)
		assert_object(p).override_failure_message("missing %s" % key).is_not_null()
		assert_bool(p.is_hero()).is_true()
		assert_str(p.hero_id).is_equal("brute")
		assert_bool(p.field in _tuning.hero(&"brute")).is_true()


func test_every_global_field_exists_on_global_tuning() -> void:
	for p: TuningParam in TuningParams.all():
		if p.is_global():
			assert_bool(p.field in _g()).override_failure_message("no field %s" % p.field).is_true()


func test_every_default_lies_inside_its_slider_range() -> void:
	for p: TuningParam in TuningParams.all():
		var v: float = TuningParams.read(p, _g(), _m(), _h(), _x())
		assert_bool(v >= p.min_value and v <= p.max_value).override_failure_message(
			"%s default %s outside [%s, %s]" % [p.key, v, p.min_value, p.max_value]).is_true()


func test_read_returns_the_plan_defaults() -> void:
	assert_float(TuningParams.read(TuningParams.find("shield_absorb"), _g(), _m(), _h(), _x())).is_equal(0.6)
	assert_float(TuningParams.read(TuningParams.find("max_bounces"), _g(), _m(), _h(), _x())).is_equal(1.0)
	assert_float(TuningParams.read(TuningParams.find("dealt/brute/flyer"), _g(), _m(), _h(), _x())).is_equal(0.8)
	assert_float(TuningParams.read(TuningParams.find("taken/gunslinger/walker"), _g(), _m(), _h(), _x())).is_equal(1.2)


func test_write_sets_a_global() -> void:
	TuningParams.write(TuningParams.find("bounce_range"), _g(), _m(), 220.0, _h(), _x())
	assert_float(_g().bounce_range).is_equal(220.0)


func test_write_rounds_max_bounces_to_a_whole_number() -> void:
	TuningParams.write(TuningParams.find("max_bounces"), _g(), _m(), 2.6, _h(), _x())
	assert_int(_g().max_bounces).is_equal(3)


func test_write_clamps_to_the_slider_range() -> void:
	TuningParams.write(TuningParams.find("shield_absorb"), _g(), _m(), 7.0, _h(), _x())
	assert_float(_g().shield_absorb).is_equal(1.0)
	TuningParams.write(TuningParams.find("shield_absorb"), _g(), _m(), -1.0, _h(), _x())
	assert_float(_g().shield_absorb).is_equal(0.0)


func test_write_sets_only_the_named_matchup_side() -> void:
	TuningParams.write(TuningParams.find("dealt/brute/flyer"), _g(), _m(), 1.1, _h(), _x())
	assert_float(_m().get_dealt(&"brute", &"flyer")).is_equal(1.1)
	assert_float(_m().get_taken(&"brute", &"flyer")).is_equal(1.2)
	TuningParams.write(TuningParams.find("taken/brute/flyer"), _g(), _m(), 0.95, _h(), _x())
	assert_float(_m().get_taken(&"brute", &"flyer")).is_equal(0.95)
	assert_float(_m().get_dealt(&"brute", &"flyer")).is_equal(1.1)


func test_read_and_write_the_brutes_charge_cone() -> void:
	var p: TuningParam = TuningParams.find("charge_cone_deg")
	assert_float(TuningParams.read(p, _g(), _m(), _h(), _x())).is_equal(120.0)
	TuningParams.write(p, _g(), _m(), 200.0, _h(), _x())
	assert_float(_tuning.hero(&"brute").charge_cone_deg).is_equal(200.0)
	assert_float(_tuning.hero(&"gunslinger").charge_cone_deg).is_not_equal(200.0)


func test_read_shield_block_half_width_default() -> void:
	assert_float(TuningParams.read(TuningParams.find("shield_block_half_width"), _g(), _m(), _h(), _x())).is_equal(24.0)


func test_find_unknown_key_is_null() -> void:
	assert_object(TuningParams.find("no_such_key")).is_null()


func test_print_text_contains_every_key_and_its_value() -> void:
	TuningParams.write(TuningParams.find("bounce_range"), _g(), _m(), 230.0, _h(), _x())
	TuningParams.write(TuningParams.find("taken/gunslinger/digger"), _g(), _m(), 1.05, _h(), _x())
	var text: String = TuningParams.print_text(_g(), _m(), _h(), _x())
	for key: String in SECTION_4_6_GLOBALS:
		assert_str(text).contains("%s = " % key)
	assert_str(text).contains("bounce_range = 230.0")
	assert_str(text).contains("max_bounces = 1\n")
	for hero: String in ["brute", "gunslinger"]:
		for enemy: String in ["walker", "shielded", "flyer", "digger"]:
			assert_str(text).contains("\"%s/%s\": " % [hero, enemy])
	assert_str(text).contains("\"gunslinger/digger\": 1.05")
	for key: String in SECTION_4_6_HERO:
		assert_str(text).contains("%s = " % key)
	assert_str(text).contains("[brute_stats.tres]\ncharge_cone_deg = 120.0")
	assert_str(text).contains("[global_tuning.tres]")
	assert_str(text).contains("[matchups.tres]")


func test_print_text_matchup_blocks_parse_as_the_tres_dictionaries() -> void:
	TuningParams.write(TuningParams.find("dealt/gunslinger/flyer"), _g(), _m(), 1.35, _h(), _x())
	var text: String = TuningParams.print_text(_g(), _m(), _h(), _x())
	var dealt_block: String = text.get_slice("dealt = ", 1).get_slice("\n}", 0) + "\n}"
	var taken_block: String = text.get_slice("taken = ", 1).get_slice("\n}", 0) + "\n}"
	var dealt: Variant = str_to_var(dealt_block)
	var taken: Variant = str_to_var(taken_block)
	assert_bool(dealt is Dictionary).is_true()
	assert_bool(taken is Dictionary).is_true()
	# Slice 1's eight rows plus the Vampire's six (Slice 3 chunk 2 sliders)
	# and the starters' two against the Shooter (chunk 3) and the Heavy
	# (chunk 4).
	assert_int((dealt as Dictionary).size()).is_equal(8 + 6 + 2 + 2)
	assert_float(float((dealt as Dictionary)["gunslinger/flyer"])).is_equal(1.35)
	assert_float(float((dealt as Dictionary)["vampire/flyer"])).is_equal(1.15)
	assert_float(float((taken as Dictionary)["brute/walker"])).is_equal(0.85)
