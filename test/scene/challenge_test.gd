extends GdUnitTestSuite
## Slice 2 chunk 7 (plan section 4.5): the mini challenges in the Test Field.
## Cluster 4 has "clear within 25 s" (TIME_LIMIT), cluster 6 "Gunslinger
## only" (HERO_ONLY); NO_DAMAGE is placed here on cluster 1 by a test only.
##
## Covered: the Audit Notice (320 px from the nearest living member, from any
## side, always before aggro, not again until beyond 400 px, never once
## completed, once for two players), the countdown, success and every
## failure path (timer, wrong hero at aggro, swap mid-fight, auto-tag, damage
## taken but not an invulnerable hit, wipe, leaving), the payout (exactly
## challenge_shards Shards + 1 Wax Seal, once, auto-converting to Cores,
## shards_dropped unchanged), saved completion, re-arming only after a rest,
## and a scripted one-press-per-attack clear of cluster 4 inside 25 s.
##
## Every test uses its own GameState on a temporary save directory, its own
## seeded loot RNG and its own SceneRouter under a host node. The challenge
## nodes are stepped by hand ([member AuditChallenge.auto_step] off).

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const C4: StringName = &"test_field_c4"
const C6: StringName = &"test_field_c6"
const DT: float = 1.0 / 60.0
const S := ChallengeRules.State

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D
var _loot: LootTuning


