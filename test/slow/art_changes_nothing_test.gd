extends GdUnitTestSuite
## Slice 5 chunk 0 (plan section 5): art changes nothing in play. The same
## scripted fight per enemy type, once with stand-in art and once with
## placeholders, must give the same positions, hits, damage and drops, tick
## for tick. Also: the Citadel's painted-ground layer and its Y-sorting.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const DT: float = 1.0 / 60.0
const TICKS: int = 260
const AT := Vector2(1500, 640)

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	_dir = create_temp_dir("art_%d" % Time.get_ticks_usec())


func after_test() -> void:
	ArtCatalog.reset()
	Tuning.load_all()
	SaveStoreTestHelper.remove_tree(_dir)


func _start(sub: String) -> void:
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir.path_join(sub)))
	for setter: StringName in [&"set_rng", &"set_coin_rng"]:
		var rng := RandomNumberGenerator.new()
		rng.seed = 4242
		_gs.call(setter, rng)
	add_child(_gs)
	_host = auto_free(Node2D.new())
	add_child(_host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, _host)
	add_child(_router)
	_gs.new_game()
	_router.start_game()


## One fight; returns what happened. The Brute punches, then the Gunslinger
## shoots, always straight at the enemy.
func _fight(scene: String, sub: String) -> Dictionary:
	_start(sub)
	_router.go_to(WorldMap.TEST_FIELD, &"field_fire")
	var region: Region = _router.current_region()
	# Only these two: the field's own enemies stay out of it.
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		node.free()
	region.loot_director().auto_step = false
	var p: Player = region.player(1)
	p.set_physics_process(false)
	p.global_position = AT
	var e: Enemy = (load("res://scenes/%s.tscn" % scene) as PackedScene).instantiate() as Enemy
	region.add_child(e)
	e.set_physics_process(false)
	e.global_position = AT + Vector2(40, 10)
	e.health = Health.new(5000.0)
	var log: Array = []
	var poses: Dictionary = {}
	# The Runner is out of a punch's reach at once.
	var swap_at: int = 10 if e is LootRunner else 130
	e.damaged.connect(func(r: DamageResult) -> void: log.append(["hit", r.final_damage]))
	p.hurt.connect(func(amount: float) -> void: log.append(["hurt", amount]))
	for i: int in TICKS:
		await get_tree().physics_frame
		p.party.active_slot().health.heal_full()
		var aim: Vector2 = (e.global_position - p.global_position).normalized()
		p.step(DT, Vector2.ZERO, aim, false, i == swap_at, i % 30 < 15)
		if e is LootRunner:
			e.tick_bleed(DT)
			e.step(DT)
		else:
			e.process_tick(DT)
		log.append([e.global_position, e.facing, p.global_position])
		if e.shows_art():
			e.update_sprite(DT)
			poses[e.body_sprite.animation] = true
	e.health.damage(e.health.current)
	e.call(&"_die")
	for drop: Pickup in region.loot_director().pickups():
		log.append(["drop", drop.kind, drop.amount])
	var out: Dictionary = {"log": log, "art": e.body_sprite.is_shown(), "poses": poses}
	# The whole scene goes, or its hero would stand in the next fight.
	_host.free()
	_router.free()
	_gs.free()
	await get_tree().physics_frame
	return out


@warning_ignore("unused_parameter")
func test_a_fight_is_the_same_with_art_and_without(scene: String, strike: String,
		test_parameters := [["walker", "strike"], ["digger", "strike"], ["shooter", "shoot"],
		["shielded", "strike"], ["heavy", "slam"], ["loot_runner", "walk"]]) -> void:
	ArtCatalog.use(TestArt.entries())
	var with_art: Dictionary = await _fight(scene, "on")
	ArtCatalog.use({})
	var without: Dictionary = await _fight(scene, "off")
	assert_bool(with_art.art).is_true()
	assert_bool(without.art).is_false()
	# It was a real fight, and the sprite showed it.
	var a: Array = with_art.log
	var b: Array = without.log
	assert_int(a.filter(func(l: Array) -> bool: return l[0] is String and l[0] == "hit").size()) \
		.is_greater(0)
	assert_bool(with_art.poses.keys().any(func(n: StringName) -> bool:
		return String(n).begins_with(strike))).override_failure_message(
		"%s showed only %s" % [scene, with_art.poses.keys()]).is_true()
	assert_int(a.size()).is_equal(b.size())
	for i: int in mini(a.size(), b.size()):
		if a[i] != b[i]:
			fail("%s: entry %d differs: %s with art, %s without" % [scene, i, str(a[i]), str(b[i])])
			return


