extends GdUnitTestSuite
## Slice 4 chunk 10 (plan sections 4.8 quest 5 and 4.9, chunk 10 tests):
## AME-1 in the real Impound Vault scene (24 x 16 tiles) with a real
## GameState. It is there only while *Death and Taxes*' AME-1 stage runs;
## walking in starts the fight (doors locked, boss bar, two guards); DUE on
## the active hero, chased at 70 px/s; the sweep's 0.7 s telegraph and 20 in
## its 150 degree arc; every DUE handover (a quick-swap re-files for 2.0 s,
## a dash through a guard moves it, a guard killed otherwise drops it); a
## reap opens the 3 s filing window at x1.5; guards top up every 12 s; a
## wipe resets like the boss; its death closes the case (the DEFEAT event,
## the scythe, the doors). Matchups 1.00 both ways; no scare, no pending.
##
## The arena, AME-1, its guards and the player have their own physics
## processing off, so only the ticks the test drives happen.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const VAULT: String = "res://scenes/regions/citadel/interiors/impound_vault.tscn"
const DT: float = 1.0 / 60.0

var _dir: String
var _gs: Node
var _region: Region


func before_test() -> void:
	_dir = create_temp_dir("ame1_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	_gs.new_game()


func after_test() -> void:
	SaveStoreTestHelper.remove_tree(_dir)
	Tuning.load_all()


# --- helpers ---

## The quest at stage index [param n] (4 = done; -1 not started).
func _stage(n: int) -> void:
	if n < 0:
		_gs.data.quests.erase(DeathAndTaxes.QUEST)
		return
	_gs.data.quests[DeathAndTaxes.QUEST] = {"stage": n, "done": n >= DeathAndTaxes.STAGE_COUNT}


## The vault at quest stage [param n], everything frozen.
func _load(n: int = DeathAndTaxes.AME1_STAGE) -> Region:
	_stage(n)
	var r: Region = (load(VAULT) as PackedScene).instantiate() as Region
	r.game_state = _gs
	add_child(r)
	auto_free(r)
	_region = r
	_arena()._setup()
	_arena().set_physics_process(false)
	for p: Player in r.players():
		p.set_physics_process(false)
	if _boss() != null:
		_boss().set_physics_process(false)
	return r


func _arena() -> Ame1Arena:
	return _region.get_node("Ame1Arena") as Ame1Arena


func _boss() -> Ame1:
	return _arena().boss


func _p1() -> Player:
	return _region.player(1)


## Starts the fight with player 1 [param offset] from AME-1, and one tick.
## (AME-1 stands at (384, 160); keep the player off the exit gate at y 464,
## or the doors unlocking on its death would send them through it.)
func _fight(offset: Vector2 = Vector2(0, 200)) -> Ame1:
	var b: Ame1 = _boss()
	_p1().global_position = b.global_position + offset
	_arena().start_fight()
	for g: Enemy in b.guards:
		g.set_physics_process(false)
	b.step(DT)
	return b


func _steps(b: Ame1, seconds: float) -> void:
	for i: int in roundi(seconds / DT):
		b.step(DT)


func _hp(p: Player) -> float:
	return p.party.active_slot().health.current


func _hit(e: Enemy, damage: float) -> void:
	var hb: Hitbox = auto_free(HeroKit.make_hitbox("TestHit"))
	hb.source = _p1()
	hb.source_id = &"brute"
	hb.damage = damage
	e.receive_hit(hb)


# --- presence ---

func test_ame1_is_not_in_the_vault_before_its_stage() -> void:
	_load(DeathAndTaxes.PENDING_STAGE)
	assert_object(_boss()).is_null()
	assert_object(_region.get_node_or_null("Ame1")).is_null()
	# Nobody to fight: walking in locks nothing.
	_p1().global_position = Vector2(384, 300)
	_arena()._physics_process(DT)
	assert_bool(_arena().is_fighting()).is_false()
	assert_bool(_arena().doors_locked()).is_false()


func test_ame1_is_not_in_the_vault_once_beaten() -> void:
	_load(DeathAndTaxes.RETURN_STAGE)
	assert_object(_boss()).is_null()


func test_ame1_waits_in_the_vault_during_its_stage() -> void:
	_load()
	var b: Ame1 = _boss()
	assert_object(b).is_not_null()
	assert_bool(b.dormant).is_true()
	assert_vector(b.global_position).is_equal(Vector2(384, 160))
	assert_float(b.health.max_hp).is_equal(420.0)
	assert_bool(b.counts_for_loot).is_false()
	assert_array(b.guards).is_empty()


func test_the_vault_is_an_arena_of_about_24_by_16_tiles() -> void:
	_load()
	assert_int(_region.cols).is_equal(24)
	assert_int(_region.rows).is_equal(16)
	assert_bool(_arena().fight_rect.has_point(_region.get_node("DoorSpawn").global_position)).is_false()
	assert_object(_region.get_node_or_null("DoorBars")).is_not_null()
	assert_int(_region.get_node("GuardSpawns").get_child_count()).is_equal(4)


func test_walking_in_starts_the_fight_locks_the_doors_and_shows_the_bar() -> void:
	_load()
	assert_bool(_arena().is_fighting()).is_false()
	_p1().global_position = Vector2(384, 300)
	_arena()._physics_process(DT)
	assert_bool(_arena().is_fighting()).is_true()
	assert_bool(_boss().dormant).is_false()
	assert_bool(_arena().doors_locked()).is_true()
	await get_tree().process_frame
	assert_bool(_arena().exit_gate.monitoring).is_false()
	var shape: CollisionShape2D = _region.get_node("DoorBars/CollisionShape2D") as CollisionShape2D
	assert_bool(shape.disabled).is_false()
	assert_array(_arena().boss_bars).has_size(1)
	assert_str(_arena().boss_bars[0].title).is_equal("AME-1")


func test_the_fight_starts_with_two_scarfed_quest_guards() -> void:
	_load()
	var b: Ame1 = _fight()
	assert_array(b.guards).has_size(2)
	var spawns: Array[Vector2] = []
	for m: Node in _region.get_node("GuardSpawns").get_children():
		spawns.append((m as Node2D).global_position)
	for g: Enemy in b.guards:
		assert_str(String(g.enemy_id)).is_equal("walker")
		assert_bool(g.quest_enemy).is_true()
		assert_str(String(g.quest_id)).is_equal(String(DeathAndTaxes.QUEST))
		assert_int(g.quest_stage).is_equal(DeathAndTaxes.AME1_STAGE)
		assert_bool(g.scarf).is_true()
		assert_bool(spawns.has(g.global_position)).is_true()


func test_a_hit_starts_the_fight_too() -> void:
	_load()
	_hit(_boss(), 5.0)
	assert_bool(_arena().is_fighting()).is_true()


# --- DUE and the sweep ---

func test_it_stamps_due_on_the_active_hero_and_chases_it_at_70() -> void:
	_load()
	var b: Ame1 = _fight(Vector2(0, 200))
	assert_bool(b.due.is_on_hero(1, _p1().active_hero_id())).is_true()
	assert_object(b.holder_node()).is_same(_p1())
	assert_str(b.last_stamp.text).is_equal("DUE")
	var y0: float = b.global_position.y
	_steps(b, 1.0)
	assert_float(b.global_position.y - y0).is_equal_approx(70.0, 1.5)


func test_the_sweep_telegraphs_0_7_s_then_deals_20_in_its_arc() -> void:
	_load()
	var b: Ame1 = _fight(Vector2(0, 60))
	assert_int(b.state).is_equal(Ame1.State.TELEGRAPH)
	assert_vector(b.sweep_dir).is_equal(Vector2.DOWN)
	var hp: float = _hp(_p1())
	var hits: Array = []
	b.swept.connect(func(hit: Array[Player], _r: Enemy) -> void: hits.append(hit.size()))
	_steps(b, 0.68)
	assert_array(hits).is_empty()
	assert_float(_hp(_p1())).is_equal(hp)
	_steps(b, 0.05)
	assert_array(hits).is_equal([1])
	assert_float(hp - _hp(_p1())).is_equal_approx(20.0, 0.01)


func test_stepping_behind_it_during_the_telegraph_dodges_the_sweep() -> void:
	_load()
	var b: Ame1 = _fight(Vector2(0, 60))
	var hp: float = _hp(_p1())
	# 150 degrees wide: 80 px straight behind is out of it.
	_p1().global_position = b.global_position + Vector2(0, -80)
	_steps(b, 0.75)
	assert_float(_hp(_p1())).is_equal(hp)
	# The edge of the arc (75 degrees off its facing, 85 px) is in it.
	b.state = Ame1.State.CHASE
	_p1().global_position = b.global_position + Vector2.DOWN.rotated(deg_to_rad(74.0)) * 60.0
	b.step(DT)
	_steps(b, 0.75)
	assert_float(hp - _hp(_p1())).is_equal_approx(20.0, 0.01)


func test_a_quick_swap_leaves_the_tag_and_refiles_for_2_s() -> void:
	_load()
	var b: Ame1 = _fight(Vector2(0, 200))
	var first: StringName = _p1().active_hero_id()
	assert_bool(_p1().party.request_swap()).is_true()
	var second: StringName = _p1().active_hero_id()
	assert_str(String(second)).is_not_equal(String(first))
	b.step(DT)
	assert_bool(b.is_refiling()).is_true()
	assert_bool(b.due.is_on_hero(1, first)).is_true()
	assert_str(b.last_stamp.text).is_equal("RE-FILING")
	var at: Vector2 = b.global_position
	_steps(b, 1.9)
	assert_bool(b.is_refiling()).is_true()
	assert_vector(b.global_position).is_equal(at)
	_steps(b, 0.12)
	assert_bool(b.is_refiling()).is_false()
	assert_bool(b.due.is_on_hero(1, second)).is_true()
	assert_str(b.last_stamp.text).is_equal("DUE")


func test_a_dash_through_a_guard_moves_the_tag_and_it_hunts_the_guard() -> void:
	_load()
	var b: Ame1 = _fight(Vector2(0, 250))
	var g: Enemy = b.guards[0]
	_p1().global_position = g.global_position + Vector2(10, 0)
	# Not dashing: nothing.
	b.step(DT)
	assert_bool(b.due.is_on_hero(1, _p1().active_hero_id())).is_true()
	assert_bool(_p1().party.active_slot().dash.try_start(Vector2.RIGHT)).is_true()
	b.step(DT)
	assert_bool(b.due.is_on_guard(g.get_instance_id())).is_true()
	assert_object(b.holder_node()).is_same(g)
	# It walks at the guard now.
	var d0: float = b.global_position.distance_to(g.global_position)
	_steps(b, 0.5)
	assert_float(b.global_position.distance_to(g.global_position)).is_less(d0)


func test_a_reap_kills_the_tagged_guard_and_opens_the_3_s_filing_window() -> void:
	_load()
	var b: Ame1 = _fight(Vector2(0, 180))
	var g: Enemy = b.guards[0]
	var other: Enemy = b.guards[1]
	g.global_position = b.global_position + Vector2(50, 0)
	other.global_position = b.global_position + Vector2(-50, 0)
	b.due.dash_through(1, g.get_instance_id())
	var reaped: Array = []
	b.swept.connect(func(_h: Array[Player], r: Enemy) -> void: reaped.append(r))
	_steps(b, 0.75)
	assert_array(reaped).is_equal([g])
	assert_bool(g.alive).is_false()
	# Only the tagged guard: the other stands.
	assert_bool(other.alive).is_true()
	assert_bool(b.is_filing()).is_true()
	assert_str(b.last_stamp.text).is_equal("FILING PAPERWORK")
	# x1.5 while it files, standing still.
	var hp: float = b.health.current
	_hit(b, 10.0)
	assert_float(hp - b.health.current).is_equal_approx(15.0, 0.01)
	var at: Vector2 = b.global_position
	_steps(b, 2.9)
	assert_bool(b.is_filing()).is_true()
	assert_vector(b.global_position).is_equal(at)
	_steps(b, 0.12)
	assert_bool(b.is_filing()).is_false()
	# Filed: back to the nearest player, at x1.0.
	assert_bool(b.due.is_on_hero(1, _p1().active_hero_id())).is_true()
	hp = b.health.current
	_hit(b, 10.0)
	assert_float(hp - b.health.current).is_equal_approx(10.0, 0.01)


func test_a_tagged_guard_killed_by_a_hero_drops_the_tag_without_paperwork() -> void:
	_load()
	var b: Ame1 = _fight(Vector2(0, 180))
	var g: Enemy = b.guards[0]
	b.due.dash_through(1, g.get_instance_id())
	g.health.damage(g.health.current)
	g._die()
	assert_bool(b.due.is_held()).is_false()
	assert_bool(b.is_filing()).is_false()
	b.step(DT)
	assert_bool(b.due.is_on_hero(1, _p1().active_hero_id())).is_true()


func test_guards_top_up_every_12_s_while_fewer_than_two() -> void:
	_load()
	var b: Ame1 = _fight(Vector2(0, 180))
	var g: Enemy = b.guards[0]
	g.health.damage(g.health.current)
	g._die()
	b.tick_guards(0.0)
	assert_array(b.guards).has_size(1)
	b.tick_guards(11.9)
	assert_array(b.guards).has_size(1)
	b.tick_guards(0.1)
	assert_array(b.guards).has_size(2)
	# Full: no more, however long.
	b.tick_guards(30.0)
	assert_array(b.guards).has_size(2)


# --- wipe and win ---

func test_a_wipe_resets_the_fight_like_the_boss() -> void:
	_load()
	var b: Ame1 = _fight(Vector2(0, 60))
	var guards: Array[Enemy] = b.guards.duplicate()
	_hit(b, 50.0)
	_steps(b, 0.3)
	assert_bool(_p1().wiped.is_connected(_arena()._on_player_wiped)).is_true()
	_arena()._on_player_wiped()
	assert_bool(_arena().is_fighting()).is_false()
	assert_bool(_arena().doors_locked()).is_false()
	assert_array(_arena().boss_bars).is_empty()
	assert_bool(b.dormant).is_true()
	assert_float(b.health.current).is_equal(420.0)
	assert_vector(b.global_position).is_equal(Vector2(384, 160))
	assert_bool(b.due.is_held()).is_false()
	assert_int(b.state).is_equal(Ame1.State.CHASE)
	assert_array(b.guards).is_empty()
	await get_tree().process_frame
	for g: Enemy in guards:
		assert_bool(is_instance_valid(g)).is_false()
	# The fight can start again.
	_p1().global_position = Vector2(384, 300)
	_arena()._physics_process(DT)
	assert_bool(_arena().is_fighting()).is_true()


func test_its_death_closes_the_case_and_moves_the_quest_on() -> void:
	_load()
	var b: Ame1 = _fight(Vector2(0, 180))
	var guards: Array[Enemy] = b.guards.duplicate()
	var defeated: Array = []
	b.defeated.connect(func(id: StringName) -> void: defeated.append(id))
	_hit(b, 9999.0)
	assert_bool(b.alive).is_false()
	assert_array(defeated).is_equal([&"ame1"])
	assert_str(b.last_stamp.text).is_equal("CASE CLOSED")
	assert_bool(_arena().doors_locked()).is_false()
	assert_array(_arena().boss_bars).is_empty()
	assert_int(DeathAndTaxes.stage(_gs.data)).is_equal(DeathAndTaxes.RETURN_STAGE)
	assert_bool(_gs.data.key_items.has(DeathAndTaxes.SCYTHE)).is_true()
	# Saved; nothing paid here; the guards gone.
	var back: SaveData = SaveStore.new(_dir).read().data
	assert_int(DeathAndTaxes.stage(back)).is_equal(DeathAndTaxes.RETURN_STAGE)
	assert_int(_gs.data.wallet.cores).is_equal(0)
	await get_tree().process_frame
	for g: Enemy in guards:
		assert_bool(is_instance_valid(g)).is_false()


func test_matchups_are_even_and_it_ignores_scares_and_pending() -> void:
	_load()
	var b: Ame1 = _fight(Vector2(0, 180))
	for hero: StringName in [&"brute", &"gunslinger", &"vampire"]:
		assert_float(Tuning.matchups.get_dealt(hero, &"ame1")).is_equal(1.0)
		assert_float(Tuning.matchups.get_taken(hero, &"ame1")).is_equal(1.0)
	assert_bool(b.scare(b.global_position + Vector2(10, 0), 1.5)).is_false()
	assert_bool(b.pending_exempt()).is_true()


func test_the_live_tuning_drives_it() -> void:
	_load()
	Tuning.ame1.move_speed = 140.0
	var b: Ame1 = _fight(Vector2(0, 200))
	var y0: float = b.global_position.y
	_steps(b, 0.5)
	assert_float(b.global_position.y - y0).is_equal_approx(70.0, 3.0)
