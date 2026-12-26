extends GdUnitTestSuite
## Slice 2 chunk 6 (plan section 4.5): the Test Field's 8 clusters (left to
## right, rising difficulty, every member at least 400 px from every member
## of another cluster), the main path that wakes them one at a time, the
## first-clear Gear Scrap (once per cluster per save), and clusters that
## stay cleared across scene changes until a rest.
##
## Every test uses its own GameState on a temporary save directory, its own
## seeded loot RNG and its own SceneRouter loading under a host node. Moving
## along the path teleports the player and calls each cluster's aggro check
## directly, so nothing depends on real time.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")

## Section 4.5, cluster -> {enemy id: count}.
const TABLE: Dictionary = {
	&"1": {&"walker": 3},
	&"2": {&"walker": 4, &"shielded": 1},
	&"3": {&"walker": 2, &"flyer": 3},
	&"4": {&"walker": 2, &"digger": 2},
	&"5": {&"walker": 5, &"shielded": 1},
	&"6": {&"walker": 2, &"flyer": 3, &"shielded": 1},
	&"7": {&"walker": 2, &"digger": 2, &"shielded": 1},
	&"8": {&"walker": 6, &"flyer": 2},
}
const IDS: Array[StringName] = [&"1", &"2", &"3", &"4", &"5", &"6", &"7", &"8"]
const PATH_STEP: float = 8.0

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D
var _loot: LootTuning