# --- the Citadel ---

func test_the_wharfs_ground_art_has_no_say_in_the_floor() -> void:
	_start("citadel")
	var tiles: Dictionary = {}
	for m: String in ["mud", "wet_mud", "planks", "stone", "bridge", "steps"]:
		tiles[StringName(m)] = 1
	ArtCatalog.use(ArtCatalog.TABLE, TestArt.tiles(tiles))
	_router.go_to(&"citadel", &"camp_gate")
	var region: Region = _router.current_region()
	var art: GroundArt = region.get_node(^"WharfArt") as GroundArt
	assert_int(art.areas.size()).is_equal(art.materials.size())
	assert_bool(art.collision_enabled).is_false()
	assert_int(art.tile_set.get_physics_layers_count()).is_equal(0)
	var used: Rect2i = art.get_used_rect()
	# The Wharf, the strip beyond the drawbridge and the camp road, and the ways
	# through its retaining wall; nothing above that.
	assert_bool(Rect2i(0, 196, 381, 58).encloses(used)).override_failure_message(str(used)).is_true()
	var floor_now: Array = region.ground.get_used_cells()
	var bare: int = 0
	for cell: Vector2i in floor_now:
		if cell.y >= 197 and region.ground.get_cell_atlas_coords(cell) == PlaceholderTileset.FLOOR \
				and art.get_cell_source_id(cell) < 0:
			bare += 1
	assert_int(bare).override_failure_message("%d floor tiles unpainted" % bare).is_equal(0)


func test_the_wharfs_walls_and_edges_lie_where_they_belong() -> void:
	_start("edges")
	_router.go_to(&"citadel", &"camp_gate")
	var region: Region = _router.current_region()
	var ground: GroundArt = region.get_node(^"WharfArt") as GroundArt
	var edges: GroundArt = region.get_node(^"WharfEdges") as GroundArt
	for layer: GroundArt in [ground, edges]:
		assert_bool(layer.collision_enabled).is_false()
		assert_int(layer.tile_set.get_physics_layers_count()).is_equal(0)
		for m: String in layer.materials:
			assert_bool(ArtCatalog.TILES.has(StringName(m))).override_failure_message(m).is_true()
	# The sea wall is drawn on every wall tile of its row, and only there. (The
	# upper city's edge is the cliff: cliff_test.)
	var sea: int = ArtCatalog.TILES[&"sea_wall"]["row"]
	for x: int in range(1, 338):
		var solid: bool = region.ground.get_cell_atlas_coords(Vector2i(x, 247)) != PlaceholderTileset.FLOOR
		assert_bool(edges.get_cell_atlas_coords(Vector2i(x, 247)).y == sea).override_failure_message(str(x)) \
			.is_equal(solid)


func test_the_painted_rivers_are_looks_only_and_make_way_for_the_greybox() -> void:
	_start("rivers")
	_router.go_to(&"citadel", &"camp_gate")
	var rivers: RiverArt = _router.current_region().get_node(^"Rivers") as RiverArt
	assert_bool(rivers.visible).is_true()
	assert_array(rivers.find_children("*", "CollisionObject2D", true, false)).is_empty()
	for i: int in rivers.areas.size():
		for j: int in range(i + 1, rivers.areas.size()):
			assert_bool(rivers.areas[i].intersects(rivers.areas[j])).is_false()
	assert_int(rivers.thing_places.size()).is_equal(rivers.thing_kinds.size())
	for at: Vector2 in rivers.thing_places:
		assert_bool(rivers.areas.any(func(r: Rect2) -> bool: return r.has_point(at))) \
			.override_failure_message(str(at)).is_true()
	ArtCatalog.set_placeholders(true)
	await await_idle_frame()
	await await_idle_frame()
	assert_bool(rivers.visible).is_false()
	ArtCatalog.set_placeholders(false)
	await await_idle_frame()
	await await_idle_frame()
	assert_bool(rivers.visible).is_true()


