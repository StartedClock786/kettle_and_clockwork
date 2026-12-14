extends GdUnitTestSuite
## Slice 4 chunk 2 (plan section 4.2), pure rules: opening hidden caches
## ([CacheRules]) and counting the Lost Receipts ([ReceiptSet]).

const DAY := CacheDef.Phase.DAY
const NIGHT := CacheDef.Phase.NIGHT
const BOTH := CacheDef.Phase.BOTH
const RECEIPT := CacheDef.Contents.RECEIPT
const CORE := CacheDef.Contents.CORE
const O := CacheRules.Outcome


func _catalog() -> CacheCatalog:
	return load("res://src/data/cache_catalog.tres").duplicate(true) as CacheCatalog


func _def(id: StringName, district: StringName, contents: CacheDef.Contents) -> CacheDef:
	var d := CacheDef.new()
	d.cache_id = id
	d.district = district
	d.contents = contents
	return d


func _small() -> CacheCatalog:
	var c := CacheCatalog.new()
	c.caches = [_def(&"a", &"wharf", RECEIPT), _def(&"b", &"wharf", RECEIPT),
		_def(&"c", &"bakers_row", RECEIPT), _def(&"k", &"keep", CORE)]
	return c


# --- CacheRules ---

func test_a_cache_opens_once_and_stays_open() -> void:
	var opened: Array[StringName] = []
	var rules := CacheRules.new(opened)
	assert_bool(rules.can_open(&"x", DAY, &"day")).is_true()
	assert_int(rules.open(&"x", RECEIPT, DAY, &"day")).is_equal(O.RECEIPT)
	assert_bool(rules.is_opened(&"x")).is_true()
	assert_bool(rules.can_open(&"x", DAY, &"day")).is_false()
	assert_int(rules.open(&"x", RECEIPT, DAY, &"day")).is_equal(O.REFUSED)
	# The save's own array (shared): recorded once.
	assert_array(opened).is_equal([&"x"])


func test_each_phase_opens_only_in_its_phase() -> void:
	var rules := CacheRules.new([] as Array[StringName])
	assert_bool(rules.can_open(&"n", NIGHT, &"day")).is_false()
	assert_bool(rules.can_open(&"n", NIGHT, &"night")).is_true()
	assert_bool(rules.can_open(&"d", DAY, &"night")).is_false()
	assert_bool(rules.can_open(&"d", DAY, &"day")).is_true()
	assert_bool(rules.can_open(&"b", BOTH, &"day")).is_true()
	assert_bool(rules.can_open(&"b", BOTH, &"night")).is_true()


func test_a_refused_opening_records_nothing() -> void:
	var opened: Array[StringName] = []
	var rules := CacheRules.new(opened)
	assert_int(rules.open(&"n", CORE, NIGHT, &"day")).is_equal(O.REFUSED)
	assert_int(rules.open(&"", CORE, DAY, &"day")).is_equal(O.REFUSED)
	assert_array(opened).is_empty()


func test_a_core_cache_pays_exactly_one_core() -> void:
	var rules := CacheRules.new([] as Array[StringName])
	var outcome: CacheRules.Outcome = rules.open(&"k", CORE, DAY, &"day")
	assert_int(outcome).is_equal(O.CORE)
	assert_int(CacheRules.cores_paid(outcome)).is_equal(1)
	assert_int(CacheRules.cores_paid(O.RECEIPT)).is_equal(0)
	assert_int(CacheRules.cores_paid(O.REFUSED)).is_equal(0)


func test_force_open_ignores_the_phase_but_not_an_opened_cache() -> void:
	var opened: Array[StringName] = []
	var rules := CacheRules.new(opened)
	assert_int(rules.force_open(&"n", CORE)).is_equal(O.CORE)
	assert_int(rules.force_open(&"n", CORE)).is_equal(O.REFUSED)
	assert_int(rules.force_open(&"", RECEIPT)).is_equal(O.REFUSED)
	assert_array(opened).is_equal([&"n"])


# --- ReceiptSet ---

