extends GdUnitTestSuite
## Slice 5 chunk 6: who is painted on the Floodgate Wharf. Its six citizens have
## six different pictures, the lost old man takes the dock clerk's place at
## night, and nobody in the other districts borrows one.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const CUSTOMERS: Dictionary = {&"citadel_citizen_10": "citizen_queuer",
	&"citadel_citizen_11": "citizen_market_shopper"}

var _dir: String
var _gs: Node
var _router: Node


func before_test() -> void:
	_dir = create_temp_dir("fronts_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	var host: Node2D = auto_free(Node2D.new())
	add_child(host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, host)
	add_child(_router)
	_gs.new_game()
	_router.start_game()
	_router.go_to(WorldMap.CITADEL, WorldMap.CITADEL_ENTRY_SPAWN)


func after_test() -> void:
	ArtCatalog.reset()
	SaveStoreTestHelper.remove_tree(_dir)


func _region() -> Region:
	return _router.current_region()


func _wharf() -> Array[Citizen]:
	var out: Array[Citizen] = []
	for node: Node in _region().get_node(^"Citizens").get_children():
		var c: Citizen = node as Citizen
		if c.district_id == &"wharf":
			out.append(c)
	return out


func test_every_wharf_citizen_has_a_picture_of_its_own_and_nobody_else_has() -> void:
	var seen: Array[StringName] = []
	for c: Citizen in _wharf():
		assert_bool(c.body_sprite.is_shown()).override_failure_message(c.name).is_true()
		assert_bool(seen.has(c.art_id)).override_failure_message(c.name).is_false()
		seen.append(c.art_id)
	assert_int(seen.size()).is_equal(6)
	for node: Node in _region().get_node(^"Citizens").get_children():
		var c: Citizen = node as Citizen
		if CUSTOMERS.has(c.citizen_id):
			# The eel lady's two customers: their own, never a borrowed one.
			assert_str(c.art_id).is_equal(CUSTOMERS[c.citizen_id])
			assert_bool(c.body_sprite.is_shown()).is_equal(ArtCatalog.has_art(c.art_id))
		elif c.district_id != &"wharf":
			assert_str(c.art_id).override_failure_message(c.name).is_empty()


func test_the_clerk_is_there_by_day_and_the_wanderer_by_night() -> void:
	var by_art: Dictionary = {}
	for c: Citizen in _wharf():
		by_art[c.art_id] = c
	for phase: StringName in [DayPhase.DAY, DayPhase.NIGHT]:
		for id: StringName in by_art:
			var only: PhaseOnly = PhaseOnly.of(by_art[id])
			if only == null:
				continue
			only.apply(phase)
			assert_bool((by_art[id] as Citizen).visible).override_failure_message(id).is_equal(
				(id == &"citizen_dock_clerk") == (phase == DayPhase.DAY))
	assert_object(PhaseOnly.of(by_art[&"citizen_dock_clerk"])).is_not_null()
	assert_object(PhaseOnly.of(by_art[&"citizen_night_wanderer"])).is_not_null()
