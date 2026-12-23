extends GdUnitTestSuite
## Slice 2 chunk 10 (plan section 4.9), pure parts: the panel's Slice 2 value
## table (every LootTuning and RunnerStats value, the challenge time limit,
## attack_buffer and punch_max_targets; reads and writes go to the right
## resource; whole numbers stay whole; Print values has a block per file),
## RegionState.set_kill_count (the Set kill count button) and DebugReadout
## (the F2 overlay's text).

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


func _x() -> Dictionary:
	return TuningParams.extra_from(_tuning)


func _loot() -> LootTuning:
	return _tuning.loot as LootTuning


func _runner() -> RunnerStats:
	return _tuning.runner as RunnerStats


func _read(key: String) -> float:
	return TuningParams.read(TuningParams.find(key), _g(), _m(), _h(), _x())


func _write(key: String, value: float) -> void:
	TuningParams.write(TuningParams.find(key), _g(), _m(), value, _h(), _x())


## The script's own exported fields of [param res].
func _exported_fields(res: Resource) -> Array[String]:
	var out: Array[String] = []
	for prop: Dictionary in res.get_property_list():
		var usage: int = prop["usage"]
		if usage & PROPERTY_USAGE_SCRIPT_VARIABLE and usage & PROPERTY_USAGE_STORAGE:
			out.append(prop["name"])
	return out


# --- the value table ---

func test_every_loot_tuning_value_has_a_slider() -> void:
	var fields: Array[String] = _exported_fields(_loot())
	assert_int(fields.size()).is_equal(24)
	for field: String in fields:
		var p: TuningParam = TuningParams.find("loot/" + field)
		assert_object(p).override_failure_message("no slider for loot %s" % field).is_not_null()
		assert_str(p.source).is_equal("loot")


func test_every_runner_value_has_a_slider() -> void:
	for field: String in _exported_fields(_runner()):
		if field == "enemy_id":
			continue
		var p: TuningParam = TuningParams.find("runner/" + field)
		assert_object(p).override_failure_message("no slider for runner %s" % field).is_not_null()
		assert_str(p.source).is_equal("runner")


func test_section_4_9_named_values_are_listed() -> void:
	for key: String in ["loot/challenge_shards", "loot/luck_band", "loot/notice_radius",
			"loot/health_heal_percent", "loot/magnet_radius", "attack_buffer",
			"brute/punch_max_targets", "challenge/test_field_c4/seconds"]:
		assert_object(TuningParams.find(key)).override_failure_message("missing %s" % key).is_not_null()


func test_section_4_9_ranges() -> void:
	var shards: TuningParam = TuningParams.find("loot/challenge_shards")
	assert_float(shards.min_value).is_equal(0.0)
	assert_float(shards.max_value).is_equal(20.0)
	var band: TuningParam = TuningParams.find("loot/luck_band")
	assert_float(band.min_value).is_equal(0.0)
	assert_float(band.max_value).is_equal(10.0)


func test_every_slice2_value_has_a_heading_and_sits_after_slice_1() -> void:
	var all: Array[TuningParam] = TuningParams.all()
	var first: int = TuningParams.slice1().size()
	for i: int in all.size():
		assert_bool(all[i].group.is_empty()).is_equal(i < first)


func test_slice2_attack_values_live_where_gameplay_reads_them() -> void:
	assert_bool(TuningParams.find("attack_buffer").is_global()).is_true()
	var targets: TuningParam = TuningParams.find("brute/punch_max_targets")
	assert_str(targets.hero_id).is_equal("brute")
	assert_bool(targets.is_int).is_true()
	assert_str(TuningParams.find("gunslinger/attack_interval").hero_id).is_equal("gunslinger")


func test_read_returns_the_slice2_defaults() -> void:
	assert_float(_read("loot/challenge_shards")).is_equal(5.0)
	assert_float(_read("loot/luck_band")).is_equal(3.0)
	assert_float(_read("loot/notice_radius")).is_equal(320.0)
	assert_float(_read("runner/flee_speed")).is_equal(175.0)
	assert_float(_read("challenge/test_field_c4/seconds")).is_equal(25.0)
	assert_float(_read("attack_buffer")).is_equal_approx(0.10, 0.0001)
	assert_float(_read("brute/punch_max_targets")).is_equal(1.0)
	assert_float(_read("brute/attack_interval")).is_equal_approx(0.45, 0.0001)
	assert_float(_read("gunslinger/attack_interval")).is_equal_approx(0.30, 0.0001)