func before_test() -> void:
	_dir = create_temp_dir("field_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	var rng := RandomNumberGenerator.new()
	rng.seed = 606
	_gs.set_rng(rng)
	add_child(_gs)
	_host = auto_free(Node2D.new())
	add_child(_host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, _host)
	add_child(_router)
	_loot = (load("res://src/data/loot_tuning.tres") as LootTuning).duplicate()
	_loot.material_chance = 0.0


func after_test() -> void:
	SaveStoreTestHelper.remove_tree(_dir)


# --- helpers ---

## New Game, then into the Test Field at its Campfire.
func _field(players: int = 1) -> Region:
	_gs.player_count = players
	_gs.new_game()
	_router.start_game()
	_enter(&"field_fire")
	return _region()


## Pickups wait for a step that never comes, so kills never flash the wallet,
## and kills drop no random Gear Scrap (a rest or exit would sweep it into
## the wallet), so the wallet holds only the base material.
func _quiet_loot() -> void:
	var director: LootDirector = _region().loot_director()
	director.auto_step = false
	director.loot = _loot


## Into the Test Field at [param spawn_id], with quiet loot.
func _enter(spawn_id: StringName) -> void:
	_router.go_to(WorldMap.TEST_FIELD, spawn_id)
	_quiet_loot()


func _region() -> Region:
	return _router.current_region()


func _p(index: int = 1) -> Player:
	return _region().player(index)


func _state() -> RegionState:
	return _gs.region(WorldMap.TEST_FIELD)


func _cluster(id: StringName) -> EncounterCluster:
	return _region().cluster(id)


func _kill(enemy: Enemy) -> void:
	enemy.health.damage(enemy.health.current)
	enemy.call(&"_die")


## Kills every living member of the cluster, as [param by] if given.
func _clear(id: StringName, by: Player = null) -> void:
	for e: Enemy in _cluster(id).living_members():
		if by != null:
			e.last_hit_source = by
		_kill(e)


func _brass() -> int:
	return _gs.wallet().material(Wallet.BRASS_SCRAP)


func _rest_in_field() -> void:
	_region().rest_at(_region().campfire(&"field"))


func _main_path() -> PackedVector2Array:
	return (_region().get_node(^"MainPath") as Line2D).points


func _ids_of(clusters: Array[EncounterCluster]) -> Array:
	var out: Array = []
	for c: EncounterCluster in clusters:
		out.append(c.cluster_id())
	return out


func _awake_uncleared() -> Array[EncounterCluster]:
	var out: Array[EncounterCluster] = []
	for c: EncounterCluster in _region().clusters():
		if c.is_aggroed() and not c.is_cleared():
			out.append(c)
	return out


# --- composition and layout ---

func test_the_field_has_clusters_1_to_8_left_to_right() -> void:
	_field()
	var clusters: Array[EncounterCluster] = _region().clusters()
	assert_array(_ids_of(clusters)).is_equal(IDS)
	for i: int in range(1, clusters.size()):
		assert_float(clusters[i].global_position.x) \
				.is_greater(clusters[i - 1].global_position.x)
	for c: EncounterCluster in clusters:
		assert_str(String(c.cluster_name)).is_equal(String(c.name))


func test_each_cluster_matches_the_table() -> void:
	_field()
	for id: StringName in IDS:
		var counts: Dictionary = {}
		for e: Enemy in _cluster(id).living_members():
			counts[e.enemy_id] = int(counts.get(e.enemy_id, 0)) + 1
		assert_dict(counts).override_failure_message("cluster %s: %s" % [id, counts]) \
				.is_equal(TABLE[id])


func test_42_counted_enemies_and_at_most_one_shielded_each() -> void:
	_field()
	var total: int = 0
	for c: EncounterCluster in _region().clusters():
		var shielded: int = 0
		for e: Enemy in c.living_members():
			total += 1
			assert_bool(e.counts_for_loot).is_true()
			assert_bool(e.dormant).is_true()
			if e.enemy_id == &"shielded":
				shielded += 1
		assert_int(shielded).is_less_equal(1)
	assert_int(total).is_equal(42)


func test_every_member_is_400_px_from_every_member_of_another_cluster() -> void:
	_field()
	var clusters: Array[EncounterCluster] = _region().clusters()
	var closest: float = INF
	for i: int in clusters.size():
		for j: int in range(i + 1, clusters.size()):
			for a: Vector2 in clusters[i].living_positions():
				for b: Vector2 in clusters[j].living_positions():
					closest = minf(closest, a.distance_to(b))
	assert_float(closest).is_greater_equal(400.0)


func test_every_member_is_inside_the_walls() -> void:
	_field()
	var size: Vector2 = _region().world_size()
	var wall: float = float(Region.TILE)
	for c: EncounterCluster in _region().clusters():
		for p: Vector2 in c.living_positions():
			assert_bool(p.x > wall and p.y > wall and p.x < size.x - wall and p.y < size.y - wall) \
					.override_failure_message("%s outside the walls" % p).is_true()


func test_entries_and_campfire_are_out_of_aggro_range() -> void:
	_field()
	var radius: float = Tuning.globals.cluster_aggro_radius
	var spots: Array[Vector2] = [
		_region().spawn_marker(&"west_entry").global_position,
		_region().spawn_marker(&"field_fire").global_position,
		_region().campfire(&"field").global_position,
	]
	for spot: Vector2 in spots:
		for c: EncounterCluster in _region().clusters():
			assert_float(c.distance_to_nearest_member(spot)).is_greater(radius)


func test_the_middle_lane_is_out_of_aggro_range_end_to_end() -> void:
	_field()
	var radius: float = Tuning.globals.cluster_aggro_radius
	var y: float = _region().world_size().y / 2.0
	var x: float = float(Region.TILE)
	while x < _region().world_size().x - Region.TILE:
		for c: EncounterCluster in _region().clusters():
			assert_float(c.distance_to_nearest_member(Vector2(x, y))).is_greater(radius)
		x += PATH_STEP


func test_shielded_enemies_face_the_middle_lane() -> void:
	_field()
	var mid: float = _region().world_size().y / 2.0
	for c: EncounterCluster in _region().clusters():
		for e: Enemy in c.living_members():
			if e.enemy_id != &"shielded":
				continue
			var toward: float = signf(mid - e.global_position.y)
			assert_float(signf(e.shield.facing.y)).is_equal(toward)


# --- the main path ---

func test_walking_the_main_path_wakes_clusters_one_at_a_time_in_order() -> void:
	_field()
	var p: Player = _p()
	var path: PackedVector2Array = _main_path()
	assert_vector(path[0]).is_equal(p.global_position)
	var woken: Array = []
	for i: int in range(1, path.size()):
		var from: Vector2 = path[i - 1]
		var to: Vector2 = path[i]
		var steps: int = ceili(from.distance_to(to) / PATH_STEP)
		for s: int in range(1, steps + 1):
			p.global_position = from.lerp(to, float(s) / steps)
			for c: EncounterCluster in _region().clusters():
				c.step()
			var awake: Array[EncounterCluster] = _awake_uncleared()
			assert_int(awake.size()).override_failure_message(
					"two clusters awake at %s: %s" % [p.global_position, _ids_of(awake)]) \
					.is_less_equal(1)
			if awake.size() == 1:
				var id: StringName = awake[0].cluster_id()
				woken.append(id)
				# Fight it out where it woke, then walk on.
				_clear(id)
	assert_array(woken).is_equal(IDS)
	for c: EncounterCluster in _region().clusters():
		assert_bool(c.is_cleared()).is_true()
	assert_int(_state().kill_count).is_equal(42)
	assert_int(_brass()).is_equal(8)


func test_the_main_path_starts_at_the_field_campfire_and_stays_inside_the_walls() -> void:
	_field()
	var path: PackedVector2Array = _main_path()
	assert_vector(path[0]).is_equal(_region().spawn_marker(&"field_fire").global_position)
	var size: Vector2 = _region().world_size()
	for q: Vector2 in path:
		assert_bool(q.x > Region.TILE and q.y > Region.TILE \
				and q.x < size.x - Region.TILE and q.y < size.y - Region.TILE).is_true()


# --- first-clear base material ---

func test_kills_in_a_cluster_count_and_drop() -> void:
	_field()
	_clear(&"1")
	assert_int(_state().kill_count).is_equal(3)
	assert_int(_region().loot_director().pickups().size()).is_greater_equal(3)


func test_first_clear_pays_one_brass_scrap_and_saves_it() -> void:
	_field()
	_clear(&"1")
	assert_int(_brass()).is_equal(1)
	assert_array(_state().clusters_first_cleared).contains_exactly([&"1"])
	var disk: SaveData = SaveStore.new(_dir).read().data
	assert_int(disk.wallet.material(Wallet.BRASS_SCRAP)).is_equal(1)
	assert_array(disk.region(WorldMap.TEST_FIELD).clusters_first_cleared).contains_exactly([&"1"])


func test_a_partly_fought_cluster_pays_nothing() -> void:
	_field()
	var members: Array[Enemy] = _cluster(&"2").living_members()
	for i: int in members.size() - 1:
		_kill(members[i])
	assert_int(_brass()).is_equal(0)
	assert_bool(_cluster(&"2").is_cleared()).is_false()
	_kill(members[-1])
	assert_int(_brass()).is_equal(1)


func test_each_cluster_pays_its_own_scrap() -> void:
	_field()
	_clear(&"1")
	_clear(&"3")
	_clear(&"8")
	assert_int(_brass()).is_equal(3)
	assert_array(_state().clusters_first_cleared).contains_exactly([&"1", &"3", &"8"])


func test_a_cluster_cleared_again_after_a_rest_pays_nothing_more() -> void:
	_field()
	_clear(&"1")
	_rest_in_field()
	assert_int(_cluster(&"1").living_members().size()).is_equal(3)
	_clear(&"1")
	assert_int(_brass()).is_equal(1)
	assert_int(_state().kill_count).is_equal(6)


func test_a_cluster_cleared_again_after_a_reload_pays_nothing_more() -> void:
	_field()
	_clear(&"1")
	_gs.continue_game()
	_router.start_game()
	_enter(&"field_fire")
	assert_int(_cluster(&"1").living_members().size()).is_equal(3)
	_clear(&"1")
	assert_int(_brass()).is_equal(1)


func test_new_game_pays_the_scrap_again() -> void:
	_field()
	_clear(&"1")
	_field()
	assert_int(_brass()).is_equal(0)
	_clear(&"1")
	assert_int(_brass()).is_equal(1)


func test_the_first_clear_flashes_the_wallet_of_the_player_who_finished_it() -> void:
	_field(2)
	var p1: Player = _p(1)
	var p2: Player = _p(2)
	_clear(&"1", p2)
	assert_bool(p2.wallet_flash.is_showing()).is_true()
	assert_bool(p1.wallet_flash.is_showing()).is_false()


func test_two_players_share_the_scrap() -> void:
	_field(2)
	_clear(&"1", _p(1))
	_clear(&"2", _p(2))
	assert_int(_brass()).is_equal(2)


# --- staying cleared until a rest ---

func test_a_cleared_cluster_stays_cleared_after_leaving_and_returning() -> void:
	_field()
	_clear(&"1")
	_router.go_to(WorldMap.CAMP, &"east_entry")
	_enter(&"west_entry")
	var c: EncounterCluster = _cluster(&"1")
	assert_bool(c.is_cleared()).is_true()
	assert_array(c.living_members()).is_empty()
	assert_int(_cluster(&"2").living_members().size()).is_equal(5)
	assert_bool(_cluster(&"2").is_cleared()).is_false()
	# Loading it cleared counts nothing and pays nothing.
	assert_int(_state().kill_count).is_equal(3)
	assert_int(_brass()).is_equal(1)


func test_a_quietly_cleared_cluster_never_aggros() -> void:
	_field()
	_clear(&"1")
	_router.go_to(WorldMap.CAMP, &"east_entry")
	_enter(&"field_fire")
	var c: EncounterCluster = _cluster(&"1")
	_p().global_position = c.global_position
	c.step()
	assert_bool(c.is_aggroed()).is_false()


func test_a_partly_fought_cluster_comes_back_whole_after_leaving() -> void:
	_field()
	_kill(_cluster(&"2").living_members()[0])
	_router.go_to(WorldMap.CAMP, &"east_entry")
	_enter(&"west_entry")
	assert_int(_cluster(&"2").living_members().size()).is_equal(5)
	assert_bool(_cluster(&"2").is_cleared()).is_false()


func test_a_rest_in_the_field_brings_cleared_clusters_back() -> void:
	_field()
	_clear(&"1")
	_router.go_to(WorldMap.CAMP, &"east_entry")
	_enter(&"field_fire")
	_rest_in_field()
	var c: EncounterCluster = _cluster(&"1")
	assert_bool(c.is_cleared()).is_false()
	assert_int(c.living_members().size()).is_equal(3)
	for e: Enemy in c.living_members():
		assert_bool(e.dormant).is_true()
	assert_bool(_gs.is_cluster_cleared(WorldMap.TEST_FIELD, &"1")).is_false()
	# Leaving and coming back after the rest keeps them back.
	_router.go_to(WorldMap.CAMP, &"east_entry")
	_enter(&"west_entry")
	assert_int(_cluster(&"1").living_members().size()).is_equal(3)


func test_a_cluster_brought_back_by_a_rest_can_be_cleared_and_kept_again() -> void:
	_field()
	_clear(&"1")
	_rest_in_field()
	_clear(&"1")
	assert_bool(_gs.is_cluster_cleared(WorldMap.TEST_FIELD, &"1")).is_true()
	_router.go_to(WorldMap.CAMP, &"east_entry")
	_enter(&"west_entry")
	assert_bool(_cluster(&"1").is_cleared()).is_true()


func test_a_reload_brings_every_cluster_back() -> void:
	_field()
	_clear(&"1")
	_clear(&"2")
	_gs.continue_game()
	_router.start_game()
	_enter(&"field_fire")
	for id: StringName in IDS:
		assert_bool(_cluster(id).is_cleared()).is_false()
	assert_int(_cluster(&"1").living_members().size()).is_equal(3)
	assert_int(_cluster(&"2").living_members().size()).is_equal(5)


## Rule change (user, 26 Dec 2026): a rest in camp counts for every region, so
## it brings the field's cleared clusters back.
func test_resting_at_camp_brings_field_clusters_back() -> void:
	_field()
	_clear(&"1")
	_router.travel_to_campfire(&"camp")
	_region().rest_at(_region().campfire(&"camp"))
	_enter(&"west_entry")
	assert_bool(_cluster(&"1").is_cleared()).is_false()
	assert_int(_cluster(&"1").living_members().size()).is_equal(3)


func test_a_wipe_in_the_field_after_resting_there_brings_clusters_back() -> void:
	_field()
	_rest_in_field()
	_clear(&"1")
	_router.respawn_after_wipe()
	assert_str(String(_router.current_scene_id)).is_equal("test_field")
	assert_int(_cluster(&"1").living_members().size()).is_equal(3)
	assert_int(_brass()).is_equal(1)
