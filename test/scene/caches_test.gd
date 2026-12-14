extends GdUnitTestSuite
## Slice 4 chunk 2 (plan sections 4.2, 4.3 and 4.11): hidden caches and the
## Lost Receipts in play. The Lab's two caches (a day receipt by the porter,
## a night Core by the dark alley) are the test bed; the Citadel's catalog
## gives the set its 21 receipts.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	_dir = create_temp_dir("caches_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	_host = auto_free(Node2D.new())
	add_child(_host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, _host)
	add_child(_router)


func after_test() -> void:
	Tuning.load_all()
	SaveStoreTestHelper.remove_tree(_dir)


func _region() -> Region:
	return _router.current_region()


func _lab() -> Region:
	_gs.new_game()
	_router.start_game()
	_router.go_to(WorldMap.LAB, WorldMap.LAB_START_SPAWN)
	return _region()


func _p1() -> Player:
	return _region().player(1)


func _cache(name: String) -> CacheSpot:
	return _region().get_node("NightCorner/" + name) as CacheSpot


func _on_disk() -> SaveData:
	return SaveStore.new(_dir).read().data


## Stands player 1 on the cache and presses Interact (as the sensor would).
func _interact_at(spot: CacheSpot) -> bool:
	_p1().global_position = spot.global_position
	await get_tree().physics_frame
	await get_tree().physics_frame
	return _p1().try_interact()


func _set_phase(phase: StringName) -> void:
	_region().set_phase(phase)


func _menu() -> CampfireMenu:
	var fire: Campfire = _region().campfire(WorldMap.LAB_CAMPFIRE)
	_p1().global_position = fire.global_position + Vector2(0, 24)
	fire.interact(_p1())
	return _p1().modal as CampfireMenu


func _open_all_receipts_but(keep: StringName) -> void:
	for def: CacheDef in Tuning.caches.receipts():
		if def.cache_id != keep:
			_gs.data.caches_opened.append(def.cache_id)


# --- opening ---

func test_interact_opens_the_day_cache_and_stamps_a_practice_receipt() -> void:
	_lab()
	var spot: CacheSpot = _cache("DayCache")
	assert_bool(await _interact_at(spot)).is_true()
	assert_bool(spot.is_opened()).is_true()
	assert_array(_gs.data.caches_opened).is_equal([&"lab_day_cache"])
	assert_str(spot.last_stamp.text).is_equal(ReceiptSet.PRACTICE_STAMP)
	# Practice receipts never count toward the set.
	assert_int(_gs.receipts().found()).is_equal(0)
	assert_array(_on_disk().caches_opened).is_equal([&"lab_day_cache"])


func test_a_cache_opens_once() -> void:
	_lab()
	var spot: CacheSpot = _cache("DayCache")
	assert_int(spot.open_by(_p1())).is_equal(CacheRules.Outcome.RECEIPT)
	assert_int(spot.open_by(_p1())).is_equal(CacheRules.Outcome.REFUSED)
	assert_array(_gs.data.caches_opened).is_equal([&"lab_day_cache"])
	# An opened cache is no longer an interactable.
	assert_bool(spot.hatch.is_in_group(&"interactables")).is_false()
	assert_bool(await _interact_at(spot)).is_false()


func test_an_opened_cache_stays_open_across_quit_and_continue() -> void:
	_lab()
	_cache("DayCache").open_by(_p1())
	_gs.end_game()
	assert_bool(_gs.continue_game()).is_true()
	_router.start_game()
	_router.go_to(WorldMap.LAB, WorldMap.LAB_START_SPAWN)
	var spot: CacheSpot = _cache("DayCache")
	assert_bool(spot.is_opened()).is_true()
	assert_bool(spot.can_open()).is_false()
	assert_int(spot.open_by(_p1())).is_equal(CacheRules.Outcome.REFUSED)


