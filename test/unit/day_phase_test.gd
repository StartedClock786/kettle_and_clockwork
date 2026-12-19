extends GdUnitTestSuite
## Slice 4 chunk 1 (plan sections 2 and 4.1), pure rules: the phases, the
## Rest menu's "Wake at" rows, what shows in which phase, and how dark a
## place is ([DayPhase]).

const NIGHT_TINT: Color = Color(0.42, 0.45, 0.62)


func test_two_phases_and_their_other() -> void:
	assert_bool(DayPhase.is_valid(&"day")).is_true()
	assert_bool(DayPhase.is_valid(&"night")).is_true()
	assert_bool(DayPhase.is_valid(&"dusk")).is_false()
	assert_str(String(DayPhase.other(&"day"))).is_equal("night")
	assert_str(String(DayPhase.other(&"night"))).is_equal("day")
	assert_bool(DayPhase.is_night(&"night")).is_true()
	assert_bool(DayPhase.is_night(&"day")).is_false()


func test_wake_options_put_the_current_phase_first() -> void:
	assert_array(DayPhase.wake_options(&"day")).is_equal([&"day", &"night"])
	assert_array(DayPhase.wake_options(&"night")).is_equal([&"night", &"day"])
	# An unknown phase reads as day.
	assert_array(DayPhase.wake_options(&"")).is_equal([&"day", &"night"])


func test_labels_round_trip() -> void:
	assert_str(DayPhase.label(&"day")).is_equal("Day")
	assert_str(DayPhase.label(&"night")).is_equal("Night")
	assert_str(String(DayPhase.from_label("Night"))).is_equal("night")
	assert_str(String(DayPhase.from_label("Day"))).is_equal("day")
	assert_str(String(DayPhase.from_label("Back"))).is_equal("")


func test_shows_by_phase() -> void:
	assert_bool(DayPhase.shows(DayPhase.Show.DAY, &"day")).is_true()
	assert_bool(DayPhase.shows(DayPhase.Show.DAY, &"night")).is_false()
	assert_bool(DayPhase.shows(DayPhase.Show.NIGHT, &"night")).is_true()
	assert_bool(DayPhase.shows(DayPhase.Show.NIGHT, &"day")).is_false()
	assert_bool(DayPhase.shows(DayPhase.Show.BOTH, &"day")).is_true()
	assert_bool(DayPhase.shows(DayPhase.Show.BOTH, &"night")).is_true()


func test_a_cache_phase_maps_to_the_same_show() -> void:
	assert_int(DayPhase.show_of_cache(CacheDef.Phase.DAY)).is_equal(DayPhase.Show.DAY)
	assert_int(DayPhase.show_of_cache(CacheDef.Phase.NIGHT)).is_equal(DayPhase.Show.NIGHT)
	assert_int(DayPhase.show_of_cache(CacheDef.Phase.BOTH)).is_equal(DayPhase.Show.BOTH)


func test_ambient_is_the_night_tint_only_outdoors_at_night() -> void:
	assert_object(DayPhase.ambient(&"night", true, NIGHT_TINT)).is_equal(Color(0.42, 0.45, 0.62, 1.0))
	assert_object(DayPhase.ambient(&"day", true, NIGHT_TINT)).is_equal(Color.WHITE)
	# Interiors are unchanged (section 2).
	assert_object(DayPhase.ambient(&"night", false, NIGHT_TINT)).is_equal(Color.WHITE)
	assert_object(DayPhase.ambient(&"day", false, NIGHT_TINT)).is_equal(Color.WHITE)


func test_hero_light_only_outdoors_at_night() -> void:
	assert_bool(DayPhase.hero_light_on(&"night", true)).is_true()
	assert_bool(DayPhase.hero_light_on(&"day", true)).is_false()
	assert_bool(DayPhase.hero_light_on(&"night", false)).is_false()


func test_zone_multiply_reaches_the_target_under_any_ambient() -> void:
	var target := Color(0.08, 0.08, 0.12)
	var by_day: Color = DayPhase.zone_multiply(target, Color.WHITE)
	assert_float(by_day.r).is_equal_approx(0.08, 0.0001)
	assert_float(by_day.b).is_equal_approx(0.12, 0.0001)
	var ambient: Color = DayPhase.ambient(&"night", true, NIGHT_TINT)
	var at_night: Color = DayPhase.zone_multiply(target, ambient)
	# Ambient times the extra multiply is the target.
	assert_float(ambient.r * at_night.r).is_equal_approx(0.08, 0.0001)
	assert_float(ambient.g * at_night.g).is_equal_approx(0.08, 0.0001)
	assert_float(ambient.b * at_night.b).is_equal_approx(0.12, 0.0001)
	assert_float(at_night.a).is_equal(1.0)


func test_zone_multiply_never_brightens() -> void:
	var m: Color = DayPhase.zone_multiply(Color(0.9, 0.9, 0.9), Color(0.4, 0.4, 0.4))
	assert_float(m.r).is_equal(1.0)
	assert_float(DayPhase.zone_multiply(Color(0.5, 0.5, 0.5), Color(0, 0, 0)).r).is_equal(1.0)


