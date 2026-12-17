extends GdUnitTestSuite
## Slice 4 chunk 10 (plan section 4.8 quest 5, chunk 10 tests): *Death and
## Taxes*' yard in a small hand-built region (a [PendingZone] with two
## [CoffinCart]s and its ledge, the stage's [PendingSquad], a LootDirector
## and the [Reaper]), so no test depends on the Citadel's layout. Covered:
## pending only inside the zone and only during stage 2 (index 1), never for
## a boss; untargetable but knockable (a Heavy too), no damage while slumped;
## standing at 50% after 4.0 s; a cart or the ledge finishes it for good
## (and a counted kill still counts); the stage ending finishes the slumped;
## a bleed kill goes pending too; the squad (four scarfed quest enemies,
## only during the stage, a CLEAR once all four are finished, counting
## nothing); the Reaper by day, with his scythe once AME-1 is beaten.
##
## Every test uses its own GameState on a temporary save directory. Enemies
## and players have their own physics off; the test drives the ticks.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const WALKER: String = "res://scenes/walker.tscn"
const HEAVY: String = "res://scenes/heavy.tscn"
const DT: float = 1.0 / 60.0
## The zone: from (32, 32), 600 x 300; the ledge at y 332.
const ZONE_AT: Vector2 = Vector2(32, 32)
const ZONE_SIZE: Vector2 = Vector2(600, 300)
const CART_A: Vector2 = Vector2(132, 132)
const CART_B: Vector2 = Vector2(532, 132)

var _dir: String
var _gs: Node
var _region: Region
var _zone: PendingZone
var _squad: PendingSquad
var _reaper: Reaper