func test_the_citadel_set_has_21_receipts() -> void:
	var rs := ReceiptSet.new(_catalog())
	assert_int(rs.total()).is_equal(21)
	assert_int(rs.found()).is_equal(0)
	assert_bool(rs.is_complete()).is_false()


func test_core_caches_and_unknown_caches_never_count() -> void:
	var opened: Array[StringName] = [&"behind_the_falls", &"tally_gears", &"lab_day_cache"]
	var rs := ReceiptSet.new(_catalog(), opened)
	assert_int(rs.found()).is_equal(0)
	assert_bool(rs.is_receipt(&"behind_the_falls")).is_false()
	assert_bool(rs.is_receipt(&"lab_day_cache")).is_false()
	assert_bool(rs.is_receipt(&"mill_race")).is_true()


func test_the_set_completes_with_every_receipt_and_only_then() -> void:
	var cat: CacheCatalog = _catalog()
	var opened: Array[StringName] = []
	var rs := ReceiptSet.new(cat, opened)
	var receipts: Array[CacheDef] = cat.receipts()
	for i: int in receipts.size():
		assert_bool(rs.is_complete()).is_false()
		opened.append(receipts[i].cache_id)
		assert_int(rs.found()).is_equal(i + 1)
	assert_bool(rs.is_complete()).is_true()


func test_counts_per_district() -> void:
	var opened: Array[StringName] = [&"a", &"k"]
	var rs := ReceiptSet.new(_small(), opened)
	assert_that(rs.district_count(&"wharf")).is_equal(Vector2i(1, 2))
	assert_that(rs.district_count(&"bakers_row")).is_equal(Vector2i(0, 1))
	# The Keep's only cache holds a Core: no receipts there.
	assert_that(rs.district_count(&"keep")).is_equal(Vector2i(0, 0))


func test_ledger_lines_total_then_districts_with_receipts() -> void:
	var opened: Array[StringName] = [&"a", &"c"]
	var rs := ReceiptSet.new(_small(), opened)
	assert_array(rs.ledger_lines()).is_equal([
		"Lost Receipts: 2 / 3",
		"Floodgate Wharf 1 / 2",
		"Baker's Row 1 / 1",
	])


func test_citadel_ledger_on_a_new_game() -> void:
	var rs := ReceiptSet.new(_catalog())
	assert_array(rs.ledger_lines()).is_equal([
		"Lost Receipts: 0 / 21",
		"Floodgate Wharf 0 / 4",
		"Baker's Row 0 / 4",
		"Garrison Steps 0 / 4",
		"Bureau Terrace 0 / 3",
		"Gilded Heights 0 / 2",
		"The Outer Ward 0 / 3",
		"The Keep 0 / 1",
	])


func test_stamp_text_counts_after_the_opening() -> void:
	var opened: Array[StringName] = [&"mill_race"]
	var rs := ReceiptSet.new(_catalog(), opened)
	assert_str(rs.stamp_text(&"mill_race")).is_equal("LOST RECEIPT 1/21")
	assert_str(rs.stamp_text(&"lab_day_cache")).is_equal(ReceiptSet.PRACTICE_STAMP)


func test_no_catalog_is_an_empty_set() -> void:
	var rs := ReceiptSet.new(null)
	assert_int(rs.total()).is_equal(0)
	assert_bool(rs.is_complete()).is_false()
	assert_str(rs.stamp_text(&"x")).is_equal(ReceiptSet.PRACTICE_STAMP)


func test_district_names_cover_every_district() -> void:
	for d: StringName in CacheCatalog.DISTRICTS:
		assert_bool(CacheCatalog.DISTRICT_NAMES.has(d)).override_failure_message(String(d)).is_true()
	assert_str(CacheCatalog.district_name(&"nowhere_land")).is_equal("Nowhere Land")


func test_debug_receipts_line() -> void:
	var opened: Array[StringName] = []
	var rs := ReceiptSet.new(_catalog(), opened)
	assert_str(DebugReadout.receipts_line(rs)).is_equal("")
	opened.append(&"mill_race")
	assert_str(DebugReadout.receipts_line(rs)).is_equal("Receipts: 1/21")
