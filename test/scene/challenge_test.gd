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
## Tests of 0.2 s or more (16 Dec 2026 timing) are in test/slow/challenge_slow_test.gd;
## tools/test.sh dev leaves that folder out.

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


# --- the region's loot director ---

## It is remembered (the posts ask every tick), but one that has gone is not.
func test_the_region_remembers_its_loot_director_until_it_is_gone() -> void:
	var region: Region = _field()
	var first: LootDirector = region.loot_director()
	assert_object(first).is_not_null()
	assert_object(region.loot_director()).is_same(first)
	first.free()
	assert_object(region.loot_director()).is_null()
	var second := LootDirector.new()
	region.add_child(second)
	assert_object(region.loot_director()).is_same(second)
