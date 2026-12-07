extends GdUnitTestSuite
## Slice 2 chunk 4 (plan sections 4.2 and 4.3): the LootDirector turns
## counted kills into drops (kill count, luck-smoothed primary drop, Shard
## tally, Brass Scrap roll), pickups hop, are pulled in and collected,
## Health heals and despawns, poop despawns, Shards never do and are swept
## into the wallet on rest, wipe, region exit and quit, and the wallet
## flashes on the triggering rig only.
##
## Every test uses its own GameState on a temporary save directory, its own
## SceneRouter (loading under a host node), its own seeded loot RNG and its
## own copy of the loot tuning. Pickups do not step themselves: tests drive
## time through [method LootDirector.step].

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const WALKER: PackedScene = preload("res://scenes/walker.tscn")
const CLUSTER_SCRIPT: GDScript = preload("res://src/entities/encounter_cluster.gd")
const K := PickupRules.Kind
const TICK: float = 1.0 / 60.0

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D
var _loot: LootTuning


func before_test() -> void:
	_dir = create_temp_dir("loot_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	_gs.set_rng(rng)
	add_child(_gs)
	_host = auto_free(Node2D.new())
	add_child(_host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, _host)
	add_child(_router)
	_loot = (load("res://src/data/loot_tuning.tres") as LootTuning).duplicate()


func after_test() -> void:
	SaveStoreTestHelper.remove_tree(_dir)


# --- helpers ---

## New Game, then into the Test Field at its Campfire, with this test's
## loot tuning and pickups that wait for [method _advance].
func _field(players: int = 1) -> Region:
	_gs.player_count = players
	_gs.new_game()
	_router.start_game()
	_router.go_to(WorldMap.TEST_FIELD, &"field_fire")
	var director: LootDirector = _director()
	director.loot = _loot
	director.auto_step = false
	return _region()


func _region() -> Region:
	return _router.current_region()


func _director() -> LootDirector:
	return _region().loot_director()


func _state() -> RegionState:
	return _gs.region(WorldMap.TEST_FIELD)


func _p(index: int = 1) -> Player:
	return _region().player(index)


## A Walker added to the region at [param at] (awake, outside any cluster).
func _walker(at: Vector2, counts: bool = true) -> Enemy:
	var w: Enemy = WALKER.instantiate() as Enemy
	w.counts_for_loot = counts
	_region().add_child(w)
	w.global_position = at
	return w


func _kill(enemy: Enemy) -> void:
	enemy.health.damage(enemy.health.current)
	enemy.call(&"_die")


## Kills one fresh Walker at [param at]; returns the pickups it dropped.
func _kill_one(at: Vector2 = Vector2(1500, 640), counts: bool = true) -> Array[Pickup]:
	var before: Array[Pickup] = _director().pickups()
	_kill(_walker(at, counts))
	var out: Array[Pickup] = []
	for p: Pickup in _director().pickups():
		if not before.has(p):
			out.append(p)
	return out


func _kinds(pickups: Array[Pickup]) -> Array:
	var out: Array = []
	for p: Pickup in pickups:
		out.append(p.kind)
	return out


func _advance(seconds: float) -> void:
	var t: float = 0.0
	while t < seconds - 1e-9:
		_director().step(TICK)
		t += TICK


## Forces every primary drop to be a Shard (no smoothing, no material).
func _all_shards() -> void:
	_loot.luck_band = 0.0
	_loot.shard_chance_early = 1.0
	_loot.shard_chance_late = 1.0
	_loot.material_chance = 0.0


func _all_health() -> void:
	_loot.luck_band = 0.0
	_loot.shard_chance_early = 0.0
	_loot.shard_chance_late = 0.0
	_loot.material_chance = 0.0


## Puts a pickup of [param kind] on the ground at [param at], at the end
## of its hop (the next tick lands it; the magnet has not acted yet).
func _drop(kind: PickupRules.Kind, at: Vector2) -> Pickup:
	var p: Pickup = _director().spawn(kind, at)
	p.step(p.rules.hop_time - 0.001)
	return p


func _hurt(p: Player, amount: float) -> void:
	p.party.active_slot().health.damage(amount)


# --- the scene ---

func test_the_test_field_has_a_loot_director_and_camp_has_none() -> void:
	_field()
	assert_object(_director()).is_not_null()
	assert_str(String(_director().region_id)).is_equal("test_field")
	assert_object(_director().game_state).is_same(_gs)
	_router.go_to(WorldMap.CAMP, &"camp_fire")
	assert_object(_region().loot_director()).is_null()


# --- kill counting ---

func test_each_counted_kill_increments_the_kill_count_by_exactly_one() -> void:
	_field()
	for i: int in 5:
		_kill_one()
		assert_int(_state().kill_count).is_equal(i + 1)


func test_uncounted_kills_never_count_drop_or_change_the_tally() -> void:
	_field()
	_kill_one()
	var kills: int = _state().kill_count
	var tally: int = _state().shards_dropped
	var recorded: Array[int] = [0]
	_director().kill_recorded.connect(func(_k: int, _d: LootCurve.Drop, _m: bool) -> void:
		recorded[0] += 1)
	for i: int in 20:
		var dropped: Array[Pickup] = _kill_one(Vector2(1500, 640), false)
		assert_array(dropped).is_empty()
	assert_int(_state().kill_count).is_equal(kills)
	assert_int(_state().shards_dropped).is_equal(tally)
	assert_int(recorded[0]).is_equal(0)


func test_kill_recorded_reports_k_the_drop_and_the_material() -> void:
	_field()
	_all_shards()
	_loot.material_chance = 1.0
	var seen: Array = []
	_director().kill_recorded.connect(func(k: int, d: LootCurve.Drop, m: bool) -> void:
		seen.append([k, d, m]))
	_kill_one()
	_kill_one()
	assert_array(seen).is_equal([[1, LootCurve.Drop.SHARD, true], [2, LootCurve.Drop.SHARD, true]])


func test_each_death_drops_exactly_one_primary_and_at_most_one_material() -> void:
	_field()
	_loot.material_chance = 0.5  # plenty of both cases
	var primaries: Array = [K.SHARD, K.HEALTH, K.POOP]
	var with_material: int = 0
	for i: int in 120:
		var kinds: Array = _kinds(_kill_one())
		var primary_count: int = 0
		var material_count: int = 0
		for kind: PickupRules.Kind in kinds:
			if primaries.has(kind):
				primary_count += 1
			elif kind == K.BRASS_SCRAP:
				material_count += 1
		assert_int(primary_count).is_equal(1)
		assert_int(material_count).is_less_equal(1)
		assert_int(kinds.size()).is_equal(primary_count + material_count)
		with_material += material_count
		_director().sweep()
	assert_int(with_material).is_greater(0)


func test_every_shard_drop_adds_exactly_one_to_the_tally() -> void:
	_field()
	_loot.material_chance = 0.0
	for i: int in 100:
		var tally_before: int = _state().shards_dropped
		var kinds: Array = _kinds(_kill_one())
		var shards: int = kinds.count(K.SHARD)
		assert_int(_state().shards_dropped - tally_before).is_equal(shards)
		_director().sweep()


func test_drops_follow_luck_smoothing_from_the_saved_tally() -> void:
	_field()
	_loot.material_chance = 0.0
	# Far ahead of the expected total: smoothing forces Health, no roll.
	_state().shards_dropped = 20
	assert_array(_kinds(_kill_one())).is_equal([K.HEALTH])
	assert_int(_state().shards_dropped).is_equal(20)
	# Far behind: forced Shard.
	_state().kill_count = 30
	_state().shards_dropped = 0
	assert_array(_kinds(_kill_one())).is_equal([K.SHARD])
	assert_int(_state().shards_dropped).is_equal(1)


func test_loot_tuning_edits_apply_to_the_next_kill() -> void:
	_field()
	_all_shards()
	assert_array(_kinds(_kill_one())).is_equal([K.SHARD])
	_all_health()
	assert_array(_kinds(_kill_one())).is_equal([K.HEALTH])


func test_a_ten_kill_pass_is_reproducible_from_the_loot_seed() -> void:
	_field()
	# Entering the field draws once from the loot RNG (the Loot Runner's
	# spawn point, chunk 8), so both passes start from a fresh seed.
	var seeded := RandomNumberGenerator.new()
	seeded.seed = 4242
	_gs.set_rng(seeded)
	var first: Array = []
	for i: int in 10:
		first.append(_kinds(_kill_one()))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	_gs.set_rng(rng)
	_state().kill_count = 0
	_state().shards_dropped = 0
	var second: Array = []
	for i: int in 10:
		second.append(_kinds(_kill_one()))
	assert_array(second).is_equal(first)


# --- every drop kind ---

func test_a_forced_shard_drop_spawns_a_shard() -> void:
	_field()
	_all_shards()
	assert_array(_kinds(_kill_one())).is_equal([K.SHARD])


func test_a_forced_health_drop_spawns_health() -> void:
	_field()
	_all_health()
	assert_array(_kinds(_kill_one())).is_equal([K.HEALTH])


func test_a_forced_poop_after_the_cap_spawns_poop() -> void:
	_field()
	_loot.poop_chance_capped = 1.0
	_state().kill_count = 100
	assert_array(_kinds(_kill_one())).is_equal([K.POOP])


func test_a_forced_material_drop_spawns_brass_scrap_with_the_primary() -> void:
	_field()
	_all_shards()
	_loot.material_chance = 1.0
	var kinds: Array = _kinds(_kill_one())
	assert_array(kinds).contains_exactly_in_any_order([K.SHARD, K.BRASS_SCRAP])


func test_no_shard_or_material_after_the_cap() -> void:
	_field()
	_loot.material_chance = 1.0
	_loot.luck_band = 3.0
	_state().kill_count = 100
	_state().shards_dropped = 0  # far behind: smoothing must still not force a Shard
	for i: int in 30:
		var kinds: Array = _kinds(_kill_one())
		assert_bool(kinds.has(K.SHARD)).is_false()
		assert_bool(kinds.has(K.BRASS_SCRAP)).is_false()
		_director().sweep()
	assert_int(_state().shards_dropped).is_equal(0)


func test_a_spawned_core_goes_into_the_wallet() -> void:
	_field()
	var p: Player = _p()
	_drop(K.CORE, p.global_position + Vector2(40, 0))
	_advance(0.5)
	assert_int(_gs.wallet().cores).is_equal(1)
	assert_array(_director().pickups()).is_empty()


func test_drops_hop_out_and_land_within_24_px() -> void:
	_field()
	_all_shards()
	_loot.material_chance = 1.0
	var at := Vector2(1500, 640)
	var drops: Array[Pickup] = _kill_one(at)
	for d: Pickup in drops:
		assert_vector(d.global_position).is_equal(at)
	_advance(0.1)
	for d: Pickup in drops:
		assert_bool(d.global_position != at).is_true()
	_advance(0.2)
	for d: Pickup in drops:
		var off: float = d.global_position.distance_to(at)
		assert_float(off).is_between(1.0, 24.001)
	# The two drops of one kill land apart.
	assert_float(drops[0].global_position.distance_to(drops[1].global_position)).is_greater(20.0)


func test_drops_are_on_the_pickups_layer_masking_players() -> void:
	_field()
	_all_shards()
	var d: Pickup = _kill_one()[0]
	assert_int(d.collision_layer).is_equal(CollisionLayers.PICKUPS)
	assert_int(d.collision_mask).is_equal(CollisionLayers.PLAYERS)
	assert_bool(d.is_in_group(&"pickups")).is_true()


# --- magnet and collecting ---

func test_a_shard_flies_to_a_player_within_72_px_and_is_collected() -> void:
	_field()
	var p: Player = _p()
	var s: Pickup = _drop(K.SHARD, p.global_position + Vector2(70, 0))
	_director().step(TICK)
	assert_object(s.pulled_by).is_same(p)
	assert_float(s.global_position.distance_to(p.global_position)).is_less(70.0)
	_advance(0.3)
	assert_bool(s.done).is_true()
	assert_int(_gs.wallet().shards).is_equal(1)


func test_a_shard_beyond_72_px_stays_put() -> void:
	_field()
	var p: Player = _p()
	var at: Vector2 = p.global_position + Vector2(80, 0)
	var s: Pickup = _drop(K.SHARD, at)
	_advance(2.0)
	assert_bool(s.done).is_false()
	assert_vector(s.global_position).is_equal(at)
	assert_int(_gs.wallet().shards).is_equal(0)


func test_the_magnet_pulls_to_the_nearest_of_two_players() -> void:
	_field(2)
	var p1: Player = _p(1)
	var p2: Player = _p(2)
	p1.global_position = Vector2(1000, 640)
	p2.global_position = Vector2(1100, 640)
	var s: Pickup = _drop(K.SHARD, Vector2(1060, 640))  # 60 from p1, 40 from p2
	_director().step(TICK)
	assert_object(s.pulled_by).is_same(p2)
	var collected_by: Array = []
	_director().pickup_collected.connect(func(_pk: Pickup, who: Player) -> void:
		collected_by.append(who))
	_advance(0.3)
	assert_array(collected_by).is_equal([p2])


func test_either_player_fills_the_one_shared_wallet() -> void:
	_field(2)
	var p1: Player = _p(1)
	var p2: Player = _p(2)
	p2.global_position = p1.global_position + Vector2(0, 300)
	_drop(K.SHARD, p1.global_position + Vector2(20, 0))
	_drop(K.SHARD, p2.global_position + Vector2(20, 0))
	_advance(0.3)
	assert_int(_gs.wallet().shards).is_equal(2)


func test_poop_is_not_pulled_but_walking_onto_it_squishes_it() -> void:
	_field()
	var p: Player = _p()
	var poop: Pickup = _drop(K.POOP, p.global_position + Vector2(40, 0))
	_advance(1.0)
	assert_bool(poop.done).is_false()
	assert_vector(poop.global_position).is_equal(p.global_position + Vector2(40, 0))
	p.global_position = poop.global_position + Vector2(5, 0)
	_director().step(TICK)
	assert_bool(poop.done).is_true()
	assert_int(_gs.wallet().shards).is_equal(0)


func test_nothing_is_pulled_while_it_is_still_hopping() -> void:
	_field()
	var p: Player = _p()
	var s: Pickup = _director().spawn(K.SHARD, p.global_position + Vector2(30, 0), Vector2(10, 0))
	_director().step(0.1)
	assert_object(s.pulled_by).is_null()
	assert_bool(s.done).is_false()


# --- Health ---

func test_health_heals_15_percent_of_the_active_heros_max_hp() -> void:
	_field()
	var p: Player = _p()
	var hp: Health = p.party.active_slot().health
	_hurt(p, 50.0)
	var before: float = hp.current
	_drop(K.HEALTH, p.global_position + Vector2(30, 0))
	_advance(0.3)
	assert_float(hp.current - before).is_equal_approx(hp.max_hp * 0.15, 1e-4)
	assert_array(_director().pickups()).is_empty()


func test_health_heals_the_gunslinger_when_it_is_active() -> void:
	_field()
	var p: Player = _p()
	p.party.request_swap()
	assert_str(String(p.active_hero_id())).is_equal("gunslinger")
	var hp: Health = p.party.active_slot().health
	var other: Health = p.party.stowed_slot().health
	_hurt(p, 40.0)
	other.damage(40.0)
	var before: float = hp.current
	var other_before: float = other.current
	_drop(K.HEALTH, p.global_position + Vector2(30, 0))
	_advance(0.3)
	assert_float(hp.current - before).is_equal_approx(hp.max_hp * 0.15, 1e-4)
	assert_float(other.current).is_equal(other_before)


func test_health_never_overheals() -> void:
	_field()
	var p: Player = _p()
	var hp: Health = p.party.active_slot().health
	_hurt(p, 2.0)
	_drop(K.HEALTH, p.global_position + Vector2(30, 0))
	_advance(0.3)
	assert_float(hp.current).is_equal(hp.max_hp)


func test_health_is_not_magnetised_or_taken_at_full_hp() -> void:
	_field()
	var p: Player = _p()
	var at: Vector2 = p.global_position + Vector2(30, 0)
	var h: Pickup = _drop(K.HEALTH, at)
	_advance(1.0)
	assert_object(h.pulled_by).is_null()
	assert_vector(h.global_position).is_equal(at)
	# Standing right on it at full HP leaves it on the ground for later.
	p.global_position = at
	_advance(0.5)
	assert_bool(h.done).is_false()
	# Hurt, the same player now takes it.
	_hurt(p, 30.0)
	_advance(0.1)
	assert_bool(h.done).is_true()


func test_health_goes_to_the_hurt_player_not_the_nearer_full_one() -> void:
	_field(2)
	var p1: Player = _p(1)
	var p2: Player = _p(2)
	p1.global_position = Vector2(1000, 640)
	p2.global_position = Vector2(1100, 640)
	_hurt(p1, 30.0)
	var h: Pickup = _drop(K.HEALTH, Vector2(1060, 640))  # nearer p2, who is at full HP
	_director().step(TICK)
	assert_object(h.pulled_by).is_same(p1)


func test_health_despawns_at_15_seconds_and_blinks_before() -> void:
	_field()
	var h: Pickup = _director().spawn(K.HEALTH, Vector2(1500, 640))
	var gone: Array[int] = [0]
	h.expired.connect(func(_p: Pickup) -> void: gone[0] += 1)
	h.step(11.9)
	assert_bool(h.rules.is_blinking(h.kind, h.age)).is_false()
	h.step(0.2)
	assert_bool(h.rules.is_blinking(h.kind, h.age)).is_true()
	h.step(2.89)  # 14.99 s
	assert_bool(h.done).is_false()
	h.step(0.01)
	assert_bool(h.done).is_true()
	assert_int(gone[0]).is_equal(1)
	assert_array(_director().pickups()).is_empty()


func test_poop_despawns_at_4_seconds() -> void:
	_field()
	var poop: Pickup = _director().spawn(K.POOP, Vector2(1500, 640))
	poop.step(3.9)
	assert_bool(poop.done).is_false()
	poop.step(0.1)
	assert_bool(poop.done).is_true()


func test_shards_cores_and_scrap_never_despawn() -> void:
	_field()
	var drops: Array[Pickup] = [
		_drop(K.SHARD, Vector2(1500, 640)),
		_drop(K.CORE, Vector2(1600, 640)),
		_drop(K.BRASS_SCRAP, Vector2(1700, 640)),
	]
	for d: Pickup in drops:
		d.step(10000.0)
	assert_int(_director().pickups().size()).is_equal(3)


# --- wallet ---

func test_the_tenth_shard_becomes_a_core_at_once() -> void:
	_field()
	var p: Player = _p()
	_gs.add_shards(9)
	_drop(K.SHARD, p.global_position + Vector2(30, 0))
	_advance(0.3)
	assert_int(_gs.wallet().cores).is_equal(1)
	assert_int(_gs.wallet().shards).is_equal(0)


func test_brass_scrap_goes_into_the_wallet() -> void:
	_field()
	var p: Player = _p()
	_drop(K.BRASS_SCRAP, p.global_position + Vector2(30, 0))
	_advance(0.3)
	assert_int(_gs.wallet().material(Wallet.BRASS_SCRAP)).is_equal(1)


func test_the_wallet_flash_shows_on_the_triggering_rig_only() -> void:
	_field(2)
	var p1: Player = _p(1)
	var p2: Player = _p(2)
	p2.global_position = p1.global_position + Vector2(0, 300)
	_drop(K.SHARD, p2.global_position + Vector2(20, 0))
	_advance(0.3)
	assert_bool(p2.wallet_flash.is_showing()).is_true()
	assert_bool(p1.wallet_flash.is_showing()).is_false()
	assert_str(p2.wallet_flash.text()).contains("Shards 1 / 10")


func test_the_wallet_flash_lasts_2_seconds_and_fades() -> void:
	_field()
	var p: Player = _p()
	_drop(K.SHARD, p.global_position + Vector2(20, 0))
	_advance(0.1)
	var flash: WalletFlash = p.wallet_flash
	assert_bool(flash.is_showing()).is_true()
	flash.step(1.0)
	assert_float(flash.alpha()).is_equal(1.0)
	flash.step(0.8)
	assert_float(flash.alpha()).is_between(0.01, 0.99)
	flash.step(0.3)
	assert_bool(flash.is_showing()).is_false()
	assert_float(flash.modulate.a).is_equal(0.0)


func test_the_wallet_flash_counts_cores_and_materials() -> void:
	var w := Wallet.new()
	w.add_shards(23)
	w.add_material(Wallet.BRASS_SCRAP, 2)
	var lines: Array = WalletFlash.lines_for(w)
	var texts: Array = lines.map(func(l: Array) -> String: return String(l[0]))
	assert_array(texts).is_equal(["Shards 3 / 10", "Cores 2", "Brass Scrap 2"])
	w.add_material(Wallet.WAX_SEAL, 1)
	texts = WalletFlash.lines_for(w).map(func(l: Array) -> String: return String(l[0]))
	assert_array(texts).is_equal(["Shards 3 / 10", "Cores 2", "Brass Scrap 2", "Wax Seal 1"])


func test_health_does_not_flash_the_wallet() -> void:
	_field()
	var p: Player = _p()
	_hurt(p, 30.0)
	_drop(K.HEALTH, p.global_position + Vector2(20, 0))
	_advance(0.3)
	assert_bool(p.wallet_flash.is_showing()).is_false()


# --- sweeping ---

func _litter() -> void:
	_drop(K.SHARD, Vector2(2000, 300))
	_drop(K.SHARD, Vector2(2100, 300))
	_drop(K.CORE, Vector2(2200, 300))
	_drop(K.BRASS_SCRAP, Vector2(2300, 300))
	_drop(K.HEALTH, Vector2(2400, 300))
	_drop(K.POOP, Vector2(2500, 300))


func _assert_swept() -> void:
	assert_int(_gs.wallet().shards).is_equal(2)
	assert_int(_gs.wallet().cores).is_equal(1)
	assert_int(_gs.wallet().material(Wallet.BRASS_SCRAP)).is_equal(1)


func test_rest_sweeps_ground_loot_into_the_wallet_and_saves_it() -> void:
	_field()
	_litter()
	_region().campfire(&"field").rest(_p())
	_assert_swept()
	assert_array(_director().pickups()).is_empty()
	var on_disk: SaveData = SaveStore.new(_dir).read().data
	assert_int(on_disk.wallet.shards).is_equal(2)
	assert_int(on_disk.wallet.cores).is_equal(1)
	assert_int(on_disk.wallet.material(Wallet.BRASS_SCRAP)).is_equal(1)


func test_a_wipe_sweeps_ground_loot_into_the_wallet() -> void:
	_field()
	_litter()
	var p: Player = _p()
	p.take_damage(99999.0)
	p.party.tick(1.0)
	p.take_damage(99999.0)
	_assert_swept()
	await get_tree().process_frame
	await get_tree().physics_frame
	var on_disk: SaveData = SaveStore.new(_dir).read().data
	assert_int(on_disk.wallet.cores).is_equal(1)


func test_leaving_the_region_sweeps_ground_loot_into_the_wallet() -> void:
	_field()
	_litter()
	_router.go_to(WorldMap.CAMP, &"east_entry")
	_assert_swept()
	var on_disk: SaveData = SaveStore.new(_dir).read().data
	assert_int(on_disk.wallet.shards).is_equal(2)
	assert_int(on_disk.wallet.material(Wallet.BRASS_SCRAP)).is_equal(1)


func test_quitting_sweeps_ground_loot_and_saves() -> void:
	_field()
	_litter()
	_director().notification(NOTIFICATION_WM_CLOSE_REQUEST)
	_assert_swept()
	var on_disk: SaveData = SaveStore.new(_dir).read().data
	assert_int(on_disk.wallet.cores).is_equal(1)


## Regression (chunk 11): the engine sends the close request down the tree
## (propagate_notification), and while the director handles it its children
## are locked; the quit sweep must not try to detach them.
func test_quitting_through_the_tree_sweeps_without_engine_errors() -> void:
	_field()
	_litter()
	var region: Region = _region()
	await assert_error(func() -> void:
		region.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)).is_success()
	_assert_swept()
	assert_array(_director().pickups()).is_empty()
	var on_disk: SaveData = SaveStore.new(_dir).read().data
	assert_int(on_disk.wallet.cores).is_equal(1)
	assert_int(on_disk.wallet.shards).is_equal(2)


