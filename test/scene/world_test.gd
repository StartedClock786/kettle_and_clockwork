extends GdUnitTestSuite
## Slice 2 chunk 3 (plan sections 3 and 4.1): SceneRouter, spawn markers,
## gates, the Camp Hub and Test Field shells, Campfires (discover, Rest,
## ledger), the kettle spot, wipe back to the last rested
## Campfire, party HP carried across scene changes, and the saves on rest and
## scene change.
##
## Every test uses its own GameState on a temporary save directory and its
## own SceneRouter, which loads scenes under a host node, so the real
## autoloads, user:// and the gdUnit runner's scene are never touched.
##
## Slice 3 chunk 1 retired the three Campfire-menu Travel tests (Travel moved
## to the carriages; see the Slice 3 plan's Changes log). The two tests of
## SceneRouter.travel_to_campfire stay: the wipe respawn still uses it.
##
## Tests of 0.2 s or more (16 Dec 2026 timing) are in test/slow/world_slow_test.gd;
## tools/test.sh dev leaves that folder out.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	_dir = create_temp_dir("world_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	_host = auto_free(Node2D.new())
	add_child(_host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, _host)
	add_child(_router)


func after_test() -> void:
	SaveStoreTestHelper.remove_tree(_dir)


# --- helpers ---

func _store() -> SaveStore:
	return SaveStore.new(_dir)


func _on_disk() -> SaveData:
	return _store().read().data


func _start() -> Region:
	_gs.new_game()
	return _router.start_game()


func _region() -> Region:
	return _router.current_region()


func _p1() -> Player:
	return _region().player(1)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## Waits until the router shows a different scene than [param before] (or
## [param max_frames] pass).
func _wait_for_change(before: Node, max_frames: int = 20) -> void:
	for i: int in max_frames:
		if _router.current_scene() != before:
			return
		await get_tree().physics_frame


func _spawn_pos(spawn_id: StringName, index: int = 1) -> Vector2:
	return _region().spawn_marker(spawn_id).position_for(index)


func _open_menu(fire_id: StringName) -> CampfireMenu:
	var p: Player = _p1()
	var fire: Campfire = _region().campfire(fire_id)
	fire.interact(p)
	return p.modal as CampfireMenu


func _wipe(p: Player) -> void:
	p.take_damage(99999.0)
	p.party.tick(1.0)  # past the auto-tag invulnerability
	p.take_damage(99999.0)


# --- world map and scenes ---

func test_every_world_map_scene_loads_as_a_region_with_its_id() -> void:
	for id: StringName in WorldMap.SCENES:
		var packed: PackedScene = load(WorldMap.scene_path(id)) as PackedScene
		assert_object(packed).is_not_null()
		var node: Node = auto_free(packed.instantiate())
		assert_bool(node is Region).is_true()
		assert_str(String((node as Region).region_id)).is_equal(String(id))


func test_go_to_an_unknown_scene_changes_nothing() -> void:
	var camp: Region = _start()
	assert_object(_router.go_to(&"nowhere", &"x")).is_null()
	assert_object(_router.current_scene()).is_same(camp)


func test_menu_selection_wraps_and_back_closes() -> void:
	_start()
	var menu: CampfireMenu = _open_menu(&"camp")
	menu.move(-1)
	assert_int(menu.selected).is_equal(2)
	menu.move(1)
	assert_int(menu.selected).is_equal(0)
	menu.back()
	assert_bool(_p1().has_modal()).is_false()


func test_travel_does_not_rest_or_move_the_respawn_point() -> void:
	_start()
	_gs.discover_campfire(&"field")
	_p1().take_damage(30.0)
	var hp: float = _p1().party.slots[0].health.current
	_router.travel_to_campfire(&"field")
	assert_float(_p1().party.slots[0].health.current).is_equal(hp)
	assert_str(String(_gs.data.respawn_campfire)).is_equal("camp")


func test_travel_within_the_same_scene_moves_the_party() -> void:
	var camp: Region = _start()
	_p1().global_position = Vector2(900, 300)
	assert_object(_router.travel_to_campfire(&"camp")).is_same(camp)
	assert_vector(_p1().global_position).is_equal(_spawn_pos(&"camp_fire"))


# --- kettle spot ---