func test_a_dark_room_is_dark_day_and_night_until_lit() -> void:
	var tint := Color(0.08, 0.08, 0.12)
	assert_float(DayPhase.zone_target(&"day", false, false, tint).a).is_equal(1.0)
	assert_float(DayPhase.zone_target(&"night", false, false, tint).a).is_equal(1.0)
	assert_float(DayPhase.zone_target(&"day", true, false, tint).a).is_equal(0.0)
	assert_float(DayPhase.zone_target(&"night", true, false, tint).a).is_equal(0.0)


func test_a_dark_street_is_dark_only_at_night_until_lit() -> void:
	var tint := Color(0.2, 0.22, 0.32)
	assert_float(DayPhase.zone_target(&"day", false, true, tint).a).is_equal(0.0)
	assert_object(DayPhase.zone_target(&"night", false, true, tint)).is_equal(Color(0.2, 0.22, 0.32, 1.0))
	assert_float(DayPhase.zone_target(&"night", true, true, tint).a).is_equal(0.0)


func test_the_shipped_tints_are_about_the_planned_brightness() -> void:
	var t: DayNightTuning = load("res://src/data/day_night_tuning.tres") as DayNightTuning
	# Section 4.1: night about 55%, the dark street about 25%, blue-shifted.
	assert_float(t.night_tint.get_luminance()).is_between(0.4, 0.6)
	assert_float(t.dark_street_tint.get_luminance()).is_between(0.15, 0.3)
	assert_bool(t.night_tint.b > t.night_tint.r).is_true()
	assert_float(t.hero_light_radius).is_equal(220.0)


func test_dialogue_context_reads_the_phase() -> void:
	var data := SaveData.new()
	var ctx: DialogueContext = DialogueContext.make("brute", data)
	assert_str(ctx.phase()).is_equal("day")
	data.time_phase = &"night"
	assert_str(ctx.phase()).is_equal("night")


func test_debug_phase_line() -> void:
	assert_str(DebugReadout.phase_line(&"night")).is_equal("Phase: Night")
	assert_str(DebugReadout.phase_line(&"day")).is_equal("Phase: Day")


func test_world_map_knows_interiors() -> void:
	assert_bool(WorldMap.is_interior(&"leaky_ledger")).is_true()
	assert_bool(WorldMap.is_interior(WorldMap.GREAT_TALLY_WORKS)).is_true()
	assert_bool(WorldMap.is_interior(WorldMap.BELL_TRAIN)).is_true()
	for outdoor: StringName in [WorldMap.CAMP, WorldMap.TEST_FIELD, WorldMap.LAB, WorldMap.CITADEL]:
		assert_bool(WorldMap.is_interior(outdoor)).override_failure_message(String(outdoor)).is_false()


func test_day_night_tuning_values_have_sliders_that_write_live() -> void:
	var tuning: Node = auto_free(load("res://src/autoload/tuning.gd").new())
	tuning.load_all()
	var x: Dictionary = TuningParams.extra_from(tuning)
	for key: String in ["day_night/night_tint:r", "day_night/night_tint:g", "day_night/night_tint:b",
			"day_night/dark_street_tint:r", "day_night/dark_zone_tint:b",
			"day_night/hero_light_radius", "day_night/crier_call_radius"]:
		assert_object(TuningParams.find(key)).override_failure_message(key).is_not_null()
	var p: TuningParam = TuningParams.find("day_night/night_tint:b")
	assert_float(TuningParams.read(p, tuning.globals, tuning.matchups, tuning.heroes, x)).is_equal_approx(0.62, 0.0001)
	TuningParams.write(p, tuning.globals, tuning.matchups, 0.7, tuning.heroes, x)
	assert_float((tuning.day_night as DayNightTuning).night_tint.b).is_equal_approx(0.7, 0.0001)
	assert_float((tuning.day_night as DayNightTuning).night_tint.r).is_equal_approx(0.42, 0.0001)
	TuningParams.write(TuningParams.find("day_night/hero_light_radius"), tuning.globals,
		tuning.matchups, 300.0, tuning.heroes, x)
	assert_float((tuning.day_night as DayNightTuning).hero_light_radius).is_equal(300.0)


func test_print_values_has_one_line_per_day_night_value() -> void:
	var tuning: Node = auto_free(load("res://src/autoload/tuning.gd").new())
	tuning.load_all()
	var text: String = TuningParams.print_text(tuning.globals, tuning.matchups, tuning.heroes,
		TuningParams.extra_from(tuning))
	assert_str(text).contains("[day_night_tuning.tres]")
	assert_str(text).contains("night_tint = Color(0.42, 0.45, 0.62, 1)")
	assert_str(text).contains("hero_light_radius = 220.0")
	assert_int(text.count("night_tint = ")).is_equal(1)