## Wading (28 Dec 2026): only in the water, never on the bank or the bridge, for
## every kind of figure, and the hero walks exactly as without the pictures.
func test_wading_stirs_the_river_and_changes_nothing() -> void:
	_start("wading")
	_router.go_to(&"citadel", &"camp_gate")
	var region: Region = _router.current_region()
	var rivers: RiverArt = region.get_node(^"Rivers") as RiverArt
	assert_bool(rivers.is_wet(Vector2(4700, 6750))).is_true()
	assert_bool(rivers.is_wet(Vector2(4700, 6660))).is_false()
	assert_bool(rivers.is_wet(Vector2(5760, 6750))).is_false()
	var p: Player = region.player(1)
	p.set_physics_process(false)
	var citizen: Citizen = get_tree().get_nodes_in_group(&"citizens")[0] as Citizen
	citizen.set_physics_process(false)
	citizen.global_position = Vector2(4760, 6750)
	citizen.show()
	var ends: Array[Vector2] = []
	for painted: bool in [true, false]:
		ArtCatalog.set_placeholders(not painted)
		p.global_position = Vector2(4600, 6750)
		await await_idle_frame()
		for i: int in 30:
			p.step(1.0 / 60.0, Vector2.RIGHT, Vector2.ZERO, false)
			await get_tree().physics_frame
		await await_idle_frame()
		ends.append(p.global_position)
		assert_bool(rivers.wakes.waders.has(p.get_instance_id())).is_equal(painted)
		assert_bool(rivers.wakes.waders.has(citizen.get_instance_id())).is_equal(painted)
	assert_vector(ends[1]).is_equal(ends[0])
	ArtCatalog.set_placeholders(false)
	p.global_position = Vector2(4600, 6900)
	await await_idle_frame()
	await await_idle_frame()
	assert_bool(rivers.wakes.waders.has(p.get_instance_id())).is_false()
	assert_int(region.get_node(^"RiverSplashes").get_children().filter(
		func(n: Node) -> bool: return not n.is_queued_for_deletion()).size()).is_equal(1)


## Driftwood (28 Dec 2026): the Brute's punch and a bullet break it, out of
## reach it stays whole, and the attack notices nothing.
func test_attacks_break_the_driftwood_and_nothing_else_changes() -> void:
	_start("driftwood")
	_router.go_to(&"citadel", &"camp_gate")
	var region: Region = _router.current_region()
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		node.free()
	var rivers: RiverArt = region.get_node(^"Rivers") as RiverArt
	rivers.set_process(false)
	var p: Player = region.player(1)
	p.set_physics_process(false)
	for hero: String in ["brute", "gunslinger"]:
		if hero == "gunslinger":
			for i: int in 60:
				p.step(DT, Vector2.ZERO, Vector2.RIGHT, false, i == 0, false)
				await get_tree().physics_frame
		assert_str(String(p.hero_sprite.art_id)).is_equal(hero)
		var w: RiverDrift.Wood = rivers.drift.woods[0 if hero == "brute" else 1]
		for painted: bool in [false, true]:
			ArtCatalog.set_placeholders(not painted)
			rivers._refresh()
			p.global_position = w.at - Vector2(50, 0)
			var hits: Array = []
			for h: Node in p.find_children("*", "Hitbox", true, false):
				(h as Hitbox).hit.connect(func(_b: Hurtbox) -> void: hits.append(h))
			# Turned away from it: whole.
			await _attack(p, Vector2.LEFT)
			assert_bool(w.is_whole()).override_failure_message(hero + " hit behind him").is_true()
			await _attack(p, Vector2.RIGHT)
			assert_bool(w.is_whole()).override_failure_message(hero).is_equal(not painted)
			assert_array(hits).is_empty()
	var third: RiverDrift.Wood = rivers.drift.woods[2]
	rivers.blast(third.at + Vector2(500, 0), 100.0)
	assert_bool(third.is_whole()).is_true()
	rivers.blast(third.at + Vector2(50, 0), 100.0)
	assert_bool(third.is_whole()).is_false()


