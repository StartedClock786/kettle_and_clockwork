extends GdUnitTestSuite
## Slice 2 chunk 4 (plan section 4.3): the pure pickup rules (hop, magnet,
## collecting, despawn timers, Health heal) and their tuning defaults.

const K := PickupRules.Kind

var _r: PickupRules


func before_test() -> void:
	_r = PickupRules.new()


func _v(points: Array) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for p: Vector2 in points:
		out.append(p)
	return out


func _b(flags: Array) -> Array[bool]:
	var out: Array[bool] = []
	for f: bool in flags:
		out.append(f)
	return out


# --- defaults ---

func test_defaults_match_the_plan() -> void:
	assert_float(_r.magnet_radius).is_equal(72.0)
	assert_float(_r.magnet_speed).is_equal(360.0)
	assert_float(_r.collect_radius).is_equal(16.0)
	assert_float(_r.health_heal_percent).is_equal(0.15)
	assert_float(_r.health_lifetime).is_equal(15.0)
	assert_float(_r.health_blink).is_equal(3.0)
	assert_float(_r.poop_lifetime).is_equal(4.0)
	assert_float(_r.hop_time).is_equal(0.2)
	assert_float(_r.hop_distance).is_equal(24.0)


func test_loot_tuning_resource_feeds_the_rules() -> void:
	var tuning: LootTuning = (load("res://src/data/loot_tuning.tres") as LootTuning).duplicate()
	var r: PickupRules = tuning.apply_pickups_to()
	assert_float(r.magnet_radius).is_equal(72.0)
	assert_float(r.magnet_speed).is_equal(360.0)
	assert_float(r.collect_radius).is_equal(16.0)
	assert_float(r.health_heal_percent).is_equal(0.15)
	assert_float(r.health_lifetime).is_equal(15.0)
	assert_float(r.health_blink).is_equal(3.0)
	assert_float(r.poop_lifetime).is_equal(4.0)
	assert_float(r.hop_time).is_equal(0.2)
	assert_float(r.hop_distance).is_equal(24.0)
	tuning.magnet_radius = 100.0
	tuning.health_heal_percent = 0.5
	tuning.apply_pickups_to(r)
	assert_float(r.magnet_radius).is_equal(100.0)
	assert_float(r.health_heal_percent).is_equal(0.5)


# --- kinds and timers ---

func test_only_shards_cores_scrap_and_coins_are_valuable() -> void:
	assert_bool(PickupRules.is_valuable(K.SHARD)).is_true()
	assert_bool(PickupRules.is_valuable(K.CORE)).is_true()
	assert_bool(PickupRules.is_valuable(K.BRASS_SCRAP)).is_true()
	assert_bool(PickupRules.is_valuable(K.COIN)).is_true()
	assert_bool(PickupRules.is_valuable(K.HEALTH)).is_false()
	assert_bool(PickupRules.is_valuable(K.POOP)).is_false()


func test_shards_cores_scrap_and_coins_never_expire() -> void:
	for kind: PickupRules.Kind in [K.SHARD, K.CORE, K.BRASS_SCRAP, K.COIN]:
		assert_float(_r.lifetime(kind)).is_equal(INF)
		assert_bool(_r.is_expired(kind, 1.0e9)).is_false()


func test_health_expires_at_15_seconds() -> void:
	assert_bool(_r.is_expired(K.HEALTH, 14.99)).is_false()
	assert_bool(_r.is_expired(K.HEALTH, 15.0)).is_true()


func test_poop_expires_at_4_seconds() -> void:
	assert_bool(_r.is_expired(K.POOP, 3.99)).is_false()
	assert_bool(_r.is_expired(K.POOP, 4.0)).is_true()


func test_health_blinks_only_in_its_last_3_seconds() -> void:
	assert_bool(_r.is_blinking(K.HEALTH, 11.99)).is_false()
	assert_bool(_r.is_blinking(K.HEALTH, 12.0)).is_true()
	assert_bool(_r.is_blinking(K.HEALTH, 14.9)).is_true()
	assert_bool(_r.is_blinking(K.HEALTH, 15.0)).is_false()
	assert_bool(_r.is_blinking(K.POOP, 3.5)).is_false()
	assert_bool(_r.is_blinking(K.SHARD, 100.0)).is_false()


func test_blinking_alternates_visibility() -> void:
	assert_bool(_r.blink_visible(K.HEALTH, 5.0)).is_true()
	assert_bool(_r.blink_visible(K.HEALTH, 12.05)).is_true()
	assert_bool(_r.blink_visible(K.HEALTH, 12.15)).is_false()
	assert_bool(_r.blink_visible(K.HEALTH, 12.25)).is_true()