func test_a_sweep_counts_each_pickup_once() -> void:
	_field()
	_litter()
	_director().sweep()
	_director().sweep()
	_assert_swept()


func test_a_sweep_flashes_every_rig() -> void:
	_field(2)
	_litter()
	_director().sweep()
	assert_bool(_p(1).wallet_flash.is_showing()).is_true()
	assert_bool(_p(2).wallet_flash.is_showing()).is_true()


func test_an_empty_sweep_changes_nothing_and_flashes_nothing() -> void:
	_field()
	_drop(K.HEALTH, Vector2(2400, 300))
	assert_bool(_director().sweep()).is_false()
	assert_bool(_p().wallet_flash.is_showing()).is_false()
	assert_int(_gs.wallet().shards).is_equal(0)


# --- integration with real enemies and physics ---

func test_cluster_members_respawned_by_a_reset_still_drop_loot() -> void:
	_field()
	_all_shards()
	var cluster: EncounterCluster = CLUSTER_SCRIPT.new() as EncounterCluster
	cluster.position = Vector2(2000, 640)
	var w: Enemy = WALKER.instantiate() as Enemy
	cluster.add_child(w)
	_region().add_child(cluster)
	_kill(cluster.living_members()[0])
	assert_int(_state().kill_count).is_equal(1)
	cluster.reset()
	_kill(cluster.living_members()[0])
	assert_int(_state().kill_count).is_equal(2)
	assert_int(_director().pickups().size()).is_equal(2)


func test_enemies_outside_the_region_are_not_counted() -> void:
	_field()
	var stray: Enemy = auto_free(WALKER.instantiate()) as Enemy
	add_child(stray)
	_kill(stray)
	assert_int(_state().kill_count).is_equal(0)


func test_a_real_punch_kill_drops_loot_that_flies_into_the_brute() -> void:
	_field()
	_all_shards()
	_director().auto_step = true
	var p: Player = _p()
	var w: Enemy = _walker(p.global_position + Vector2(30, 0))
	w.health.current = 1.0
	w.dormant = true  # stands still so the punch lands where aimed
	# One press of attack, then let physics run: the punch kills inside a
	# physics callback, and the Shard drops, lands and flies into the Brute.
	Input.action_press("p1_attack")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release("p1_attack")
	for i: int in 40:
		await get_tree().physics_frame
	assert_bool(w.alive).is_false()
	assert_int(_state().kill_count).is_equal(1)
	for i: int in 30:
		await get_tree().physics_frame
	assert_int(_gs.wallet().shards).is_equal(1)
	assert_array(_director().pickups()).is_empty()