func test_writes_go_to_the_named_resource_only() -> void:
	_write("loot/cap", 120.0)
	_write("runner/max_hp", 45.0)
	_write("challenge/test_field_c4/seconds", 18.0)
	_write("attack_buffer", 0.2)
	assert_int(_loot().cap).is_equal(120)
	assert_float(_runner().max_hp).is_equal(45.0)
	assert_float((_tuning.challenge(&"test_field_c4") as ChallengeDef).seconds).is_equal(18.0)
	assert_float((_tuning.challenge(&"test_field_c6") as ChallengeDef).seconds).is_equal(0.0)
	assert_float(_g().attack_buffer).is_equal_approx(0.2, 0.0001)


func test_whole_number_values_are_written_whole() -> void:
	_write("loot/challenge_shards", 9.6)
	_write("loot/taper_start", 40.4)
	_write("loot/bark_kill", 80.5)
	_write("brute/punch_max_targets", 2.7)
	assert_int(_loot().challenge_shards).is_equal(10)
	assert_int(_loot().taper_start).is_equal(40)
	assert_int(_loot().bark_kill).is_equal(81)
	assert_int((_tuning.hero(&"brute") as HeroStats).punch_max_targets).is_equal(3)


func test_whole_number_fields_are_marked_int() -> void:
	for key: String in ["loot/taper_start", "loot/cap", "loot/bark_kill", "loot/challenge_shards"]:
		assert_bool(TuningParams.find(key).is_int).override_failure_message(key).is_true()
	assert_bool(TuningParams.find("loot/luck_band").is_int).is_false()


func test_slice2_writes_clamp_to_the_range() -> void:
	_write("loot/challenge_shards", 50.0)
	assert_int(_loot().challenge_shards).is_equal(20)
	_write("loot/luck_band", -2.0)
	assert_float(_loot().luck_band).is_equal(0.0)


func test_without_the_slice2_resources_reads_zero_and_writes_nothing() -> void:
	var p: TuningParam = TuningParams.find("loot/cap")
	assert_float(TuningParams.read(p, _g(), _m(), _h())).is_equal(0.0)
	TuningParams.write(p, _g(), _m(), 150.0, _h())
	assert_int(_loot().cap).is_equal(100)


func test_extra_from_points_at_the_live_resources() -> void:
	var x: Dictionary = _x()
	assert_object(x["loot"]).is_same(_tuning.loot)
	assert_object(x["runner"]).is_same(_tuning.runner)
	assert_object(x["challenges"]).is_same(_tuning.challenges)


# --- print values ---

func test_print_text_has_a_block_per_slice2_file_with_every_value() -> void:
	_write("loot/luck_band", 4.5)
	_write("runner/escape_time", 12.0)
	var text: String = TuningParams.print_text(_g(), _m(), _h(), _x())
	for header: String in ["[loot_tuning.tres]", "[runner_stats.tres]",
			"[challenge_test_field_c4.tres]"]:
		assert_str(text).contains(header)
	for p: TuningParam in TuningParams.slice2():
		assert_str(text).override_failure_message("print is missing %s" % p.key) \
				.contains("\n%s = " % p.field)
	assert_str(text).contains("luck_band = 4.5\n")
	assert_str(text).contains("cap = 100\n")  # ints stay ints, as in the .tres
	assert_str(text).contains("escape_time = 12.0")
	assert_str(text).contains("[challenge_test_field_c4.tres]\nseconds = 25.0")
	assert_str(text).contains("punch_max_targets = 1\n")
	assert_str(text).not_contains("[challenge_test_field_c6.tres]")


func test_print_text_puts_hero_values_in_their_stats_block() -> void:
	var text: String = TuningParams.print_text(_g(), _m(), _h(), _x())
	var brute: String = text.get_slice("[brute_stats.tres]\n", 1).get_slice("[", 0)
	assert_str(brute).contains("charge_cone_deg = 120.0")
	assert_str(brute).contains("attack_interval = 0.45")
	assert_str(brute).contains("punch_max_targets = 1")
	var gun: String = text.get_slice("[gunslinger_stats.tres]\n", 1).get_slice("[", 0)
	assert_str(gun).contains("attack_interval = 0.3")
	assert_str(gun).not_contains("punch_max_targets")


func test_print_text_without_extra_has_no_slice2_blocks() -> void:
	var text: String = TuningParams.print_text(_g(), _m(), _h())
	assert_str(text).not_contains("[loot_tuning.tres]")
	assert_str(text).not_contains("[runner_stats.tres]")


# --- RegionState.set_kill_count ---

func _curve() -> LootCurve:
	return LootCurve.new()