# --- hop ---

func test_hop_goes_from_origin_to_landing_in_0_2_seconds() -> void:
	var origin := Vector2(100, 50)
	var landing := Vector2(20, 0)
	assert_vector(_r.hop_position(origin, landing, 0.0)).is_equal(origin)
	assert_vector(_r.hop_position(origin, landing, 0.1)).is_equal_approx(Vector2(110, 50), Vector2(1e-4, 1e-4))
	assert_vector(_r.hop_position(origin, landing, 0.2)).is_equal(Vector2(120, 50))
	assert_vector(_r.hop_position(origin, landing, 5.0)).is_equal(Vector2(120, 50))
	assert_bool(_r.is_hopping(0.19)).is_true()
	assert_bool(_r.is_hopping(0.2)).is_false()


func test_hop_lands_at_most_24_px_away() -> void:
	var at: Vector2 = _r.hop_position(Vector2.ZERO, Vector2(100, 0), 1.0)
	assert_float(at.length()).is_equal_approx(24.0, 1e-4)


func test_hop_lift_is_an_arc_back_to_the_ground() -> void:
	assert_float(_r.hop_lift(0.0)).is_equal(0.0)
	assert_float(_r.hop_lift(0.1)).is_equal_approx(_r.hop_height, 1e-4)
	assert_float(_r.hop_lift(0.05)).is_between(0.1, _r.hop_height - 0.1)
	assert_float(_r.hop_lift(0.2)).is_equal(0.0)


# --- magnet and collecting ---

func test_nearest_within_picks_the_nearest_eligible_player_in_range() -> void:
	var players: Array[Vector2] = _v([Vector2(60, 0), Vector2(-30, 0)])
	assert_int(PickupRules.nearest_within(Vector2.ZERO, players, _b([true, true]), 72.0)).is_equal(1)
	assert_int(PickupRules.nearest_within(Vector2.ZERO, players, _b([true, false]), 72.0)).is_equal(0)
	assert_int(PickupRules.nearest_within(Vector2.ZERO, players, _b([false, false]), 72.0)).is_equal(-1)


func test_nearest_within_includes_the_radius_and_excludes_beyond() -> void:
	var players: Array[Vector2] = _v([Vector2(72, 0)])
	assert_int(PickupRules.nearest_within(Vector2.ZERO, players, _b([true]), 72.0)).is_equal(0)
	players = _v([Vector2(72.01, 0)])
	assert_int(PickupRules.nearest_within(Vector2.ZERO, players, _b([true]), 72.0)).is_equal(-1)


func test_nearest_within_ties_go_to_the_lower_index() -> void:
	var players: Array[Vector2] = _v([Vector2(40, 0), Vector2(-40, 0)])
	assert_int(PickupRules.nearest_within(Vector2.ZERO, players, _b([true, true]), 72.0)).is_equal(0)


func test_poop_is_never_magnetised_but_can_be_walked_onto() -> void:
	var players: Array[Vector2] = _v([Vector2(10, 0)])
	assert_int(_r.magnet_target(K.POOP, Vector2.ZERO, players, _b([true]))).is_equal(-1)
	assert_int(_r.collector(Vector2.ZERO, players, _b([true]))).is_equal(0)
	assert_int(_r.magnet_target(K.SHARD, Vector2.ZERO, players, _b([true]))).is_equal(0)


func test_collect_radius_is_16_px() -> void:
	assert_int(_r.collector(Vector2.ZERO, _v([Vector2(16, 0)]), _b([true]))).is_equal(0)
	assert_int(_r.collector(Vector2.ZERO, _v([Vector2(16.5, 0)]), _b([true]))).is_equal(-1)


func test_pull_moves_at_360_px_per_second_without_overshooting() -> void:
	assert_vector(_r.pull(Vector2.ZERO, Vector2(100, 0), 0.1)).is_equal_approx(Vector2(36, 0), Vector2(1e-4, 1e-4))
	assert_vector(_r.pull(Vector2.ZERO, Vector2(10, 0), 0.1)).is_equal(Vector2(10, 0))


# --- Health ---

func test_health_heals_15_percent_of_max() -> void:
	assert_float(_r.heal_amount(200.0)).is_equal_approx(30.0, 1e-6)
	assert_float(_r.heal_amount(100.0)).is_equal_approx(15.0, 1e-6)


func test_health_is_only_for_a_hurt_living_hero() -> void:
	assert_bool(PickupRules.can_take_health(50.0, 100.0)).is_true()
	assert_bool(PickupRules.can_take_health(100.0, 100.0)).is_false()
	assert_bool(PickupRules.can_take_health(0.0, 100.0)).is_false()