func before_test() -> void:
	_dir = create_temp_dir("challenge_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	var rng := RandomNumberGenerator.new()
	rng.seed = 707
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

func _field(players: int = 1) -> Region:
	_gs.player_count = players
	_gs.new_game()
	_router.start_game()
	_enter(&"field_fire")
	return _region()


## Into the Test Field at [param spawn_id]: quiet loot, challenges and
## players stepped by hand.
func _enter(spawn_id: StringName) -> void:
	_router.go_to(WorldMap.TEST_FIELD, spawn_id)
	var director: LootDirector = _region().loot_director()
	director.auto_step = false
	director.loot = _loot
	for ch: AuditChallenge in _region().challenges():
		ch.auto_step = false
	for p: Player in _region().players():
		p.set_physics_process(false)


func _region() -> Region:
	return _router.current_region()


func _p(index: int = 1) -> Player:
	return _region().player(index)


func _ch(id: StringName) -> AuditChallenge:
	return _region().challenge(id)


func _cluster(id: StringName) -> EncounterCluster:
	return _region().cluster(id)


func _state() -> RegionState:
	return _gs.region(WorldMap.TEST_FIELD)


func _kill(enemy: Enemy) -> void:
	enemy.health.damage(enemy.health.current)
	enemy.call(&"_die")


func _clear(id: StringName) -> void:
	for e: Enemy in _cluster(id).living_members():
		_kill(e)


func _counter(sig: Signal) -> Array:
	var calls: Array = []
	sig.connect(func(a: Variant = null) -> void: calls.append(a))
	return calls


func _rest_in_field() -> void:
	_region().rest_at(_region().campfire(&"field"))


## Puts player [param index] at [param at] and runs one check of every
## challenge and every cluster (notice first, as in a physics frame the
## challenge checks before the cluster's own aggro check would matter).
func _stand(at: Vector2, index: int = 1) -> void:
	_p(index).global_position = at
	_tick(0.0)


func _tick(delta: float) -> void:
	for ch: AuditChallenge in _region().challenges():
		ch.step(delta)
	for c: EncounterCluster in _region().clusters():
		c.step()


## Seconds of challenge time without moving anyone.
func _wait(seconds: float) -> void:
	var t: float = 0.0
	while t < seconds - 1e-9:
		for ch: AuditChallenge in _region().challenges():
			ch.step(DT)
		t += DT


func _nearest_member_pos(id: StringName, from: Vector2) -> Vector2:
	var best: Vector2 = Vector2.INF
	for q: Vector2 in _cluster(id).living_positions():
		if best == Vector2.INF or from.distance_to(q) < from.distance_to(best):
			best = q
	return best


## Walks player 1 from [param from] to [param to] in 4 px steps. Returns
## [first notice step, first aggro step, distance at the notice] (-1 if
## none). Stops at the first aggro.
func _approach(id: StringName, challenge: AuditChallenge, from: Vector2, to: Vector2) -> Array:
	var shown: Array = _counter(challenge.notice_shown)
	var steps: int = ceili(from.distance_to(to) / 4.0)
	var notice_at: int = -1
	var notice_d: float = -1.0
	for s: int in range(0, steps + 1):
		var at: Vector2 = from.lerp(to, float(s) / steps)
		_stand(at)
		if notice_at < 0 and not shown.is_empty():
			notice_at = s
			notice_d = _cluster(id).distance_to_nearest_member(at)
		if _cluster(id).is_aggroed():
			return [notice_at, s, notice_d]
	return [notice_at, -1, notice_d]


func _make_gunslinger_active(p: Player) -> void:
	if p.active_hero_id() != &"gunslinger":
		p.party.request_swap()
	p.party.tick(10.0)  # out of the swap cooldown and invulnerability


func _kill_active_hero(p: Player) -> void:
	var hp: Health = p.party.active_slot().health
	p.party.tick(10.0)
	p.take_damage(hp.current)


func _wipe(p: Player) -> void:
	p.party.tick(10.0)
	_kill_active_hero(p)
	p.party.tick(10.0)
	_kill_active_hero(p)


# --- placement ---

func test_both_posts_stand_on_their_clusters() -> void:
	_field()
	assert_int(_region().challenges().size()).is_equal(2)
	assert_object(_ch(C4).cluster).is_same(_cluster(&"4"))
	assert_object(_ch(C6).cluster).is_same(_cluster(&"6"))
	assert_int(_ch(C4).rules.template).is_equal(ChallengeRules.Template.TIME_LIMIT)
	assert_float(_ch(C4).rules.seconds).is_equal(25.0)
	assert_int(_ch(C6).rules.template).is_equal(ChallengeRules.Template.HERO_ONLY)


func test_posts_stand_near_their_cluster_out_of_aggro_range_of_others() -> void:
	_field()
	for ch: AuditChallenge in _region().challenges():
		var own: float = ch.cluster.distance_to_nearest_member(ch.global_position)
		assert_float(own).is_less(200.0)
		for c: EncounterCluster in _region().clusters():
			if c != ch.cluster:
				assert_float(c.distance_to_nearest_member(ch.global_position)).is_greater(320.0)


func test_no_challenge_runs_at_the_start() -> void:
	_field()
	for ch: AuditChallenge in _region().challenges():
		assert_int(ch.state()).is_equal(S.IDLE)
		assert_str(ch.post_mark()).is_equal("")


# --- the notice ---

func test_notice_shows_within_320_px_of_the_nearest_member_and_before_aggro() -> void:
	_field()
	var c: Vector2 = _cluster(&"4").global_position
	# From the middle lane straight down, from the west along the cluster's
	# long axis, and from the far (east) side along the bottom wall.
	var routes: Array = [
		[Vector2(c.x, 560), c],
		[Vector2(c.x - 520, c.y + 20), c],
		[Vector2(c.x + 520, 1200), Vector2(c.x, 1200)],
	]
	for route: Array in routes:
		_field()
		var result: Array = _approach(&"4", _ch(C4), route[0], route[1])
		assert_int(result[0]).override_failure_message("no notice on %s" % [route]) \
				.is_greater_equal(0)
		assert_float(result[2]).is_less_equal(320.0)
		assert_float(result[2]).is_greater(314.0)  # first 4 px step inside
		assert_int(result[1]).override_failure_message("never aggroed on %s" % [route]) \
				.is_greater(result[0])


func test_notice_on_the_gunslinger_cluster_from_any_side_before_aggro() -> void:
	var c6: Vector2 = Vector2(2610, 1000)
	for from: Vector2 in [Vector2(c6.x, 520), Vector2(c6.x - 560, 1000), Vector2(c6.x + 560, 1180)]:
		_field()
		var result: Array = _approach(&"6", _ch(C6), from, c6)
		assert_int(result[0]).is_greater_equal(0)
		assert_int(result[1]).is_greater(result[0])


func test_notice_does_not_show_at_321_px() -> void:
	_field()
	var shown: Array = _counter(_ch(C4).notice_shown)
	var m: Vector2 = _nearest_member_pos(&"4", Vector2(1870, 0))
	_stand(m + Vector2(0, -321))
	assert_array(shown).is_empty()
	_stand(m + Vector2(0, -320))
	assert_int(shown.size()).is_equal(1)


func test_notice_measures_diggers_where_they_are_now() -> void:
	_field()
	var digger: Enemy = null
	for e: Enemy in _cluster(&"4").living_members():
		if e.enemy_id == &"digger":
			digger = e
	# Move a Digger 200 px toward the lane: the notice measures it there.
	digger.global_position += Vector2(0, -200)
	var shown: Array = _counter(_ch(C4).notice_shown)
	_stand(digger.global_position + Vector2(0, -320))
	assert_int(shown.size()).is_equal(1)


func test_notice_card_shows_the_text_for_3_s() -> void:
	_field()
	var p: Player = _p()
	_stand(_nearest_member_pos(&"4", Vector2(1870, 0)) + Vector2(0, -300))
	assert_bool(p.notice_card.is_card_showing()).is_true()
	assert_str(p.notice_card.text).is_equal("AUDIT NOTICE: Clear within 25 s.")
	for i: int in 179:
		p.step(DT, Vector2.ZERO, Vector2.ZERO, false)
	assert_bool(p.notice_card.is_card_showing()).is_true()
	p.step(DT, Vector2.ZERO, Vector2.ZERO, false)
	assert_bool(p.notice_card.is_card_showing()).is_false()


func test_notice_arms_the_challenge() -> void:
	_field()
	_stand(_nearest_member_pos(&"4", Vector2(1870, 0)) + Vector2(0, -300))
	assert_int(_ch(C4).state()).is_equal(S.ARMED)


func test_notice_does_not_show_again_until_beyond_400_px() -> void:
	_field()
	var shown: Array = _counter(_ch(C4).notice_shown)
	var m: Vector2 = _nearest_member_pos(&"4", Vector2(1870, 0))
	_stand(m + Vector2(0, -300))
	_stand(m + Vector2(0, -400))
	_stand(m + Vector2(0, -300))
	assert_int(shown.size()).is_equal(1)
	_stand(m + Vector2(0, -401))
	_stand(m + Vector2(0, -350))
	assert_int(shown.size()).is_equal(1)
	_stand(m + Vector2(0, -310))
	assert_int(shown.size()).is_equal(2)


func test_notice_radius_follows_live_tuning() -> void:
	_field()
	_loot.notice_radius = 380.0
	var shown: Array = _counter(_ch(C4).notice_shown)
	_stand(_nearest_member_pos(&"4", Vector2(1870, 0)) + Vector2(0, -370))
	assert_int(shown.size()).is_equal(1)


func test_waking_a_cluster_from_afar_still_shows_the_notice_and_starts_it() -> void:
	_field()
	_p().global_position = Vector2(1870, 560)
	var shown: Array = _counter(_ch(C4).notice_shown)
	_cluster(&"4").aggro()
	assert_int(shown.size()).is_equal(1)
	assert_int(_ch(C4).state()).is_equal(S.RUNNING)


func test_no_notice_while_running() -> void:
	_field()
	var shown: Array = _counter(_ch(C4).notice_shown)
	var m: Vector2 = _nearest_member_pos(&"4", Vector2(1870, 0))
	_stand(m + Vector2(0, -300))
	_cluster(&"4").aggro()
	_stand(m + Vector2(0, -900))
	_stand(m + Vector2(0, -300))
	assert_int(shown.size()).is_equal(1)


# --- the countdown ---

func test_countdown_shows_while_the_time_limit_runs() -> void:
	_field()
	var p: Player = _p()
	_stand(_nearest_member_pos(&"4", Vector2(1870, 0)) + Vector2(0, -300))
	assert_bool(p.notice_card.is_countdown_showing()).is_false()
	_cluster(&"4").aggro()
	assert_str(p.notice_card.countdown_text()).is_equal("AUDIT: 25 s")
	_wait(10.0)
	assert_str(p.notice_card.countdown_text()).is_equal("AUDIT: 15 s")
	_clear(&"4")
	assert_bool(p.notice_card.is_countdown_showing()).is_false()


func test_hero_only_shows_no_countdown() -> void:
	_field()
	_make_gunslinger_active(_p())
	_cluster(&"6").aggro()
	_wait(1.0)
	assert_bool(_p().notice_card.is_countdown_showing()).is_false()


# --- success and payout ---

func test_time_limit_won_pays_5_shards_and_a_wax_seal() -> void:
	_field()
	_cluster(&"4").aggro()
	_wait(20.0)
	# Kill drops lie on the ground (pickups are not stepped, so none is
	# collected): the wallet changes only by the payout.
	var before: int = _gs.wallet().shards + _gs.wallet().cores * 10
	var won: Array = _counter(_ch(C4).challenge_succeeded)
	_clear(&"4")
	assert_int(won.size()).is_equal(1)
	assert_int(_ch(C4).state()).is_equal(S.SUCCEEDED)
	assert_int(_gs.wallet().material(Wallet.WAX_SEAL)).is_equal(1)
	assert_int(_gs.wallet().shards + _gs.wallet().cores * 10 - before).is_equal(5)
	assert_array(_state().challenges_completed).contains_exactly([C4])


func test_payout_leaves_shards_dropped_unchanged() -> void:
	_field()
	_cluster(&"4").aggro()
	# Count the tally just before the last kill, then make that kill drop
	# Health so the only Shards that move are the payout's.
	var members: Array[Enemy] = _cluster(&"4").living_members()
	for i: int in members.size() - 1:
		_kill(members[i])
	_loot.shard_chance_early = 0.0
	_loot.luck_band = 0.0
	var dropped: int = _state().shards_dropped
	var before: int = _gs.wallet().shards + _gs.wallet().cores * 10
	_kill(members[-1])
	assert_int(_state().shards_dropped).is_equal(dropped)
	assert_int(_gs.wallet().shards + _gs.wallet().cores * 10 - before).is_equal(5)


func test_payout_triggers_the_core_conversion() -> void:
	_field()
	_gs.add_shards(7)
	_cluster(&"4").aggro()
	_clear(&"4")
	assert_int(_gs.wallet().cores).is_equal(1)
	assert_int(_gs.wallet().shards).is_equal(2)


func test_payout_follows_challenge_shards_10() -> void:
	_field()
	_loot.challenge_shards = 10
	_cluster(&"4").aggro()
	_clear(&"4")
	assert_int(_gs.wallet().cores).is_equal(1)
	assert_int(_gs.wallet().shards).is_equal(0)
	assert_int(_gs.wallet().material(Wallet.WAX_SEAL)).is_equal(1)


func test_success_stamps_approved_and_marks_the_post() -> void:
	_field()
	var stamps: Array = _counter(_ch(C4).stamped)
	_cluster(&"4").aggro()
	_clear(&"4")
	assert_int(stamps.size()).is_equal(1)
	var stamp: WorldStamp = stamps[0] as WorldStamp
	assert_str(stamp.text).is_equal("APPROVED")
	assert_object(stamp.color).is_equal(WorldStamp.COLOR_GREEN)
	assert_str(_ch(C4).post_mark()).is_equal("APPROVED")


func test_success_is_saved_with_the_payout() -> void:
	_field()
	_cluster(&"4").aggro()
	_clear(&"4")
	var disk: SaveData = SaveStore.new(_dir).read().data
	assert_array(disk.region(WorldMap.TEST_FIELD).challenges_completed).contains_exactly([C4])
	assert_int(disk.wallet.material(Wallet.WAX_SEAL)).is_equal(1)
	assert_int(disk.wallet.shards + disk.wallet.cores * 10).is_greater_equal(5)


func test_success_flashes_the_wallet() -> void:
	_field()
	_cluster(&"4").aggro()
	_clear(&"4")
	assert_bool(_p().wallet_flash.is_showing()).is_true()


func test_kills_in_a_challenge_cluster_still_count_and_drop() -> void:
	_field()
	_cluster(&"4").aggro()
	_clear(&"4")
	assert_int(_state().kill_count).is_equal(4)
	assert_int(_region().loot_director().pickups().size()).is_greater_equal(4)
	assert_int(_gs.wallet().material(Wallet.BRASS_SCRAP)).is_equal(1)


func test_pays_once_and_never_shows_the_notice_again_after_a_rest() -> void:
	_field()
	_cluster(&"4").aggro()
	_clear(&"4")
	_rest_in_field()
	var shown: Array = _counter(_ch(C4).notice_shown)
	var seals: int = _gs.wallet().material(Wallet.WAX_SEAL)
	_stand(_nearest_member_pos(&"4", Vector2(1870, 0)) + Vector2(0, -300))
	assert_array(shown).is_empty()
	_cluster(&"4").aggro()
	_clear(&"4")
	assert_int(_gs.wallet().material(Wallet.WAX_SEAL)).is_equal(seals)
	assert_int(_ch(C4).state()).is_equal(S.SUCCEEDED)


func test_completed_notice_never_shows_after_a_reload() -> void:
	_field()
	_cluster(&"4").aggro()
	_clear(&"4")
	_gs.continue_game()
	_router.start_game()
	_enter(&"field_fire")
	assert_int(_ch(C4).state()).is_equal(S.SUCCEEDED)
	assert_str(_ch(C4).post_mark()).is_equal("APPROVED")
	var shown: Array = _counter(_ch(C4).notice_shown)
	var m: Vector2 = _nearest_member_pos(&"4", Vector2(1870, 0))
	_stand(m + Vector2(0, -300))
	_stand(m + Vector2(0, -900))
	_stand(m + Vector2(0, -300))
	assert_array(shown).is_empty()
	# The other challenge is untouched.
	assert_int(_ch(C6).state()).is_equal(S.IDLE)


func test_ledger_counts_the_approved_notice() -> void:
	_field()
	_cluster(&"4").aggro()
	_clear(&"4")
	var text: String = "\n".join(AuditLedger.lines(_gs.data, Tuning.loot.apply_to(),
		{WorldMap.TEST_FIELD: "Test Field"}, {WorldMap.TEST_FIELD: 2}))
	assert_str(text).contains("1 of 2")


# --- time limit failure ---

func test_time_limit_fails_when_the_timer_runs_out() -> void:
	_field()
	var lost: Array = _counter(_ch(C4).challenge_failed)
	_cluster(&"4").aggro()
	_wait(25.0)
	assert_int(_ch(C4).state()).is_equal(S.RUNNING)
	_wait(DT)
	assert_int(_ch(C4).state()).is_equal(S.FAILED)
	assert_int(lost.size()).is_equal(1)
	assert_bool(_gs.is_challenge_failed(C4)).is_true()


func test_time_limit_follows_live_tuning_until_it_starts() -> void:
	_field()
	_ch(C4).def = _ch(C4).def.duplicate()  # not the shared Tuning copy
	_ch(C4).def.seconds = 5.0
	_tick(0.0)
	_cluster(&"4").aggro()
	_wait(5.0 + DT)
	assert_int(_ch(C4).state()).is_equal(S.FAILED)


func test_failure_pays_nothing_and_stamps_void() -> void:
	_field()
	var stamps: Array = _counter(_ch(C4).stamped)
	_cluster(&"4").aggro()
	_wait(26.0)
	var before: int = _gs.wallet().shards + _gs.wallet().cores * 10
	_clear(&"4")
	assert_int(_gs.wallet().shards + _gs.wallet().cores * 10).is_equal(before)
	assert_int(_gs.wallet().material(Wallet.WAX_SEAL)).is_equal(0)
	assert_array(_state().challenges_completed).is_empty()
	assert_int(stamps.size()).is_equal(1)
	assert_str((stamps[0] as WorldStamp).text).is_equal("VOID")
	assert_object((stamps[0] as WorldStamp).color).is_equal(WorldStamp.COLOR_RED)
	assert_str(_ch(C4).post_mark()).is_equal("VOID")
	# The cluster's base material is still paid.
	assert_int(_gs.wallet().material(Wallet.BRASS_SCRAP)).is_equal(1)


func test_failed_challenge_shows_no_notice_and_stays_failed_after_leaving() -> void:
	_field()
	_cluster(&"4").aggro()
	_wait(26.0)
	_router.go_to(WorldMap.CAMP, &"east_entry")
	_enter(&"west_entry")
	assert_int(_ch(C4).state()).is_equal(S.FAILED)
	var shown: Array = _counter(_ch(C4).notice_shown)
	_stand(_nearest_member_pos(&"4", Vector2(1870, 0)) + Vector2(0, -300))
	assert_array(shown).is_empty()
	_cluster(&"4").aggro()
	_clear(&"4")
	assert_int(_gs.wallet().material(Wallet.WAX_SEAL)).is_equal(0)


func test_failed_challenge_rearms_only_after_a_rest_and_can_then_be_won() -> void:
	_field()
	_cluster(&"4").aggro()
	_wait(26.0)
	_rest_in_field()
	assert_int(_ch(C4).state()).is_equal(S.IDLE)
	assert_bool(_gs.is_challenge_failed(C4)).is_false()
	assert_str(_ch(C4).post_mark()).is_equal("")
	var shown: Array = _counter(_ch(C4).notice_shown)
	_stand(_nearest_member_pos(&"4", Vector2(1870, 0)) + Vector2(0, -300))
	assert_int(shown.size()).is_equal(1)
	_cluster(&"4").aggro()
	_clear(&"4")
	assert_int(_ch(C4).state()).is_equal(S.SUCCEEDED)
	assert_int(_gs.wallet().material(Wallet.WAX_SEAL)).is_equal(1)


func test_a_rest_at_camp_does_not_rearm_a_field_challenge() -> void:
	_field()
	_cluster(&"4").aggro()
	_wait(26.0)
	_router.travel_to_campfire(&"camp")
	_region().rest_at(_region().campfire(&"camp"))
	assert_bool(_gs.is_challenge_failed(C4)).is_true()


func test_a_failure_is_not_saved() -> void:
	_field()
	_cluster(&"4").aggro()
	_wait(26.0)
	_gs.continue_game()
	_router.start_game()
	_enter(&"field_fire")
	assert_int(_ch(C4).state()).is_equal(S.IDLE)


func test_leaving_mid_run_fails_the_challenge() -> void:
	_field()
	_cluster(&"4").aggro()
	_wait(3.0)
	_router.go_to(WorldMap.CAMP, &"east_entry")
	assert_bool(_gs.is_challenge_failed(C4)).is_true()


# --- hero only ---

func test_hero_only_won_with_the_gunslinger_throughout() -> void:
	_field()
	_make_gunslinger_active(_p())
	_cluster(&"6").aggro()
	_wait(5.0)
	_clear(&"6")
	assert_int(_ch(C6).state()).is_equal(S.SUCCEEDED)
	assert_int(_gs.wallet().material(Wallet.WAX_SEAL)).is_equal(1)


func test_hero_only_fails_with_the_brute_at_aggro() -> void:
	_field()
	assert_str(String(_p().active_hero_id())).is_equal("brute")
	var lost: Array = _counter(_ch(C6).challenge_failed)
	_cluster(&"6").aggro()
	assert_int(_ch(C6).state()).is_equal(S.FAILED)
	assert_int(lost.size()).is_equal(1)


func test_hero_only_fails_on_a_swap_mid_fight() -> void:
	_field()
	_make_gunslinger_active(_p())
	_cluster(&"6").aggro()
	_wait(1.0)
	assert_bool(_p().party.request_swap()).is_true()
	assert_int(_ch(C6).state()).is_equal(S.FAILED)


func test_hero_only_fails_on_an_auto_tag() -> void:
	_field()
	_make_gunslinger_active(_p())
	_cluster(&"6").aggro()
	_kill_active_hero(_p())
	assert_str(String(_p().active_hero_id())).is_equal("brute")
	assert_int(_ch(C6).state()).is_equal(S.FAILED)


func test_swapping_before_aggro_is_fine() -> void:
	_field()
	_stand(_nearest_member_pos(&"6", Vector2(2610, 0)) + Vector2(0, -300))
	assert_int(_ch(C6).state()).is_equal(S.ARMED)
	_make_gunslinger_active(_p())
	_cluster(&"6").aggro()
	_clear(&"6")
	assert_int(_ch(C6).state()).is_equal(S.SUCCEEDED)


# --- wipe ---

func test_a_wipe_fails_a_running_challenge() -> void:
	_field()
	var lost: Array = _counter(_ch(C4).challenge_failed)
	_cluster(&"4").aggro()
	_wipe(_p())
	assert_int(lost.size()).is_equal(1)
	assert_int(_ch(C4).state()).is_equal(S.FAILED)


func test_a_wipe_does_not_touch_a_challenge_that_is_not_running() -> void:
	_field()
	_cluster(&"4").aggro()
	var lost: Array = _counter(_ch(C6).challenge_failed)
	_wipe(_p())
	assert_array(lost).is_empty()


# --- no damage (placed on cluster 1 by the test) ---

func _no_damage_on_cluster_1() -> AuditChallenge:
	var def := ChallengeDef.new()
	def.challenge_id = &"test_no_damage"
	def.region_id = WorldMap.TEST_FIELD
	def.cluster_name = &"1"
	def.template = ChallengeDef.Template.NO_DAMAGE
	def.notice_text = "AUDIT NOTICE: Take no damage."
	var ch := AuditChallenge.new()
	ch.def = def
	ch.challenge_id = def.challenge_id
	ch.auto_step = false
	ch.position = Vector2(760, 400)
	_region().add_child(ch)
	ch.wire_players(_region().players())
	return ch


func test_no_damage_won_without_a_hit() -> void:
	_field()
	var ch: AuditChallenge = _no_damage_on_cluster_1()
	_cluster(&"1").aggro()
	_clear(&"1")
	assert_int(ch.state()).is_equal(S.SUCCEEDED)


func test_no_damage_fails_on_a_hit() -> void:
	_field()
	var ch: AuditChallenge = _no_damage_on_cluster_1()
	_cluster(&"1").aggro()
	_p().party.tick(10.0)
	_p().take_damage(5.0)
	assert_int(ch.state()).is_equal(S.FAILED)


func test_no_damage_ignores_a_hit_absorbed_by_invulnerability() -> void:
	_field()
	var ch: AuditChallenge = _no_damage_on_cluster_1()
	_p().party.tick(10.0)
	_cluster(&"1").aggro()
	_p().party.request_swap()  # 0.15 s of swap invulnerability
	assert_bool(_p().is_invulnerable()).is_true()
	_p().take_damage(5.0)
	assert_int(ch.state()).is_equal(S.RUNNING)
	_clear(&"1")
	assert_int(ch.state()).is_equal(S.SUCCEEDED)


func test_no_damage_ignores_a_hit_before_aggro() -> void:
	_field()
	var ch: AuditChallenge = _no_damage_on_cluster_1()
	_p().party.tick(10.0)
	_p().take_damage(5.0)
	_cluster(&"1").aggro()
	_clear(&"1")
	assert_int(ch.state()).is_equal(S.SUCCEEDED)


# --- two players ---

func test_with_two_rigs_the_notice_shows_once() -> void:
	_field(2)
	var shown: Array = _counter(_ch(C4).notice_shown)
	var m: Vector2 = _nearest_member_pos(&"4", Vector2(1870, 0))
	_p(1).global_position = m + Vector2(0, -310)
	_p(2).global_position = m + Vector2(10, -300)
	_tick(0.0)
	_tick(0.0)
	assert_int(shown.size()).is_equal(1)
	assert_object(shown[0]).is_same(_p(2))
	assert_bool(_p(2).notice_card.is_card_showing()).is_true()
	assert_bool(_p(1).notice_card.is_card_showing()).is_false()
	assert_bool(_p(1).notice_card.is_marker_showing()).is_true()


func test_with_two_rigs_a_second_arrival_does_not_show_it_again() -> void:
	_field(2)
	var shown: Array = _counter(_ch(C4).notice_shown)
	var m: Vector2 = _nearest_member_pos(&"4", Vector2(1870, 0))
	_p(2).global_position = Vector2(300, 640)
	_stand(m + Vector2(0, -300), 1)
	_stand(m + Vector2(0, -900), 1)  # p1 walks away, p2 is still far
	_stand(m + Vector2(0, -300), 2)
	assert_int(shown.size()).is_equal(2)  # everyone was beyond 400 px
	_stand(m + Vector2(0, -300), 1)
	assert_int(shown.size()).is_equal(2)


func test_with_two_rigs_hero_only_holds_while_one_player_has_the_gunslinger() -> void:
	_field(2)
	_make_gunslinger_active(_p(1))
	_cluster(&"6").aggro()
	_make_gunslinger_active(_p(2))
	_p(1).party.request_swap()  # p1 to the Brute, p2 still holds the Gunslinger
	_wait(1.0)
	assert_int(_ch(C6).state()).is_equal(S.RUNNING)
	_clear(&"6")
	assert_int(_ch(C6).state()).is_equal(S.SUCCEEDED)


func test_with_two_rigs_hero_only_fails_the_moment_no_one_has_it() -> void:
	_field(2)
	_make_gunslinger_active(_p(1))
	_cluster(&"6").aggro()
	assert_int(_ch(C6).state()).is_equal(S.RUNNING)
	_p(1).party.request_swap()
	assert_int(_ch(C6).state()).is_equal(S.FAILED)


func test_with_two_rigs_the_countdown_shows_on_both_screens() -> void:
	_field(2)
	_cluster(&"4").aggro()
	assert_bool(_p(1).notice_card.is_countdown_showing()).is_true()
	assert_bool(_p(2).notice_card.is_countdown_showing()).is_true()


func test_with_two_rigs_either_wipe_fails_it() -> void:
	_field(2)
	_cluster(&"4").aggro()
	_wipe(_p(2))
	assert_int(_ch(C4).state()).is_equal(S.FAILED)


# --- a scripted clear inside 25 s, one press per attack ---

## The nearest living, targetable member of the cluster, or null.
func _target(c: EncounterCluster, from: Vector2) -> Enemy:
	var best: Enemy = null
	for e: Enemy in c.living_members():
		if not e.is_targetable():
			continue
		if best == null or from.distance_to(e.global_position) < from.distance_to(best.global_position):
			best = e
	return best


func test_scripted_one_press_per_attack_clears_cluster_4_inside_25_s() -> void:
	_field()
	var p: Player = _p()
	var ch: AuditChallenge = _ch(C4)
	var c: EncounterCluster = _cluster(&"4")
	var wipes: Array = _counter(p.wiped)
	# Walk down from the middle lane until the cluster wakes.
	p.global_position = Vector2(1870, 640)
	var ticks: int = 0
	var limit: int = 40 * 60
	var press: int = 0
	while not c.is_cleared() and ticks < limit:
		var target: Enemy = _target(c, p.global_position)
		var move := Vector2.ZERO
		var aim := Vector2.ZERO
		var attack: bool = false
		if not c.is_aggroed():
			move = Vector2(0, 1)
		elif target != null:
			var to: Vector2 = target.global_position - p.global_position
			aim = to
			move = to if to.length() > 36.0 else Vector2.ZERO
			attack = press % 2 == 0  # press, release, press...
			press += 1
		p.step(DT, move, aim, false, false, attack, false)
		ch.step(DT)
		await get_tree().physics_frame
		ticks += 1
	assert_bool(c.is_cleared()).is_true()
	assert_array(wipes).is_empty()
	assert_int(ch.state()).override_failure_message(
			"challenge %s after %.2f s of fighting" % [ch.state(), ch.rules.elapsed]) \
			.is_equal(S.SUCCEEDED)
	assert_float(ch.rules.elapsed).is_less_equal(25.0)
	assert_int(_gs.wallet().material(Wallet.WAX_SEAL)).is_equal(1)
	prints("cluster 4 scripted clear:", ch.rules.elapsed, "s")


# --- GameState's own once-per-save guard ---

func test_game_state_pays_a_challenge_only_once_even_if_asked_twice() -> void:
	_field()
	assert_bool(_gs.complete_challenge(WorldMap.TEST_FIELD, C4, 5)).is_true()
	assert_bool(_gs.complete_challenge(WorldMap.TEST_FIELD, C4, 5)).is_false()
	assert_int(_gs.wallet().shards).is_equal(5)
	assert_int(_gs.wallet().material(Wallet.WAX_SEAL)).is_equal(1)
	assert_int(_state().shards_dropped).is_equal(0)


func test_game_state_completing_clears_a_recorded_failure() -> void:
	_field()
	_gs.fail_challenge(C4)
	_gs.complete_challenge(WorldMap.TEST_FIELD, C4, 5)
	assert_bool(_gs.is_challenge_failed(C4)).is_false()
