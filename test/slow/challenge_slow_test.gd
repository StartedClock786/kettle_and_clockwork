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
##
## Slow half: tests here take 1 s or more each. The rest of this suite is
## in test/scene/challenge_test.gd; tools/test.sh dev leaves this folder out.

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


# --- hero only ---

func test_hero_only_won_with_the_gunslinger_throughout() -> void:
	_field()
	_make_gunslinger_active(_p())
	_cluster(&"6").aggro()
	_wait(5.0)
	_clear(&"6")
	assert_int(_ch(C6).state()).is_equal(S.SUCCEEDED)
	assert_int(_gs.wallet().material(Wallet.WAX_SEAL)).is_equal(1)


func test_hero_only_fails_on_a_swap_mid_fight() -> void:
	_field()
	_make_gunslinger_active(_p())
	_cluster(&"6").aggro()
	_wait(1.0)
	assert_bool(_p().party.request_swap()).is_true()
	assert_int(_ch(C6).state()).is_equal(S.FAILED)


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