func before_test() -> void:
	_dir = create_temp_dir("death_taxes_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	_gs.new_game()


func after_test() -> void:
	SaveStoreTestHelper.remove_tree(_dir)
	Tuning.load_all()


# --- helpers ---

## A 30 x 16 tile region "citadel" with the zone, its carts, the squad (at
## (400, 200)), a LootDirector and the Reaper (at (800, 400)).
func _build() -> Region:
	var r := Region.new()
	r.name = "Citadel"
	r.region_id = &"citadel"
	r.is_combat_region = true
	r.cols = 30
	r.rows = 16
	r.game_state = _gs
	var ground := TileMapLayer.new()
	ground.name = "Ground"
	r.add_child(ground)
	var director := LootDirector.new()
	director.name = "LootDirector"
	director.auto_step = false
	r.add_child(director)
	_zone = PendingZone.new()
	_zone.name = "PendingZone"
	_zone.position = ZONE_AT
	_zone.size = ZONE_SIZE
	_zone.ledge_y = ZONE_SIZE.y
	for at: Vector2 in [CART_A, CART_B]:
		var cart := CoffinCart.new()
		cart.position = at - ZONE_AT
		_zone.add_child(cart)
	r.add_child(_zone)
	_squad = PendingSquad.new()
	_squad.name = "PendingSquad"
	_squad.position = Vector2(400, 200)
	_squad.set_physics_process(false)
	r.add_child(_squad)
	_reaper = Reaper.new()
	_reaper.name = "Reaper"
	_reaper.position = Vector2(800, 400)
	var po := PhaseOnly.new()
	po.name = "PhaseOnly"
	po.when = DayPhase.Show.DAY
	_reaper.add_child(po)
	r.add_child(_reaper)
	add_child(r)
	auto_free(r)
	_region = r
	for p: Player in r.players():
		p.position = Vector2(320, 360)
		p.set_physics_process(false)
	return r


## The quest at stage index [param n] (4 = done).
func _stage(n: int) -> void:
	_gs.data.quests[DeathAndTaxes.QUEST] = {"stage": n, "done": n >= DeathAndTaxes.STAGE_COUNT}


func _enemy(scene: String, at: Vector2, n: String = "Walker") -> Enemy:
	var e: Enemy = (load(scene) as PackedScene).instantiate() as Enemy
	e.name = n
	_region.add_child(e)
	e.global_position = at
	e.set_physics_process(false)
	return e


## A hero hit from [param from] for [param damage] with [param knockback].
func _hit(e: Enemy, damage: float, knockback: float = 0.0, from: Vector2 = Vector2.INF) -> void:
	var hb: Hitbox = auto_free(HeroKit.make_hitbox("TestHit"))
	var src := Node2D.new()
	_region.add_child(src)
	auto_free(src)
	src.global_position = from if from != Vector2.INF else e.global_position + Vector2(-40, 0)
	hb.source = src
	hb.source_id = &"brute"
	hb.damage = damage
	hb.knockback = knockback
	e.receive_hit(hb)


func _settle() -> void:
	await get_tree().process_frame
	await get_tree().process_frame


func _ticks(e: Enemy, n: int) -> void:
	for i: int in n:
		e.process_tick(DT)


# --- the pending rule ---

func test_an_enemy_at_zero_hp_in_the_zone_goes_pending_during_the_stage() -> void:
	_build()
	_stage(DeathAndTaxes.PENDING_STAGE)
	await _settle()
	var e: Enemy = _enemy(WALKER, Vector2(300, 200))
	var died: Array = []
	e.died.connect(func(x: Enemy) -> void: died.append(x))
	_hit(e, 999.0)
	assert_bool(e.alive).is_true()
	assert_bool(e.is_pending()).is_true()
	assert_bool(e.is_targetable()).is_false()
	assert_bool(e.target_info().targetable).is_false()
	assert_array(died).is_empty()
	assert_float(e.health.current).is_equal(0.0)
	assert_object(e.pending_zone).is_same(_zone)


func test_outside_the_zone_or_the_stage_enemies_die_normally() -> void:
	_build()
	await _settle()
	for n: int in [-1, DeathAndTaxes.LAID_OFF_STAGE, DeathAndTaxes.AME1_STAGE,
			DeathAndTaxes.RETURN_STAGE, DeathAndTaxes.STAGE_COUNT]:
		if n >= 0:
			_stage(n)
		var inside: Enemy = _enemy(WALKER, Vector2(300, 200))
		_hit(inside, 999.0)
		assert_bool(inside.alive).override_failure_message("stage %d" % n).is_false()
	_stage(DeathAndTaxes.PENDING_STAGE)
	var outside: Enemy = _enemy(WALKER, Vector2(800, 200))
	_hit(outside, 999.0)
	assert_bool(outside.alive).is_false()
	assert_bool(outside.is_pending()).is_false()


func test_a_boss_never_goes_pending() -> void:
	_build()
	_stage(DeathAndTaxes.PENDING_STAGE)
	await _settle()
	var e: Enemy = _enemy(WALKER, Vector2(300, 200))
	e.add_to_group(&"bosses")
	_hit(e, 999.0)
	assert_bool(e.alive).is_false()


func test_a_pending_enemy_stands_at_half_hp_after_4_s() -> void:
	_build()
	_stage(DeathAndTaxes.PENDING_STAGE)
	await _settle()
	var e: Enemy = _enemy(WALKER, Vector2(300, 200))
	var stood: Array = []
	e.stood_up.connect(func(x: Enemy) -> void: stood.append(x))
	_hit(e, 999.0)
	_ticks(e, 239)
	assert_bool(e.is_pending()).is_true()
	assert_array(stood).is_empty()
	_ticks(e, 1)
	assert_bool(e.is_pending()).is_false()
	assert_bool(e.alive).is_true()
	assert_bool(e.is_targetable()).is_true()
	assert_float(e.health.current).is_equal(e.health.max_hp * 0.5)
	assert_array(stood).has_size(1)
	# It fights on, and at 0 HP again it slumps again.
	_hit(e, 999.0)
	assert_bool(e.is_pending()).is_true()


func test_the_pending_time_and_share_are_live_tuning() -> void:
	_build()
	_stage(DeathAndTaxes.PENDING_STAGE)
	await _settle()
	Tuning.quest_minigames.pending_time = 1.0
	Tuning.quest_minigames.pending_stand_hp = 0.25
	var e: Enemy = _enemy(WALKER, Vector2(300, 200))
	_hit(e, 999.0)
	_ticks(e, 60)
	assert_bool(e.is_pending()).is_false()
	assert_float(e.health.current).is_equal(e.health.max_hp * 0.25)


func test_a_pending_enemy_takes_no_damage_and_does_not_attack() -> void:
	_build()
	_stage(DeathAndTaxes.PENDING_STAGE)
	await _settle()
	var e: Enemy = _enemy(WALKER, Vector2(300, 200))
	_hit(e, 999.0)
	var at: Vector2 = e.global_position
	_hit(e, 50.0)
	assert_float(e.health.current).is_equal(0.0)
	assert_bool(e.is_pending()).is_true()
	# A player right next to it: it neither walks nor winds up.
	_region.player(1).global_position = e.global_position + Vector2(20, 0)
	_ticks(e, 30)
	assert_vector(e.global_position).is_equal(at)
	assert_int(e.cycle.state).is_equal(MeleeCycle.State.CHASE)
	# A flare's scare does nothing to it.
	assert_bool(e.scare(e.global_position + Vector2(10, 0), 1.5)).is_false()


func test_a_hit_with_knockback_pushes_a_pending_enemy_even_a_heavy() -> void:
	_build()
	_stage(DeathAndTaxes.PENDING_STAGE)
	await _settle()
	for scene: String in [WALKER, HEAVY]:
		var e: Enemy = _enemy(scene, Vector2(300, 200), scene.get_file())
		e.health.damage(e.health.current)
		e.go_pending(_zone)
		var at: Vector2 = e.global_position
		_hit(e, 10.0, 400.0, at + Vector2(-40, 0))
		_ticks(e, 6)
		assert_float(e.global_position.x).override_failure_message(scene).is_greater(at.x + 20.0)
		assert_float(e.health.current).is_equal(0.0)


func test_knocked_into_a_cart_it_is_finished_for_good() -> void:
	_build()
	_stage(DeathAndTaxes.PENDING_STAGE)
	await _settle()
	var e: Enemy = _enemy(WALKER, CART_A + Vector2(60, 0))
	var died: Array = []
	e.died.connect(func(x: Enemy) -> void: died.append(x))
	var k: int = _gs.region(&"citadel").kill_count
	_hit(e, 999.0)
	# A shove from the east rolls it west into the cart.
	_hit(e, 1.0, 400.0, e.global_position + Vector2(40, 0))
	for i: int in 30:
		if not e.alive:
			break
		e.process_tick(DT)
	assert_bool(e.alive).is_false()
	assert_array(died).has_size(1)
	assert_str(_zone.last_stamp.text).is_equal("BOXED")
	# A counted enemy finished in the yard still counts.
	assert_int(_gs.region(&"citadel").kill_count).is_equal(k + 1)


func test_a_cart_only_takes_it_within_its_radius() -> void:
	_build()
	_stage(DeathAndTaxes.PENDING_STAGE)
	await _settle()
	var e: Enemy = _enemy(WALKER, CART_B + Vector2(33, 0))
	_hit(e, 999.0)
	e.process_tick(DT)
	assert_bool(e.alive).is_true()
	e.global_position = CART_B + Vector2(32, 0)
	e.process_tick(DT)
	assert_bool(e.alive).is_false()


func test_over_the_ledge_it_is_finished_for_good() -> void:
	_build()
	_stage(DeathAndTaxes.PENDING_STAGE)
	await _settle()
	var ledge: float = ZONE_AT.y + ZONE_SIZE.y
	var e: Enemy = _enemy(WALKER, Vector2(400, ledge - 25.0))
	_hit(e, 999.0)
	e.process_tick(DT)
	assert_bool(e.alive).is_true()
	e.global_position = Vector2(400, ledge - 24.0)
	e.process_tick(DT)
	assert_bool(e.alive).is_false()
	assert_str(_zone.last_stamp.text).is_equal("OVER THE EDGE")


func test_when_the_stage_ends_the_slumped_are_finished() -> void:
	_build()
	_stage(DeathAndTaxes.PENDING_STAGE)
	await _settle()
	var e: Enemy = _enemy(WALKER, Vector2(300, 200))
	_hit(e, 999.0)
	assert_bool(e.is_pending()).is_true()
	_stage(DeathAndTaxes.AME1_STAGE)
	e.process_tick(DT)
	assert_bool(e.alive).is_false()


func test_a_bleed_kill_in_the_zone_goes_pending() -> void:
	_build()
	_stage(DeathAndTaxes.PENDING_STAGE)
	await _settle()
	var e: Enemy = _enemy(WALKER, Vector2(300, 200))
	e.add_bleed(1, Tuning.hero(&"vampire"), _region.player(1), &"vampire")
	e.health.damage(e.health.current - 0.1)
	for i: int in 240:
		if e.is_pending() or not e.alive:
			break
		e.tick_bleed(DT)
	assert_bool(e.alive).is_true()
	assert_bool(e.is_pending()).is_true()
	assert_int(e.bleed_stacks()).is_equal(0)


func test_the_zone_draws_only_while_the_stage_runs() -> void:
	_build()
	await _settle()
	assert_bool(_zone.is_active()).is_false()
	_stage(DeathAndTaxes.PENDING_STAGE)
	assert_bool(_zone.is_active()).is_true()
	assert_bool(_zone.contains(ZONE_AT + Vector2(1, 1))).is_true()
	assert_bool(_zone.contains(ZONE_AT + ZONE_SIZE + Vector2(1, 1))).is_false()
	assert_array(_zone.cart_points()).is_equal([CART_A, CART_B])


# --- the squad ---

func test_the_squad_stands_only_while_the_stage_runs() -> void:
	_build()
	await _settle()
	assert_array(_squad.refresh()).is_empty()
	_stage(DeathAndTaxes.PENDING_STAGE)
	var members: Array[Enemy] = _squad.refresh()
	assert_array(members).has_size(4)
	for e: Enemy in members:
		assert_str(String(e.enemy_id)).is_equal("walker")
		assert_bool(e.quest_enemy).is_true()
		assert_str(String(e.quest_id)).is_equal(String(DeathAndTaxes.QUEST))
		assert_int(e.quest_stage).is_equal(DeathAndTaxes.PENDING_STAGE)
		assert_bool(e.scarf).is_true()
		assert_bool(e.counts_for_loot).is_false()
		assert_bool(e.dormant).is_false()
	# Placed once: a second refresh adds none.
	assert_array(_squad.refresh()).has_size(4)
	# The stage over: they go.
	_stage(DeathAndTaxes.AME1_STAGE)
	assert_array(_squad.refresh()).is_empty()
	await _settle()
	for e: Enemy in members:
		assert_bool(is_instance_valid(e)).is_false()


func test_finishing_all_four_clears_the_stage_and_counts_nothing() -> void:
	_build()
	_gs.quests.notify(QuestStageDef.Objective.TALK, DeathAndTaxes.REAPER)
	await _settle()
	assert_int(DeathAndTaxes.stage(_gs.data)).is_equal(DeathAndTaxes.PENDING_STAGE)
	var members: Array[Enemy] = _squad.refresh().duplicate()
	for e: Enemy in members:
		e.set_physics_process(false)
	var k: int = _gs.region(&"citadel").kill_count
	for i: int in members.size():
		var e: Enemy = members[i]
		_hit(e, 999.0)
		assert_bool(e.is_pending()).is_true()
		e.global_position = CART_A
		e.process_tick(DT)
		assert_bool(e.alive).is_false()
		var expected: int = DeathAndTaxes.PENDING_STAGE if i < 3 else DeathAndTaxes.AME1_STAGE
		assert_int(DeathAndTaxes.stage(_gs.data)).override_failure_message("after %d" % (i + 1)) \
			.is_equal(expected)
	assert_bool(_squad.cleared).is_true()
	assert_int(_gs.region(&"citadel").kill_count).is_equal(k)
	# Saved.
	var back: SaveData = SaveStore.new(_dir).read().data
	assert_int(DeathAndTaxes.stage(back)).is_equal(DeathAndTaxes.AME1_STAGE)
	# Not placed again.
	assert_array(_squad.refresh()).is_empty()


# --- the Reaper ---

func test_the_reaper_sits_by_day_only() -> void:
	_build()
	await _settle()
	assert_bool(_reaper.visible).is_true()
	assert_str(String(_reaper.npc_id)).is_equal("reaper")
	_gs.set_phase(SaveData.PHASE_NIGHT)
	assert_bool(_reaper.visible).is_false()
	_gs.set_phase(SaveData.PHASE_DAY)
	assert_bool(_reaper.visible).is_true()


func test_the_reaper_has_his_scythe_once_ame1_is_beaten() -> void:
	_build()
	await _settle()
	for n: int in [-1, DeathAndTaxes.LAID_OFF_STAGE, DeathAndTaxes.PENDING_STAGE,
			DeathAndTaxes.AME1_STAGE]:
		if n >= 0:
			_stage(n)
		assert_bool(_reaper.has_scythe()).override_failure_message("stage %d" % n).is_false()
	_stage(DeathAndTaxes.RETURN_STAGE)
	assert_bool(_reaper.has_scythe()).is_true()
	_stage(DeathAndTaxes.STAGE_COUNT)
	assert_bool(_reaper.has_scythe()).is_true()


func test_talking_to_the_reaper_is_his_talk_event() -> void:
	_build()
	await _settle()
	_reaper.talked.emit(_reaper.npc_id, _region.player(1))
	assert_int(DeathAndTaxes.stage(_gs.data)).is_equal(DeathAndTaxes.PENDING_STAGE)