func test_an_opened_cache_stays_open_after_a_rest_and_a_phase_change() -> void:
	_lab()
	var spot: CacheSpot = _cache("DayCache")
	spot.open_by(_p1())
	_set_phase(&"night")
	_set_phase(&"day")
	assert_bool(spot.is_opened()).is_true()
	assert_bool(spot.can_open()).is_false()


func test_a_night_cache_cannot_be_opened_by_day() -> void:
	_lab()
	var spot: CacheSpot = _cache("NightCache")
	assert_bool(spot.shut).is_true()
	assert_bool(spot.hatch.is_in_group(&"interactables")).is_false()
	assert_bool(await _interact_at(spot)).is_false()
	assert_int(spot.open_by(_p1())).is_equal(CacheRules.Outcome.REFUSED)
	assert_array(_gs.data.caches_opened).is_empty()
	assert_int(_gs.wallet().cores).is_equal(0)


func test_a_day_cache_cannot_be_opened_at_night() -> void:
	_lab()
	_set_phase(&"night")
	var spot: CacheSpot = _cache("DayCache")
	assert_int(spot.open_by(_p1())).is_equal(CacheRules.Outcome.REFUSED)
	assert_array(_gs.data.caches_opened).is_empty()


func test_the_night_core_cache_pays_exactly_one_core_at_night() -> void:
	_lab()
	_set_phase(&"night")
	var spot: CacheSpot = _cache("NightCache")
	assert_bool(spot.hatch.is_in_group(&"interactables")).is_true()
	assert_bool(await _interact_at(spot)).is_true()
	assert_int(_gs.wallet().cores).is_equal(1)
	assert_str(spot.last_stamp.text).is_equal(CacheSpot.CORE_STAMP)
	spot.open_by(_p1())
	assert_int(_gs.wallet().cores).is_equal(1)
	assert_int(_on_disk().wallet.cores).is_equal(1)


func test_game_state_refuses_a_cache_out_of_phase() -> void:
	_lab()
	var outcome: CacheRules.Outcome = _gs.open_cache(&"screen_0_10", CacheDef.Contents.RECEIPT,
		CacheDef.Phase.NIGHT)
	assert_int(outcome).is_equal(CacheRules.Outcome.REFUSED)
	assert_array(_gs.data.caches_opened).is_empty()


# --- the Lost Receipts ---

func test_a_catalogued_receipt_stamps_its_count() -> void:
	_lab()
	_cache("DayCache").cache_id = &"mill_race"  # a day receipt (section 4.2)
	var spot: CacheSpot = _cache("DayCache")
	spot.open_by(_p1())
	assert_str(spot.last_stamp.text).is_equal("LOST RECEIPT 1/21")
	assert_int(_gs.receipts().found()).is_equal(1)


func test_the_21st_receipt_sets_receipts_complete_once() -> void:
	_lab()
	_open_all_receipts_but(&"mill_race")
	assert_bool(_gs.data.flag(ReceiptSet.COMPLETE_FLAG)).is_false()
	_gs.open_cache(&"mill_race", CacheDef.Contents.RECEIPT, CacheDef.Phase.DAY)
	assert_bool(_gs.data.flag(ReceiptSet.COMPLETE_FLAG)).is_true()
	assert_bool(_on_disk().flag(ReceiptSet.COMPLETE_FLAG)).is_true()
	# Opening a Core cache afterwards does not raise it again.
	_gs.data.set_flag(ReceiptSet.COMPLETE_FLAG, false)
	_gs.open_cache(&"tally_gears", CacheDef.Contents.CORE, CacheDef.Phase.DAY)
	assert_bool(_gs.data.flag(ReceiptSet.COMPLETE_FLAG)).is_false()