func _attack(p: Player, aim: Vector2) -> void:
	for i: int in 45:
		p.step(DT, Vector2.ZERO, aim, false, false, i < 3)
		await get_tree().physics_frame


## Fish (29 Dec 2026): the same blows kill a fish, out of reach it lives, and the
## attack notices nothing. The one the eel lady has called is safe.
func test_attacks_kill_a_fish_and_nothing_else_changes() -> void:
	_start("fish")
	_router.go_to(&"citadel", &"camp_gate")
	var region: Region = _router.current_region()
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		node.free()
	var rivers: RiverArt = region.get_node(^"Rivers") as RiverArt
	var p: Player = region.player(1)
	p.set_physics_process(false)
	var at := Vector2(4400, RiverFish.middle(4400))
	for hero: String in ["brute", "gunslinger"]:
		if hero == "gunslinger":
			for i: int in 60:
				p.step(DT, Vector2.ZERO, Vector2.RIGHT, false, i == 0, false)
				await get_tree().physics_frame
		assert_str(String(p.hero_sprite.art_id)).is_equal(hero)
		p.global_position = at - Vector2(50, 0)
		var hits: Array = []
		for h: Node in p.find_children("*", "Hitbox", true, false):
			(h as Hitbox).hit.connect(func(_b: Hurtbox) -> void: hits.append(h))
		var f: RiverFish.Fish = rivers.fish.fish[0 if hero == "brute" else 1]
		# As if it had not noticed him: held in its place while he attacks.
		for case: Array in [[Vector2.LEFT, false], [Vector2.RIGHT, true], [Vector2.RIGHT, false]]:
			f.called = case[1]
			for i: int in 45:
				if f.is_alive():
					f.at = at
					f.angle = 0.0
				p.step(DT, Vector2.ZERO, case[0], false, false, i < 3)
				await get_tree().physics_frame
			var hit: bool = case[0] == Vector2.RIGHT and not case[1]
			assert_bool(f.is_alive()).override_failure_message("%s %s" % [hero, case]).is_equal(not hit)
		assert_array(hits).is_empty()
	var third: RiverFish.Fish = rivers.fish.fish[2]
	third.at = at
	rivers.blast(at + Vector2(500, 0), 100.0)
	assert_bool(third.is_alive()).is_true()
	rivers.blast(at + Vector2(50, 0), 100.0)
	assert_bool(third.is_alive()).is_false()


func test_things_a_hero_can_walk_behind_are_y_sorted() -> void:
	_start("sorted")
	_router.go_to(&"citadel", &"camp_gate")
	var region: Region = _router.current_region()
	for n: String in ["Doors", "Signposts", "Landmarks", "Caches", "Shortcuts", "AuditPosts", "WharfProps",
			"Clutter", "Boats"]:
		var box: Node2D = region.get_node(NodePath(n)) as Node2D
		assert_bool(box.y_sort_enabled).override_failure_message(n).is_true()
	for s: Node in region.get_node(^"Shortcuts").get_children():
		assert_bool((s as Node2D).y_sort_enabled).is_true()


func test_the_empty_catalog_loads_the_wharf() -> void:
	ArtCatalog.use({})
	_start("empty")
	_router.go_to(&"citadel", &"camp_gate")
	var region: Region = _router.current_region()
	assert_object(region.player(1)).is_not_null()
	assert_bool(region.player(1).hero_sprite.visible).is_false()
	assert_int((region.get_node(^"WharfArt") as GroundArt).get_used_cells().size()).is_equal(0)
	assert_int((region.get_node(^"WharfEdges") as GroundArt).get_used_cells().size()).is_equal(0)
	assert_bool((region.get_node(^"Cliff") as CliffFace).is_painted()).is_false()
	assert_bool((region.get_node(^"Rivers") as RiverArt).visible).is_false()
