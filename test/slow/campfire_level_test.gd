extends GdUnitTestSuite
## Slice 4.5 chunk 3 (plan section 4.4): the shared Campfire level. Level 2,
## Banked Embers: a discovered Campfire heals the party of whoever stands
## near it by 25% of max HP in all, once until the next rest, without being a
## rest. Level 3, Something Warm: a rest fills an empty tonic belt with one.
## The flame grows per level. The pure rules are in camp_economy_rules_test.
##
## Most tests call [method Campfire.warm] with their own delta, with the
## region's processing off; the last ones run real physics frames.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const FIELD: StringName = &"field"

var _dir: String
var _gs: Node
var _router: Node


func before_test() -> void:
	Tuning.load_all()
	_dir = create_temp_dir("fire_level_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	var host: Node2D = auto_free(Node2D.new())
	add_child(host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, host)
	add_child(_router)


func after_test() -> void:
	Tuning.load_all()
	SaveStoreTestHelper.remove_tree(_dir)


# --- helpers ---

## The Test Field, its Campfire discovered, at [param level], with every
## player at the fire and nothing processing by itself.
func _field(level: int, players: int = 1) -> Region:
	_gs.player_count = players
	_gs.new_game()
	_gs.data.campfire_level = level
	_router.start_game()
	var r: Region = _router.go_to(WorldMap.TEST_FIELD, &"field_fire") as Region
	r.process_mode = Node.PROCESS_MODE_DISABLED
	_gs.discover_campfire(FIELD)
	for p: Player in r.players():
		p.global_position = r.campfire(FIELD).global_position
	return r


func _region() -> Region:
	return _router.current_region()


func _fire() -> Campfire:
	return _region().campfire(FIELD)


func _hp(player: int, slot: int) -> Health:
	return _region().player(player).party.slots[slot].health


## Leaves every hero of every party at [param fraction] of max HP.
func _hurt(fraction: float = 0.4) -> void:
	for p: Player in _region().players():
		for s: HeroSlot in p.party.slots:
			s.health.current = s.health.max_hp * fraction


func _warm(seconds: float) -> void:
	for i: int in roundi(seconds * 20.0):
		_fire().warm(0.05)


func _assert_fraction(player: int, slot: int, fraction: float) -> void:
	assert_float(_hp(player, slot).fraction()).is_equal_approx(fraction, 0.001)


# --- Banked Embers ---

func test_level_1_heals_nothing() -> void:
	_field(1)
	_hurt()
	_warm(10.0)
	_assert_fraction(1, 0, 0.4)


func test_both_heroes_heal_a_quarter_over_five_seconds_and_no_more() -> void:
	_field(2)
	_hurt()
	_warm(2.5)
	_assert_fraction(1, 0, 0.525)
	_assert_fraction(1, 1, 0.525)
	_warm(2.5)
	_assert_fraction(1, 0, 0.65)
	_warm(20.0)
	_assert_fraction(1, 0, 0.65)
	_assert_fraction(1, 1, 0.65)


func test_stepping_out_and_in_again_gives_only_what_is_left() -> void:
	var r: Region = _field(2)
	_hurt()
	_warm(2.0)
	r.player(1).global_position += Vector2(500, 0)
	_warm(5.0)
	_assert_fraction(1, 0, 0.5)
	r.player(1).global_position = _fire().global_position
	_warm(20.0)
	_assert_fraction(1, 0, 0.65)


func test_the_radius_is_exact() -> void:
	var r: Region = _field(2)
	_hurt()
	r.player(1).global_position = _fire().global_position + Vector2(120.5, 0)
	_warm(1.0)
	_assert_fraction(1, 0, 0.4)
	r.player(1).global_position = _fire().global_position + Vector2(119.5, 0)
	_warm(1.0)
	_assert_fraction(1, 0, 0.45)


func test_a_full_party_uses_nothing_up() -> void:
	_field(2)
	_warm(10.0)
	_hurt()
	_warm(10.0)
	_assert_fraction(1, 0, 0.65)


func test_only_the_party_near_the_fire_heals_and_each_has_its_own_share() -> void:
	var r: Region = _field(2, 2)
	_hurt()
	r.player(2).global_position += Vector2(500, 0)
	_warm(10.0)
	_assert_fraction(1, 0, 0.65)
	_assert_fraction(2, 0, 0.4)
	_assert_fraction(2, 1, 0.4)
	r.player(2).global_position = _fire().global_position
	_warm(10.0)
	_assert_fraction(1, 0, 0.65)
	_assert_fraction(2, 0, 0.65)


func test_a_benched_hero_stays_as_hurt_as_it_was() -> void:
	var r: Region = _field(2)
	var p: Player = r.player(1)
	var bench: HeroSlot = p.slot_for(&"vampire")
	bench.health.current = 10.0
	_warm(10.0)
	assert_float(bench.health.current).is_equal(10.0)


func test_a_downed_hero_is_not_revived() -> void:
	_field(2)
	_hurt()
	_hp(1, 1).current = 0.0
	_warm(10.0)
	assert_float(_hp(1, 1).current).is_equal(0.0)
	_assert_fraction(1, 0, 0.65)


func test_an_undiscovered_campfire_does_nothing() -> void:
	_field(2)
	_gs.data.campfires_discovered.erase(FIELD)
	_hurt()
	_warm(10.0)
	_assert_fraction(1, 0, 0.4)


func test_every_rest_lights_the_embers_again() -> void:
	_field(2)
	_hurt()
	_warm(10.0)
	_fire().rest(_region().player(1))
	_hurt()
	_warm(10.0)
	_assert_fraction(1, 0, 0.65)
	_gs.rest_at(&"camp", &"camp")  # a rest elsewhere counts too
	_hurt()
	_warm(10.0)
	_assert_fraction(1, 0, 0.65)


func test_leaving_the_region_does_not_light_them_again_and_each_fire_has_its_own() -> void:
	_field(2)
	_hurt()
	_warm(10.0)
	var camp: Region = _router.go_to(WorldMap.CAMP, &"camp_fire") as Region
	camp.process_mode = Node.PROCESS_MODE_DISABLED
	_hurt()
	camp.player(1).global_position = camp.campfire(&"camp").global_position
	for i: int in 200:
		camp.campfire(&"camp").warm(0.05)
	_assert_fraction(1, 0, 0.65)
	var r: Region = _router.go_to(WorldMap.TEST_FIELD, &"field_fire") as Region
	r.process_mode = Node.PROCESS_MODE_DISABLED
	r.player(1).global_position = _fire().global_position
	_hurt()
	_warm(10.0)
	_assert_fraction(1, 0, 0.4)


func test_a_new_game_lights_the_embers_again() -> void:
	_field(2)
	_hurt()
	_warm(10.0)
	_field(2)
	_hurt()
	_warm(10.0)
	_assert_fraction(1, 0, 0.65)


func test_the_embers_are_no_rest() -> void:
	var r: Region = _field(2)
	_gs.data.respawn_campfire = &"camp"
	var cluster: EncounterCluster = r.cluster(&"1")
	cluster.clear_quietly()
	_gs.clear_cluster(WorldMap.TEST_FIELD, &"1")
	_gs.challenges_failed.append(&"kept")
	r.player(1).party.active_slot().skill_cd.start()
	var before: Dictionary = SaveCodec.to_dict(_gs.data)
	_hurt()
	_warm(10.0)
	_assert_fraction(1, 0, 0.65)
	assert_array(cluster.living_members()).is_empty()
	assert_bool(_gs.is_cluster_cleared(WorldMap.TEST_FIELD, &"1")).is_true()
	assert_array(_gs.challenges_failed).has_size(1)
	assert_bool(r.player(1).party.active_slot().skill_cd.is_ready()).is_false()
	assert_dict(SaveCodec.to_dict(_gs.data)).is_equal(before)


func test_the_live_tuning_counts() -> void:
	_field(2)
	Tuning.economy.embers_heal = 0.5
	Tuning.economy.embers_time = 1.0
	_hurt()
	_warm(1.0)
	_assert_fraction(1, 0, 0.9)


# --- Something Warm ---

@warning_ignore("unused_parameter")
func test_a_rest_gives_one_tonic_only_at_level_3_and_only_to_an_empty_belt(
		level: int, carried: int, after: int, test_parameters := [
			[1, 0, 0], [2, 0, 0], [3, 0, 1], [3, 1, 1], [3, 2, 2]]) -> void:
	_field(level)
	_gs.data.tonics = carried
	_fire().rest(_region().player(1))
	assert_int(_gs.data.tonics).is_equal(after)
	assert_int(SaveStore.new(_dir).read().data.tonics).is_equal(after)


func test_the_embers_alone_give_no_tonic() -> void:
	_field(3)
	_hurt()
	_warm(10.0)
	assert_int(_gs.data.tonics).is_equal(0)


# --- the flame, and real frames ---

func test_the_flame_grows_with_each_level() -> void:
	_field(1)
	var last: float = 0.0
	for level: int in [1, 2, 3]:
		_gs.data.campfire_level = level
		assert_float(_fire().flame_scale()).is_greater(last)
		last = _fire().flame_scale()


func test_the_f1_level_warms_a_hurt_party_in_real_frames() -> void:
	var r: Region = _field(1)
	r.process_mode = Node.PROCESS_MODE_INHERIT
	_hurt()
	for i: int in 30:
		await get_tree().physics_frame
	_assert_fraction(1, 0, 0.4)
	_gs.raise_campfire()
	for i: int in 30:
		await get_tree().physics_frame
	assert_float(_hp(1, 0).fraction()).is_between(0.415, 0.435)
	# The flame was drawn again at the new level.
	await get_tree().process_frame
	assert_int(_fire()._drawn_level).is_equal(2)


func test_the_stub_campfire_stays_as_it_was() -> void:
	var fire: Campfire = auto_free(
		(load("res://scenes/campfire.tscn") as PackedScene).instantiate())
	add_child(fire)
	fire.warm(1.0)
	assert_int(fire.level()).is_equal(1)
	assert_float(fire.flame_scale()).is_equal(1.0)
