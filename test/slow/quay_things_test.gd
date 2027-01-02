extends GdUnitTestSuite
## Slice 5 chunk 5, task F (30 Dec 2026): signs, camp gate, drawbridge, Goods Hoist,
## clutter and boats of the Floodgate Wharf. The pictures follow the states and
## change nothing in play; only the hoist's towers and the dock clerk's crates are
## solid (user), with and without art.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
## The cliff is solid down to here.
const CLIFF_FOOT: float = 6400.0
## Kept free for the bargee's sunk barge (user, 30 Dec 2026).
const BARGEE_PLACE := Rect2(4990, 6640, 560, 240)

var _dir: String
var _gs: Node
var _region: Region


func before_test() -> void:
	_dir = create_temp_dir("quay_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	_gs.player_count = 2
	_gs.new_game()


func after_test() -> void:
	ArtCatalog.reset()
	SaveStoreTestHelper.remove_tree(_dir)


func _enter() -> void:
	var host: Node2D = auto_free(Node2D.new())
	add_child(host)
	var router: Node = auto_free(SCENE_ROUTER.new())
	router.configure(_gs, host)
	add_child(router)
	router.start_game()
	router.go_to(WorldMap.CITADEL, WorldMap.CITADEL_ENTRY_SPAWN)
	_region = router.current_region()


func _bridge() -> Drawbridge:
	return _region.get_node(^"Drawbridge") as Drawbridge


func _hoist() -> TravelShortcut:
	return _region.get_node(^"Shortcuts/LiftA") as TravelShortcut


func _props(box: String) -> Array[ArtProp]:
	var out: Array[ArtProp] = []
	for node: Node in _region.get_node(NodePath(box)).get_children():
		out.append(node as ArtProp)
	return out


## True where a hero cannot stand.
func _solid(at: Vector2) -> bool:
	var query := PhysicsPointQueryParameters2D.new()
	query.position = at
	query.collision_mask = CollisionLayers.WORLD
	return not _region.get_world_2d().direct_space_state.intersect_point(query).is_empty()


# --- signs ---

func test_every_sign_shows_its_boards_and_its_words_only_when_near() -> void:
	_enter()
	var signs: Array[Node] = get_tree().get_nodes_in_group(&"signposts")
	assert_int(signs.size()).is_equal(18)
	for s: Signpost in signs:
		assert_bool(s.art.picture.is_shown()).override_failure_message(s.name).is_true()
		assert_str(s.art.picture.animation).is_equal(s.points)
		assert_bool(s.label_shown).is_false()
	for want: Array in [["SignDrawbridge", &"right"], ["SignMillRace", &"left"], ["SignWharfLanding", &"both"]]:
		assert_str((_region.get_node("Signposts/" + String(want[0])) as Signpost).points).is_equal(want[1])
	assert_str((_region.get_node(^"BriarSign") as Signpost).points).is_equal(&"closed")
	var near: Signpost = _region.get_node(^"Signposts/SignMillRace") as Signpost
	_region.player(1).global_position = near.global_position + Vector2(30, 0)
	near.refresh()
	assert_bool(near.label_shown).is_true()


func test_map_and_notice_posts_are_painted_and_fade_for_either_player() -> void:
	_enter()
	var posts: Array[Node] = get_tree().get_nodes_in_group(&"map_posts") \
		+ get_tree().get_nodes_in_group(&"audit_challenges")
	assert_int(posts.size()).is_greater(9)
	for post: Node2D in posts:
		var art: ArtProp = post.get_node(^"Art") as ArtProp
		assert_bool(art.picture.is_shown()).is_true()
		for i: int in [1, 2]:
			var p: Player = _region.player(i)
			var home: Vector2 = p.global_position
			p.global_position = post.global_position - Vector2(0, 12)
			art.update_fade()
			assert_float(art.picture.modulate.a).is_equal_approx(Tuning.art.behind_alpha, 0.001)
			p.global_position = home
			art.update_fade()
			assert_float(art.picture.modulate.a).is_equal(1.0)


func test_the_camp_gate_does_not_cover_a_hero_who_arrives_and_shines_at_night() -> void:
	_enter()
	var arch: CampGateArch = _region.get_node(^"CampGateArch") as CampGateArch
	assert_vector(_region.player(1).global_position).is_equal_approx(Vector2(5760, 7960), Vector2(40, 10))
	assert_bool(arch.picture.is_shown()).is_true()
	# From the head to the feet; the second player starts a step further down.
	assert_float(arch.picture_rect().position.y).is_greater(_region.player(1).global_position.y)
	assert_object(arch.body).is_null()
	assert_bool(arch.lights[0].enabled).is_false()
	_gs.data.time_phase = SaveData.PHASE_NIGHT
	arch._process(0.0)
	assert_bool(arch.lights[0].enabled and arch.lights[1].enabled).is_true()


# --- the drawbridge ---

func test_the_raised_bridge_stands_on_both_banks_and_blocks() -> void:
	_enter()
	var art: DrawbridgeArt = _bridge().art
	assert_bool(art.visible).is_true()
	assert_int(art.leaves.size()).is_equal(2)
	assert_bool(_bridge().is_blocking()).is_true()
	assert_float(art.reach()).is_equal(0.0)
	var near: float = 0.0
	assert_float(art.steepness()).is_greater(1.0)
	for leaf: Node2D in art.leaves:
		assert_int(leaf.z_index).is_equal(0)
		near += 1.0 if leaf.global_position.x < _bridge().global_position.x else 0.0
	assert_float(near).is_equal(1.0)
	# Nobody can walk where the towers stand: in the river, beside the way.
	assert_int(art.posts.size()).is_equal(4)
	var way := Rect2(_bridge().global_position - _bridge().size / 2.0, _bridge().size)
	for post: ArtProp in art.posts:
		assert_object(post.body).is_null()
		var at: Vector2 = post.global_position
		assert_bool(_region.is_floor(_region.ground.local_to_map(at))).override_failure_message(str(at)).is_false()
		assert_bool(way.has_point(at)).override_failure_message(str(at)).is_false()


func test_both_halves_come_down_and_meet_and_the_deck_is_dry() -> void:
	_enter()
	var bridge: Drawbridge = _bridge()
	var middle: Vector2 = bridge.global_position
	var river: RiverArt = _region.get_node(^"Rivers") as RiverArt
	assert_bool(river.is_wet(middle)).is_true()
	_gs.set_flag(Drawbridge.CITADEL_FLAG, true)
	bridge.step(0.0)
	bridge.step(1.0)
	bridge.art.refresh()
	assert_float(bridge.art.reach()).is_between(100.0, 351.0)
	assert_bool(bridge.is_blocking()).is_true()
	assert_bool(river.is_wet(middle)).is_true()
	bridge.step(1.0)
	bridge.art.refresh()
	assert_float(bridge.art.reach()).is_equal_approx(bridge.size.x / 2.0, 0.01)
	assert_bool(bridge.is_blocking()).is_false()
	assert_float(bridge.art.steepness()).is_equal(0.0)
	# Now it is ground: always under the heroes.
	for leaf: Node2D in bridge.art.leaves:
		assert_int(leaf.z_index).is_equal(-1)
	assert_bool(river.is_wet(middle)).is_false()
	assert_bool(river.is_wet(middle + Vector2(0, 100))).is_true()
	await get_tree().physics_frame
	await get_tree().physics_frame
	for x: float in range(-340, 341, 20):
		for y: float in [-50.0, 0.0, 50.0]:
			assert_bool(_solid(middle + Vector2(x, y))).is_false()


func test_a_bridge_saved_lowered_is_down_at_once() -> void:
	_gs.set_flag(Drawbridge.CITADEL_FLAG, true)
	_enter()
	assert_float(_bridge().art.reach()).is_equal_approx(352.0, 0.01)
	assert_float(_bridge().art.steepness()).is_equal(0.0)


func test_a_hero_walks_between_the_back_and_the_front_chains() -> void:
	_gs.set_flag(Drawbridge.CITADEL_FLAG, true)
	_enter()
	var art: DrawbridgeArt = _bridge().art
	assert_bool(_bridge().y_sort_enabled and art.y_sort_enabled).is_true()
	var half: float = _bridge().size.y / 2.0
	for i: int in art.posts.size():
		assert_float(absf(art.chains[i].position.y)).is_greater(half)
	# Behind a front chain it goes see-through, and only that one.
	_region.player(2).global_position = _bridge().global_position + Vector2(-600, 0)
	_region.player(1).global_position = _bridge().global_position + Vector2(-210, 40)
	art._process(0.0)
	for i: int in art.posts.size():
		var behind: bool = art.posts[i].position.x < 0.0 and art.posts[i].position.y > 0.0
		assert_float(art.chains[i].modulate.a).is_equal_approx(Tuning.art.behind_alpha if behind else 1.0, 0.001)


# --- the hoist ---

func test_the_hoists_gates_follow_the_lock() -> void:
	_enter()
	var art: HoistArt = _hoist().art as HoistArt
	assert_bool(_hoist().is_painted()).is_true()
	assert_str(art.top_tower.picture.animation).is_equal(&"open")
	assert_str(art.bottom_tower.picture.animation).is_equal(&"idle")
	_hoist().unlock()
	art.refresh()
	assert_str(art.bottom_tower.picture.animation).is_equal(&"open")
	assert_object((_region.get_node(^"Shortcuts/LiftB") as TravelShortcut).art).is_null()


func test_its_towers_are_solid_and_both_ends_can_be_reached(placeholders: bool,
		test_parameters := [[false], [true]]) -> void:
	ArtCatalog.set_placeholders(placeholders)
	_enter()
	await get_tree().physics_frame
	for end: Vector2 in [_hoist().top_position(), _hoist().bottom_position()]:
		assert_bool(_solid(end - Vector2(0, 40))).is_true()
		# A hero's feet are 10 px wide on each side.
		for off: Vector2 in [Vector2.ZERO, Vector2(0, -10), Vector2(-10, 0), Vector2(10, 0), Vector2(0, 60),
				Vector2(-60, 10), Vector2(80, 10)]:
			assert_bool(_solid(end + off)).override_failure_message("%s %s" % [end, off]).is_false()


func test_the_rider_stands_in_the_crate_and_gets_out_as_before() -> void:
	_enter()
	var art: HoistArt = _hoist().art as HoistArt
	var p: Player = _region.player(1)
	var ride: ShortcutRide = _hoist().use(_hoist().top_end, p)
	ride.advance(ride.duration / 2.0)
	assert_vector(p.global_position).is_equal_approx(_hoist().point_at(0.5), Vector2(0.1, 0.1))
	var crate: Node2D = art.crates[ride]
	assert_vector(crate.global_position).is_equal(p.global_position)
	var front: Node2D = crate.get_node(^"Front") as Node2D
	assert_int(p.z_index).is_between(crate.z_index + 1, crate.z_index + front.z_index - 1)
	var other: ShortcutRide = _hoist().start_ride(_region.player(2), false)
	assert_int(art.crates.size()).is_equal(2)
	ride.advance(ride.duration)
	assert_vector(p.global_position).is_equal(_hoist().bottom_position())
	assert_int(p.z_index).is_equal(0)
	assert_int(art.crates.size()).is_equal(1)
	other.free()  # cut short
	assert_int(_region.player(2).z_index).is_equal(0)
	assert_int(art.crates.size()).is_equal(0)


# --- clutter and boats ---

func test_only_the_clerks_crates_are_solid(placeholders: bool, test_parameters := [[false], [true]]) -> void:
	ArtCatalog.set_placeholders(placeholders)
	_enter()
	var solid: int = 0
	for thing: ArtProp in _props("Clutter") + _props("Boats"):
		assert_bool(thing.picture.is_shown()).is_equal(not placeholders)
		if thing.body != null:
			solid += 1
			assert_str(thing.art_id).is_equal(&"clerk_crates")
	assert_int(solid).is_equal(2)


func test_piles_stand_against_the_cliff_and_the_rest_is_low() -> void:
	_enter()
	await get_tree().physics_frame
	for thing: ArtProp in _props("Clutter"):
		if thing.body != null:
			continue
		var picture: Rect2 = thing.picture_rect()
		if String(thing.art_id).begins_with("pile_"):
			for x: float in range(int(picture.position.x), int(picture.end.x), 8):
				assert_bool(_solid(Vector2(x, CLIFF_FOOT - 4.0))).override_failure_message(
					"%s has room behind it at %s" % [thing.name, x]).is_true()
			# A hero's feet never come behind its ground line.
			assert_float(thing.global_position.y).is_less(CLIFF_FOOT + 10.0)
		elif thing.z_index == 0:
			assert_str(thing.art_id).is_equal(&"mooring_post")
			assert_float(float(ArtCatalog.entry(thing.art_id)["head"]) * ArtCatalog.ART_SCALE).is_less_equal(30.0)


func test_clutter_keeps_off_enemies_caches_signs_doors_and_spawns() -> void:
	_enter()
	var spots: Dictionary = {}
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		spots[node] = 48.0
	for group: StringName in [&"poi", &"signposts", &"audit_challenges"]:
		for node: Node in get_tree().get_nodes_in_group(group):
			spots[node] = 48.0
	assert_int(spots.size()).is_greater(100)
	# The citizens' stops are checked by make_citadel.py: the clerk stands at his crates.
	var rounds: Node = _region.get_node(^"Citizens")
	for thing: ArtProp in _props("Clutter"):
		var at: Vector2 = thing.global_position
		var half: float = thing.picture_rect().size.x / 2.0
		for node: Node2D in spots:
			if rounds.is_ancestor_of(node) or not _region.is_ancestor_of(node):
				continue
			var p: Vector2 = node.global_position
			var ground := Vector2(clampf(p.x, at.x - half, at.x + half), at.y)
			assert_float(ground.distance_to(p)).override_failure_message("%s by %s" % [thing.name, node.get_path()]) \
				.is_greater_equal(spots[node])


func test_the_boats_lie_in_deep_water_and_the_bargees_place_is_free() -> void:
	_enter()
	var boats: Array[ArtProp] = _props("Boats")
	assert_int(boats.size()).is_equal(2)
	for boat: ArtProp in boats:
		var picture: Rect2 = boat.picture_rect()
		for share: float in [0.1, 0.5, 0.9]:
			var at := Vector2(picture.position.x + share * picture.size.x, boat.global_position.y)
			assert_bool(_region.is_floor(_region.ground.local_to_map(at))).is_false()
			assert_float(RiverCourse.inside(at)).is_greater(RiverArt.WET)
	for thing: ArtProp in boats + _props("Clutter"):
		assert_bool(BARGEE_PLACE.intersects(thing.picture_rect())).override_failure_message(thing.name).is_false()


func test_without_the_pictures_the_old_shapes_come_back() -> void:
	_enter()
	ArtCatalog.set_placeholders(true)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_bool(_bridge().art.visible).is_false()
	assert_bool(_hoist().is_painted()).is_false()
	assert_bool((_hoist().art as HoistArt).rope.visible).is_false()
	assert_bool(TallyChain.is_painted()).is_false()
	assert_bool((_region.get_node(^"CampGateArch") as ArtProp).picture.is_shown()).is_false()
	var ride: ShortcutRide = _hoist().use(_hoist().top_end, _region.player(1))
	assert_int(_region.player(1).z_index).is_equal(0)
	ride.close()
	assert_vector(_region.player(1).global_position).is_equal(_hoist().bottom_position())
