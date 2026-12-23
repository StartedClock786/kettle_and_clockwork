extends GdUnitTestSuite
## Slice 2 chunk 5 (plan section 4.4): the Audit Ledger text. One block per
## visited region (name, phase, Auditor, Audit Notices approved), never the
## raw kill count.

const PICKED_CLEAN: String = "  Picked Clean. No more Shards. Brass still drops."

var _curve: LootCurve
var _data: SaveData


func before_test() -> void:
	_curve = LootCurve.new()
	_data = SaveData.new()


func _lines_at(k: int) -> Array[String]:
	_data.region(&"test_field").kill_count = k
	return AuditLedger.lines(_data, _curve, {&"test_field": "Test Field"}, {&"test_field": 2})


func test_no_visited_region_shows_the_empty_line() -> void:
	assert_array(AuditLedger.lines(_data, _curve, {}, {})).is_equal([AuditLedger.EMPTY])


func test_a_region_block_is_name_phase_auditor_and_notices() -> void:
	assert_array(_lines_at(0)).is_equal([
		"Test Field",
		"  Plentiful",
		"  Auditor: at large",
		"  Audit Notices approved: 0 of 2",
	])


@warning_ignore("unused_parameter")
func test_phase_at_each_boundary(k: int, phase: String, test_parameters := [
		[1, "Plentiful"], [50, "Plentiful"], [51, "Thinning"],
		[100, "Thinning"], [101, "Picked Clean. No more Shards. Brass still drops."],
		[500, "Picked Clean. No more Shards. Brass still drops."]]) -> void:
	assert_str(_lines_at(k)[1]).is_equal("  " + phase)


@warning_ignore("unused_parameter")
func test_never_shows_the_kill_count(k: int, test_parameters := [
		[37], [50], [51], [90], [100], [101], [123]]) -> void:
	for line: String in _lines_at(k):
		assert_bool(line.contains(str(k))).override_failure_message(
			"ledger line '%s' shows the kill count %d" % [line, k]).is_false()


func test_phase_follows_the_live_curve_values() -> void:
	_curve.taper_start = 20
	_curve.cap = 40
	assert_str(_lines_at(21)[1]).is_equal("  Thinning")
	assert_str(_lines_at(41)[1]).is_equal(PICKED_CLEAN)


func test_auditor_apprehended_once_caught() -> void:
	_data.region(&"test_field").runner_caught = true
	assert_str(_lines_at(0)[2]).is_equal("  Auditor: apprehended")


func test_notices_count_completed_challenges() -> void:
	_data.region(&"test_field").challenges_completed.append(&"test_field_c4")
	assert_str(_lines_at(0)[3]).is_equal("  Audit Notices approved: 1 of 2")
	_data.region(&"test_field").challenges_completed.append(&"test_field_c6")
	assert_str(_lines_at(0)[3]).is_equal("  Audit Notices approved: 2 of 2")


func test_notices_never_show_more_than_posted() -> void:
	assert_str(AuditLedger.notices_text(5, 2)).is_equal("2 of 2")


func test_a_region_without_notices_says_none_posted() -> void:
	assert_str(AuditLedger.notices_text(0, 0)).is_equal(AuditLedger.NO_NOTICES)


func test_every_visited_region_in_first_visit_order() -> void:
	_data.region(&"b_region").kill_count = 120
	_data.region(&"a_region")
	var lines: Array[String] = AuditLedger.lines(_data, _curve,
		{&"a_region": "Alpha", &"b_region": "Beta"}, {})
	assert_int(lines.size()).is_equal(8)
	assert_str(lines[0]).is_equal("Beta")
	assert_str(lines[1]).is_equal(PICKED_CLEAN)
	assert_str(lines[4]).is_equal("Alpha")
	assert_str(lines[5]).is_equal("  Plentiful")


func test_a_region_without_a_name_shows_its_id() -> void:
	_data.region(&"mystery")
	assert_str(AuditLedger.lines(_data, _curve, {}, {})[0]).is_equal("mystery")