func test_kettle_spot_shows_its_line_and_sets_the_flag() -> void:
	_start()
	var spots: Array[KettleSpot] = []
	_region()._collect(_region(), spots, KettleSpot)
	var spot: KettleSpot = spots[0]
	spot.set_process(false)
	assert_bool(spot.is_showing_line()).is_false()
	spot.interact(_p1())
	assert_bool(spot.is_showing_line()).is_true()
	assert_str(spot.line_text()).contains("Repossessed")
	assert_bool(_gs.data.flag(SaveData.FLAG_KETTLE_SPOT_SEEN)).is_true()
	spot.step(2.9)
	assert_bool(spot.is_showing_line()).is_true()
	spot.step(0.2)
	assert_bool(spot.is_showing_line()).is_false()


# --- 2P-readiness ---

func test_two_rigs_both_arrive_at_the_spawn() -> void:
	_gs.player_count = 2
	_start()
	assert_int(_region().players().size()).is_equal(2)
	_router.go_to(WorldMap.TEST_FIELD, &"west_entry")
	var ps: Array[Player] = _region().players()
	assert_int(ps.size()).is_equal(2)
	assert_vector(ps[0].global_position).is_equal(_spawn_pos(&"west_entry", 1))
	assert_vector(ps[1].global_position).is_equal(_spawn_pos(&"west_entry", 2))
	assert_int(ps[1].player_index).is_equal(2)
	assert_float(ps[0].global_position.distance_to(ps[1].global_position)).is_greater(20.0)


func test_rest_heals_every_player() -> void:
	_gs.player_count = 2
	var camp: Region = _start()
	camp.player(2).take_damage(30.0)
	camp.campfire(&"camp").rest(camp.player(1))
	assert_float(camp.player(2).party.slots[0].health.fraction()).is_equal(1.0)


# --- title screen ---

func test_title_new_game_goes_through_the_router_to_camp() -> void:
	var t: TitleScreen = auto_free(TitleScreen.new()) as TitleScreen
	t.game_state = _gs
	t.router = _router
	add_child(t)
	t.press_new_game()
	await _frames(2)
	assert_str(String(_router.current_scene_id)).is_equal("camp")
	assert_vector(_p1().global_position).is_equal(_spawn_pos(&"camp_fire"))


func test_title_continue_lands_at_the_saved_respawn_campfire() -> void:
	var save := SaveData.new()
	save.discover_campfire(&"field")
	save.respawn_campfire = &"field"
	_store().write(save)
	var t: TitleScreen = auto_free(TitleScreen.new()) as TitleScreen
	t.game_state = _gs
	t.router = _router
	add_child(t)
	t.press_continue()
	await _frames(2)
	assert_str(String(_router.current_scene_id)).is_equal("test_field")
	assert_vector(_p1().global_position).is_equal(_spawn_pos(&"field_fire"))


# --- the active hero's sprite on arrival ---

func test_arriving_shows_the_active_hero_before_the_first_tick() -> void:
	_start()
	var p: Player = _p1()
	assert_bool(p.party.request_swap()).is_true()
	var hero: StringName = p.active_hero_id()
	assert_str(String(hero)).is_not_equal(String(p.party.slots[0].hero_id()))
	# In and back out: no physics tick between arriving and looking.
	for trip: Array in [[WorldMap.TEST_FIELD, &"field_fire"],
			[WorldMap.CAMP, WorldMap.campfire_spawn(WorldMap.CAMP_CAMPFIRE)]]:
		_router.go_to(trip[0], trip[1])
		assert_str(String(_p1().active_hero_id())).is_equal(String(hero))
		assert_str(String(_p1().hero_sprite.art_id)).is_equal(String(hero))


func test_a_wipe_shows_the_first_hero_at_once() -> void:
	_start()
	var p: Player = _p1()
	p.party.request_swap()
	p.update_sprite()
	p.respawn()
	assert_str(String(p.hero_sprite.art_id)).is_equal(String(p.active_hero_id()))


func test_choosing_a_party_led_by_a_fallen_hero_shows_the_living_one() -> void:
	_start()
	var p: Player = _p1()
	var ids: Array[StringName] = p.party_ids()
	p.party.slots[0].health.damage(99999.0)
	p.change_party(ids)
	assert_str(String(p.active_hero_id())).is_equal(String(ids[1]))
	assert_str(String(p.hero_sprite.art_id)).is_equal(String(ids[1]))
