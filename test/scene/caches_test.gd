extends GdUnitTestSuite
## Slice 4 chunk 2 (plan sections 4.2, 4.3 and 4.11): hidden caches and the
## Lost Receipts in play. The Lab's two caches (a day receipt by the porter,
## a night Core by the dark alley) are the test bed; the Citadel's catalog
## gives the set its 21 receipts.
##
## Tests of 0.2 s or more (16 Dec 2026 timing) are in test/slow/caches_slow_test.gd;
## tools/test.sh dev leaves that folder out.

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


func test_a_day_cache_cannot_be_opened_at_night() -> void:
	_lab()
	_set_phase(&"night")
	var spot: CacheSpot = _cache("DayCache")
	assert_int(spot.open_by(_p1())).is_equal(CacheRules.Outcome.REFUSED)
	assert_array(_gs.data.caches_opened).is_empty()


func test_game_state_refuses_a_cache_out_of_phase() -> void:
	_lab()
	var outcome: CacheRules.Outcome = _gs.open_cache(&"screen_0_10", CacheDef.Contents.RECEIPT,
		CacheDef.Phase.NIGHT)
	assert_int(outcome).is_equal(CacheRules.Outcome.REFUSED)
	assert_array(_gs.data.caches_opened).is_empty()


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