@warning_ignore("unused_parameter")
func test_set_kill_count_sets_the_rounded_expected_tally(k: int, shards: int,
		test_parameters := [[0, 0], [1, 1], [42, 29], [50, 35], [95, 54], [100, 55],
		[150, 55]]) -> void:
	var state := RegionState.new(&"test_field")
	state.shards_dropped = 7
	state.set_kill_count(k, _curve(), 90)
	assert_int(state.kill_count).is_equal(k)
	assert_int(state.shards_dropped).is_equal(shards)
	assert_int(state.shards_dropped).is_equal(roundi(_curve().expected_shards(k)))


func test_set_kill_count_follows_the_given_curve() -> void:
	var curve := LootCurve.new()
	curve.shard_chance_early = 1.0
	var state := RegionState.new()
	state.set_kill_count(20, curve, 90)
	assert_int(state.shards_dropped).is_equal(20)


func test_set_kill_count_marks_the_bark_from_bark_kill_on() -> void:
	var state := RegionState.new()
	state.set_kill_count(89, _curve(), 90)
	assert_bool(state.bark_fired).is_false()
	state.set_kill_count(90, _curve(), 90)
	assert_bool(state.bark_fired).is_true()
	state.set_kill_count(95, _curve(), 90)
	assert_bool(state.bark_fired).is_true()
	state.set_kill_count(10, _curve(), 90)
	assert_bool(state.bark_fired).is_false()


func test_set_kill_count_with_barks_off_never_marks_it() -> void:
	var state := RegionState.new()
	state.set_kill_count(200, _curve(), 0)
	assert_bool(state.bark_fired).is_false()


func test_set_kill_count_never_goes_negative() -> void:
	var state := RegionState.new()
	state.set_kill_count(-5, _curve(), 90)
	assert_int(state.kill_count).is_equal(0)
	assert_int(state.shards_dropped).is_equal(0)


func test_set_kill_count_keeps_everything_else() -> void:
	var state := RegionState.new()
	state.runner_caught = true
	state.mark_cluster_cleared(&"3")
	state.complete_challenge(&"test_field_c4")
	state.set_kill_count(60, _curve(), 90)
	assert_bool(state.runner_caught).is_true()
	assert_array(state.clusters_first_cleared).contains_exactly([&"3"])
	assert_array(state.challenges_completed).contains_exactly([&"test_field_c4"])


# --- DebugReadout ---

func _wallet() -> Wallet:
	var w := Wallet.new()
	w.add_shards(34)
	w.add_material(Wallet.BRASS_SCRAP, 8)
	w.add_material(Wallet.WAX_SEAL, 1)
	return w


func test_readout_in_a_combat_region() -> void:
	var state := RegionState.new(&"test_field")
	state.kill_count = 42
	state.shards_dropped = 31
	var lines: Array[String] = DebugReadout.lines("Test Field", state, _curve(), _wallet())
	assert_array(lines).is_equal([
		"Debug (F2)",
		"Region: Test Field",
		"Kill count: 42 (Plentiful)",
		"Next kill 43: Shard chance 0.700",
		"Shards dropped: 31 / expected 29.4 (ahead +1.6, band 3.0)",
		"Wallet: 3 Cores, 4/10 Shards, 8 Gear Scrap, 1 Wax Seal, 0 Brass, 0 Tonics",
	])


func test_readout_shows_the_taper_and_the_cap() -> void:
	var state := RegionState.new()
	state.kill_count = 50
	var lines: Array[String] = DebugReadout.lines("F", state, _curve(), Wallet.new())
	assert_str(lines[3]).is_equal("Next kill 51: Shard chance 0.688")
	state.kill_count = 100
	lines = DebugReadout.lines("F", state, _curve(), Wallet.new())
	assert_str(lines[2]).is_equal("Kill count: 100 (Thinning)")
	assert_str(lines[3]).is_equal("Next kill 101: Shard chance 0.000")
	state.kill_count = 101
	lines = DebugReadout.lines("F", state, _curve(), Wallet.new())
	assert_str(lines[2]).is_equal("Kill count: 101 (Picked Clean)")


func test_readout_shows_a_negative_lead() -> void:
	var state := RegionState.new()
	state.kill_count = 10
	state.shards_dropped = 3
	var lines: Array[String] = DebugReadout.lines("F", state, _curve(), Wallet.new())
	assert_str(lines[4]).is_equal("Shards dropped: 3 / expected 7.0 (ahead -4.0, band 3.0)")


func test_readout_outside_a_combat_region_shows_only_the_wallet() -> void:
	var lines: Array[String] = DebugReadout.lines("Camp Hub", null, _curve(), _wallet())
	assert_array(lines).is_equal([
		"Debug (F2)",
		"Region: Camp Hub (no loot)",
		"Wallet: 3 Cores, 4/10 Shards, 8 Gear Scrap, 1 Wax Seal, 0 Brass, 0 Tonics",
	])