func test_the_ledger_has_a_receipts_page_counting_per_district() -> void:
	_lab()
	_gs.open_cache(&"mill_race", CacheDef.Contents.RECEIPT, CacheDef.Phase.DAY)
	_gs.open_cache(&"lift_a_top", CacheDef.Contents.RECEIPT, CacheDef.Phase.DAY)
	var menu: CampfireMenu = _menu()
	menu.select_item("Ledger")
	menu.choose()
	assert_bool(menu.select_item(CampfireMenu.RECEIPTS_PAGE)).is_true()
	menu.choose()
	assert_int(menu.page).is_equal(CampfireMenu.Page.RECEIPTS)
	var lines: Array[String] = menu.info_lines()
	assert_str(lines[0]).is_equal("Lost Receipts: 2 / 21")
	assert_array(lines).contains(["Baker's Row 1 / 4", "Garrison Steps 1 / 4",
		"Floodgate Wharf 0 / 4"])
	assert_array(menu.items()).is_equal([CampfireMenu.AUDIT_PAGE, CampfireMenu.BACK])
	menu.choose()
	assert_int(menu.page).is_equal(CampfireMenu.Page.LEDGER)
	menu.select_item(CampfireMenu.RECEIPTS_PAGE)
	menu.choose()
	menu.back()
	assert_int(menu.page).is_equal(CampfireMenu.Page.MAIN)


# --- F1 and F2 ---

func test_f1_open_all_caches_opens_every_catalogued_cache() -> void:
	_lab()
	var panel: TuningPanel = _region().get_node("TuningPanel") as TuningPanel
	assert_str(panel.open_caches_button.text).is_equal("Open all caches")
	assert_int(panel.open_all_caches()).is_equal(24)
	assert_int(_gs.receipts().found()).is_equal(21)
	assert_int(_gs.wallet().cores).is_equal(3)
	assert_bool(_gs.data.flag(ReceiptSet.COMPLETE_FLAG)).is_true()
	# Twice changes nothing.
	assert_int(panel.open_all_caches()).is_equal(0)
	assert_int(_gs.wallet().cores).is_equal(3)
	assert_int(_on_disk().caches_opened.size()).is_equal(24)


func test_f2_shows_receipts_once_one_is_found() -> void:
	_lab()
	var overlay: Node = _region().get_node("DebugOverlay")
	var lines: Array[String] = overlay.call(&"lines")
	for line: String in lines:
		assert_bool(line.begins_with("Receipts:")).is_false()
	_gs.open_cache(&"mill_race", CacheDef.Contents.RECEIPT, CacheDef.Phase.DAY)
	assert_array(overlay.call(&"lines")).contains(["Receipts: 1/21"])


# --- The Refund (section 4.3; chunk 4 spawns it at camp) ---

func _refund() -> RefundClerk:
	var clerk := RefundClerk.new()
	clerk.auto_step = false
	_region().add_child(clerk)
	return clerk


func _play(clerk: RefundClerk) -> void:
	for i: int in 2000:
		if clerk.is_done():
			return
		clerk.step(0.05)


func test_the_refund_plays_once_and_leaves_the_framed_cheque() -> void:
	_lab()
	var clerk: RefundClerk = _refund()
	assert_bool(clerk.clerk_visible()).is_true()
	assert_bool(clerk.cheque_hung()).is_false()
	_play(clerk)
	assert_bool(clerk.is_done()).is_true()
	assert_str(clerk.last_stamp.text).is_equal(RefundClerk.STAMP_TEXT)
	assert_bool(clerk.cheque_hung()).is_true()
	assert_bool(clerk.clerk_visible()).is_false()
	assert_bool(_gs.data.flag(RefundClerk.PAID_FLAG)).is_true()
	assert_bool(_on_disk().flag(RefundClerk.PAID_FLAG)).is_true()
	# A clerk spawned again only shows the cheque.
	var again: RefundClerk = _refund()
	assert_bool(again.is_done()).is_true()
	assert_bool(again.cheque_hung()).is_true()
	assert_bool(again.clerk_visible()).is_false()


func test_the_refund_resident_waits_on_receipts_complete() -> void:
	var def: CampResidentDef = Tuning.camp_residents.get_def(&"the_refund")
	assert_array(def.requires_flags).is_equal([ReceiptSet.COMPLETE_FLAG])
