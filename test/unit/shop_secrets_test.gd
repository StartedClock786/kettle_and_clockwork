extends GdUnitTestSuite
## Slice 4 chunk 18 (plan section 4.10): one secret per gag shop. The plan's
## table: 6 shops hold a cache (the cache catalog), 9 an interactable gag,
## 9 a night-only line ([ShopSecrets]); together they are the 24 gag shops,
## each once. A gag plays once: its flag, then only the "done" prompt.

const CATALOG: String = "res://src/data/cache_catalog.tres"
## The 24 gag shops (the keepers' shops, Slice 3 chunk 19).
const SHOPS: Array[StringName] = [
	&"leaky_ledger", &"eel_mongers_shack", &"bargees_flophouse", &"knot_exactly",
	&"confiscated_hats", &"wick_and_wax", &"one_shoe_cobbler", &"madame_fortuna",
	&"teeth_pulled", &"mess_hall", &"dents_in_and_out", &"recruiting_office",
	&"laundry_of_grievances", &"bunkhouse_7", &"office_of_forms", &"notary_of_notaries",
	&"archive_of_lost_applications", &"ministry_of_queues", &"the_rubber_stamp",
	&"parfumerie_exquise", &"smile_studio", &"the_wig_bracket", &"featherstone_salon",
	&"croquet_club",
]
## The plan's table, section 4.10.
const PLAN_GAGS: Array[StringName] = [
	&"eel_mongers_shack", &"wick_and_wax", &"teeth_pulled", &"recruiting_office",
	&"laundry_of_grievances", &"office_of_forms", &"archive_of_lost_applications",
	&"parfumerie_exquise", &"smile_studio",
]
const PLAN_NIGHT: Array[StringName] = [
	&"bargees_flophouse", &"knot_exactly", &"one_shoe_cobbler", &"mess_hall",
	&"bunkhouse_7", &"notary_of_notaries", &"the_rubber_stamp", &"featherstone_salon",
	&"the_wig_bracket",
]
const PLAN_CACHES: Array[StringName] = [
	&"leaky_ledger", &"confiscated_hats", &"madame_fortuna", &"dents_in_and_out",
	&"ministry_of_queues", &"croquet_club",
]


func _cache_shops() -> Array[StringName]:
	var out: Array[StringName] = []
	var catalog: CacheCatalog = load(CATALOG) as CacheCatalog
	# The catalog names the shop by its interior's name.
	var by_name: Dictionary = {}
	for shop: StringName in SHOPS:
		by_name[WorldMap.scene_name(shop)] = shop
	for def: CacheDef in catalog.caches:
		if def.interior != "":
			assert_bool(by_name.has(def.interior)).override_failure_message(def.interior).is_true()
			out.append(by_name.get(def.interior, StringName(def.interior)))
	return out


func test_the_tables_are_the_plans() -> void:
	assert_array(ShopSecrets.GAG_SHOPS).is_equal(PLAN_GAGS)
	assert_array(ShopSecrets.NIGHT_SHOPS).is_equal(PLAN_NIGHT)
	assert_array(_cache_shops()).contains_exactly_in_any_order(PLAN_CACHES)
	for table: Array in [ShopSecrets.SPEAKERS, ShopSecrets.PROMPTS, ShopSecrets.STAMPS]:
		assert_int(table.size()).is_equal(9)


func test_every_gag_shop_has_exactly_one_secret() -> void:
	var seen: Dictionary = {}
	for shop: StringName in ShopSecrets.GAG_SHOPS + ShopSecrets.NIGHT_SHOPS + _cache_shops():
		assert_bool(seen.has(shop)).override_failure_message(String(shop)).is_false()
		seen[shop] = true
	assert_int(seen.size()).is_equal(24)
	for shop: StringName in SHOPS:
		assert_bool(seen.has(shop)).override_failure_message(String(shop)).is_true()


func test_titles_and_flags_are_unique_and_the_same_name() -> void:
	var titles: Dictionary = {}
	for shop: StringName in ShopSecrets.GAG_SHOPS:
		var t: String = ShopSecrets.title(shop)
		assert_str(t).starts_with("secret_")
		assert_str(String(ShopSecrets.flag(shop))).is_equal(t)
		assert_bool(titles.has(t)).is_false()
		titles[t] = true
	# The enlisting office's id holds a word the dialogue search bans.
	assert_str(ShopSecrets.title(&"recruiting_office")).is_equal("secret_enlistment_office")
	for t: String in titles:
		assert_bool(t.containsn("recruit")).is_false()


func test_a_gag_plays_once() -> void:
	var data := SaveData.new()
	for i: int in ShopSecrets.GAG_SHOPS.size():
		var shop: StringName = ShopSecrets.GAG_SHOPS[i]
		assert_bool(ShopSecrets.plays(data, shop)).is_true()
		assert_bool(ShopSecrets.is_used(data, shop)).is_false()
		assert_str(ShopSecrets.prompt(data, shop)).is_equal(ShopSecrets.PROMPTS[i])
		data.set_flag(ShopSecrets.flag(shop), true)
		assert_bool(ShopSecrets.plays(data, shop)).is_false()
		assert_bool(ShopSecrets.is_used(data, shop)).is_true()
		assert_str(ShopSecrets.prompt(data, shop)).is_equal(ShopSecrets.DONE_PROMPT)


func test_a_gag_spent_leaves_the_others() -> void:
	var data := SaveData.new()
	data.set_flag(ShopSecrets.flag(&"smile_studio"), true)
	for shop: StringName in ShopSecrets.GAG_SHOPS:
		assert_bool(ShopSecrets.plays(data, shop)).override_failure_message(String(shop)) \
			.is_equal(shop != &"smile_studio")


func test_a_shop_without_a_gag_never_plays() -> void:
	var data := SaveData.new()
	for shop: StringName in ShopSecrets.NIGHT_SHOPS + PLAN_CACHES:
		assert_bool(ShopSecrets.plays(data, shop)).is_false()
		assert_str(ShopSecrets.speaker(shop)).is_empty()
		assert_str(ShopSecrets.stamp_text(shop)).is_empty()
	assert_bool(ShopSecrets.plays(null, &"smile_studio")).is_true()


func test_each_gag_has_its_own_prop_prompt_and_stamp() -> void:
	# shop: [prop, prompt, stamp] (chunk 18's choices, pinned here so the
	# three tables can't slip against the shops).
	var expected: Dictionary = {
		&"eel_mongers_shack": ["Licence Form", "Fill in", "EEL AT LARGE"],
		&"wick_and_wax": ["Candle", "Blow out", "DARKNESS TAX: 1 COPPER"],
		&"teeth_pulled": ["Tooth Jar", "Inspect", "PAID IN FULL"],
		&"recruiting_office": ["Poster", "Open", "TERMS: FOREVER"],
		&"laundry_of_grievances": ["Mangle", "Turn", "PRESSED, UNREAD"],
		&"office_of_forms": ["Form Dispenser", "Pull", "FORM 0 ISSUED"],
		&"archive_of_lost_applications": ["PENDING Drawer", "Open", "PENDING"],
		&"parfumerie_exquise": ["Tester Bottle", "Sniff", "SANS-AIL"],
		&"smile_studio": ["Mirror", "Look", "SMILE APPROVED"],
	}
	var data := SaveData.new()
	for shop: StringName in expected:
		var row: Array = expected[shop]
		assert_str(ShopSecrets.speaker(shop)).is_equal(row[0])
		assert_str(ShopSecrets.prompt(data, shop)).is_equal(row[1])
		assert_str(ShopSecrets.stamp_text(shop)).is_equal(row[2])
