extends GdUnitTestSuite
## Slice 4 chunk 13 (plan sections 4.5, 4.8 quest 8 and 4.9, chunk 13
## tests): *En Garde, En Gaol* in the real Tax Arena scene (24 x 16 tiles)
## with a real GameState.
##
## - Florian: in the pit with his "not now" before the Duelist (the stand-in
##   opens the quest), at the side during the bouts, gone once done.
## - The Herald calls the bouts in order; nobody talks to him mid-bout.
## - Each bout's enemies (quest enemies): the chained Tithe Twins facing one
##   way, Brother Pungent's cart round its circle (stopping when both
##   acolytes are down), Sir Brassbottom with his numbers (the chop, the
##   stuck blade at x1.5, the cleave, the stagger, knockback immunity, the
##   Duel route's salute, no scare).
## - Doors lock and the Applause Meter shows during a bout; style feeds the
##   meter; roses heal, cabbages splat; a wipe resets the bout.
## - The three routes: three bouts won (Fight), a full meter in any bout
##   (Crowd), the Right of Challenge before bout 1 (Duel, only for the
##   Duelist); all three pay the same 1 Core at Florian's return.
##
## The arena, the enemies and the player have their own physics processing
## off, so only the ticks the test drives happen. The tests that load the
## arena more than once (or take 0.2 s or more) are in
## test/slow/en_garde_slow_test.gd.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const ARENA: String = "res://scenes/regions/citadel/interiors/tax_arena.tscn"
const O := QuestStageDef.Objective
const DT: float = 1.0 / 60.0

var _dir: String
var _gs: Node
var _region: Region


func before_test() -> void:
	_dir = create_temp_dir("en_garde_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	_gs.new_game()


func after_test() -> void:
	SaveStoreTestHelper.remove_tree(_dir)
	Tuning.load_all()


# --- helpers ---

## The quest at stage index [param n] (3 = done; -1 not started), with the
## stand-in Duelist recruited unless [param duelist] is false.
func _stage(n: int, duelist: bool = true) -> void:
	if duelist:
		_gs.data.set_flag(QuestGate.standin_flag(&"duelist"), true)
	if n < 0:
		_gs.data.quests.erase(EnGarde.QUEST)
		return
	_gs.data.quests[EnGarde.QUEST] = {"stage": n, "done": n >= EnGarde.STAGE_COUNT}


## The arena at quest stage [param n], everything frozen.
func _load(n: int = EnGarde.BOUTS_STAGE, duelist: bool = true) -> Region:
	_stage(n, duelist)
	var r: Region = (load(ARENA) as PackedScene).instantiate() as Region
	r.game_state = _gs
	add_child(r)
	auto_free(r)
	_region = r
	_arena()._setup()
	_arena().set_physics_process(false)
	_florian().auto_step = false
	for p: Player in r.players():
		p.set_physics_process(false)
	return r


func _arena() -> EnGardeArena:
	return _region.get_node("EnGardeArena") as EnGardeArena


func _florian() -> Florian:
	return _region.get_node("Florian") as Florian


func _herald() -> HeraldTrumpington:
	return _region.get_node("Herald") as HeraldTrumpington


func _rulebook() -> ChallengeRulebook:
	return _region.get_node("ChallengeRulebook") as ChallengeRulebook


func _p1() -> Player:
	return _region.player(1)


## Starts the next bout through the Herald and freezes its enemies.
func _call() -> Array[Enemy]:
	assert_bool(_arena().call_bout()).is_true()
	return _freeze()


func _freeze() -> Array[Enemy]:
	for e: Enemy in _arena().foes:
		e.set_physics_process(false)
	return _arena().foes


## F1 Pretend active (session only).
func _pretend(hero: StringName) -> void:
	_gs.pretend_hero = hero
	_gs.quests.gate.pretend_hero = hero


func _hp(p: Player) -> float:
	return p.party.active_slot().health.current


func _hitbox(damage: float) -> Hitbox:
	var hb: Hitbox = auto_free(HeroKit.make_hitbox("TestHit"))
	hb.source = _p1()
	hb.source_id = &"brute"
	hb.damage = damage
	return hb


func _hit(e: Enemy, damage: float) -> void:
	e.receive_hit(_hitbox(damage))


func _kill_all() -> void:
	for e: Enemy in _arena().foes.duplicate():
		if is_instance_valid(e) and e.alive:
			_hit(e, 99999.0)


func _tick(seconds: float) -> void:
	for i: int in roundi(seconds / DT):
		_arena().tick(DT)


# --- Florian and the Herald ---

func test_before_the_duelist_florian_is_in_the_pit_saying_not_now() -> void:
	_load(-1, false)
	var f: Florian = _florian()
	assert_vector(f.global_position).is_equal(Vector2(384, 240))
	assert_bool(f.has_ladle()).is_true()
	var ctx := DialogueContext.make("brute", _gs.data)
	_gs.wire_dialogue(ctx)
	assert_str(f.title_for(ctx)).is_equal("florian_waiting")
	assert_bool(_gs.can_start_quest(EnGarde.QUEST)).is_false()


func test_the_stand_in_duelist_opens_florians_offer() -> void:
	_load(-1, true)
	var ctx := DialogueContext.make("brute", _gs.data)
	_gs.wire_dialogue(ctx)
	assert_str(_florian().title_for(ctx)).is_equal("florian")
	assert_int(_gs.quest_event(O.TALK, EnGarde.FLORIAN)).is_greater(0)
	assert_bool(EnGarde.bouts_run(_gs.data)).is_true()


func test_florian_stands_aside_for_the_bouts_and_comes_back_pardoned() -> void:
	_load()
	assert_vector(_florian().global_position).is_equal(Vector2(110, 220))
	EnGarde.pardon(_gs.quests, EnGarde.CROWD)
	_florian().tick(DT)
	assert_vector(_florian().global_position).is_equal(Vector2(384, 240))
	assert_bool(_florian().has_ladle()).is_false()


func test_once_done_florian_walks_out_and_is_gone() -> void:
	_load(EnGarde.PARDON_STAGE)
	var f: Florian = _florian()
	_gs.quest_event(O.TALK, EnGarde.FLORIAN)
	assert_bool(EnGarde.is_done(_gs.data)).is_true()
	f.tick(DT)
	assert_int(f.state).is_equal(Florian.State.WALKING_OUT)
	assert_bool(f.is_in_group(&"interactables")).is_false()
	for i: int in 300:
		f.tick(DT)
	assert_bool(f.is_gone()).is_true()
	assert_bool(f.visible).is_false()


func test_an_arena_loaded_with_the_quest_done_has_no_florian() -> void:
	_load(EnGarde.STAGE_COUNT)
	assert_bool(_florian().is_gone()).is_true()
	assert_bool(_florian().is_in_group(&"interactables")).is_false()


func test_the_herald_calls_the_next_bout_and_cannot_be_talked_to_during_it() -> void:
	_load()
	assert_str(_herald().prompt_text()).is_equal("Call the bout")
	var foes: Array[Enemy] = _call()
	assert_bool(_arena().is_fighting()).is_true()
	assert_int(_arena().bout).is_equal(EnGarde.TWINS)
	assert_int(foes.size()).is_equal(2)
	assert_object(_herald().interact(_p1())).is_null()
	assert_bool(_arena().call_bout()).is_false()
	assert_str(_arena().last_stamp.text).is_equal("BOUT ONE: THE TITHE TWINS")


# --- the bouts ---

func test_a_bout_locks_the_doors_and_shows_the_meter() -> void:
	_load()
	_call()
	assert_bool(_arena().doors_locked()).is_true()
	var hud: Node = _p1().get_node("HUD")
	assert_int(hud.find_children("*", "ApplauseHud", true, false).size()).is_equal(1)
	assert_float(_arena().meter.value).is_equal(25.0)
	_kill_all()
	_tick(DT)
	assert_bool(_arena().doors_locked()).is_false()
	await get_tree().process_frame
	assert_int(hud.find_children("*", "ApplauseHud", true, false).size()).is_equal(0)


func test_every_bout_enemy_is_a_quest_enemy() -> void:
	_load()
	for b: int in EnGarde.BOUT_COUNT:
		var foes: Array[Enemy] = _call()
		for e: Enemy in foes:
			assert_bool(e.quest_enemy).is_true()
			assert_bool(e.counts_for_loot).is_false()
			assert_bool(e.is_in_group(&"quest_enemies")).is_true()
			assert_bool(PropRules.counts(e.quest_enemy, e.counts_for_loot)).is_false()
			assert_str(String(e.quest_id)).is_equal(String(EnGarde.QUEST))
		_kill_all()
		_tick(DT)


func test_the_tithe_twins_are_chained_and_face_the_same_way() -> void:
	_load()
	var foes: Array[Enemy] = _call()
	var a: TitheTwin = foes[0] as TitheTwin
	var b: TitheTwin = foes[1] as TitheTwin
	assert_object(a).is_not_null()
	assert_object(b).is_not_null()
	assert_bool(a.lead).is_true()
	assert_object(a.partner).is_same(b)
	assert_str(String(a.enemy_id)).is_equal("shielded")
	_p1().global_position = Vector2(600, 220)
	b.global_position = a.global_position + Vector2(0, 150)
	for i: int in 30:
		a.step(DT)
		b.step(DT)
	assert_float(a.global_position.distance_to(b.global_position)).is_less_equal(TitheTwin.CHAIN_LENGTH + 1.0)
	assert_vector(b.shield.facing).is_equal_approx(a.shield.facing, Vector2(0.001, 0.001))


func test_the_twin_behind_copies_the_leads_facing_not_its_own_turn() -> void:
	_load()
	var foes: Array[Enemy] = _call()
	var a: TitheTwin = foes[0] as TitheTwin
	var b: TitheTwin = foes[1] as TitheTwin
	_p1().global_position = b.global_position + Vector2(300, 0)
	a.shield.facing = Vector2.DOWN
	b.shield.facing = Vector2.UP
	b.step(DT)
	# A plain Shielded would have turned 3 degrees from UP toward the
	# player; the twin faces the way its lead faces.
	assert_vector(b.shield.facing).is_equal_approx(Vector2.DOWN, Vector2(0.001, 0.001))


func test_a_lone_twin_fights_as_a_plain_shielded() -> void:
	_load()
	var foes: Array[Enemy] = _call()
	var a: TitheTwin = foes[0] as TitheTwin
	var b: TitheTwin = foes[1] as TitheTwin
	_hit(a, 99999.0)
	assert_object(b.live_partner()).is_null()
	# Its shield turns at the Shielded's own rate again (no longer copied).
	_p1().global_position = b.global_position + Vector2(0, 200)
	b.shield.facing = Vector2.UP
	b.step(DT)
	assert_bool(b.alive).is_true()
	assert_float(absf(rad_to_deg(b.shield.facing.angle_to(Vector2.UP)))).is_less(
		b.stats.shield_turn_rate_deg * DT + 0.01)


func test_brother_pungents_cart_rolls_round_its_circle_and_stops_without_acolytes() -> void:
	_load()
	_call()
	_kill_all()
	_tick(DT)
	var foes: Array[Enemy] = _call()
	assert_int(foes.size()).is_equal(3)
	var cart: PungentCart = _arena().cart
	assert_object(cart).is_not_null()
	assert_float(cart.radius).is_equal(80.0)
	var monk: BrotherPungent = foes[0] as BrotherPungent
	assert_object(monk).is_not_null()
	assert_object(monk.garlic_source).is_not_null()
	var start: Vector2 = monk.global_position
	assert_float(start.distance_to(_arena().pit_centre)).is_equal_approx(80.0, 0.01)
	_tick(1.0)
	var moved: Vector2 = monk.global_position
	assert_float(moved.distance_to(_arena().pit_centre)).is_equal_approx(80.0, 0.01)
	# One second at the acolytes' walking speed along the circle.
	var arc: float = absf(angle_difference((start - _arena().pit_centre).angle(),
		(moved - _arena().pit_centre).angle())) * 80.0
	assert_float(arc).is_equal_approx(Tuning.enemy(&"walker").move_speed, 0.5)
	# His cloud goes with him.
	assert_vector(monk.garlic_source.global_position).is_equal(monk.global_position)
	for e: Enemy in foes:
		if e is PungentAcolyte:
			_hit(e, 99999.0)
	assert_bool(cart.rolling()).is_false()
	var stopped: Vector2 = monk.global_position
	_tick(1.0)
	assert_vector(monk.global_position).is_equal(stopped)


func test_the_bouts_come_in_order_and_the_third_is_sir_brassbottom_with_a_bar() -> void:
	_load()
	var kinds: Array[String] = []
	for b: int in EnGarde.BOUT_COUNT:
		var foes: Array[Enemy] = _call()
		kinds.append((foes[0].get_script() as Script).get_global_name())
		if b == EnGarde.BRASSBOTTOM:
			var hud: Node = _p1().get_node("HUD")
			assert_int(hud.find_children("*", "BossBar", true, false).size()).is_equal(1)
		_kill_all()
		_tick(DT)
	assert_array(kinds).is_equal(["TitheTwin", "BrotherPungent", "SirBrassbottom"])


# --- Sir Brassbottom ---

func _champion(duel: bool = false) -> SirBrassbottom:
	_load()
	_arena().start_bout(EnGarde.BRASSBOTTOM, duel)
	_freeze()
	return _arena().champion


func test_sir_brassbottoms_numbers() -> void:
	var b: SirBrassbottom = _champion()
	assert_float(b.health.max_hp).is_equal(600.0)
	assert_float(b.stats.move_speed).is_equal(40.0)
	assert_bool(b.stats.knockback_immune).is_true()
	assert_bool(b.scare_immune()).is_true()
	assert_bool(b.pending_exempt()).is_true()
	assert_bool(b.duel).is_false()
	for hero: StringName in [&"brute", &"gunslinger", &"vampire"]:
		assert_float(Tuning.matchups.get_dealt(hero, &"brassbottom")).is_equal(1.0)
		assert_float(Tuning.matchups.get_taken(hero, &"brassbottom")).is_equal(1.0)


func test_the_chop_hits_the_line_for_30_then_the_blade_sticks_at_x1_5() -> void:
	var b: SirBrassbottom = _champion()
	_p1().global_position = b.global_position + Vector2(0, 90)
	var hp: float = _hp(_p1())
	b.step(DT)
	assert_bool(b.rhythm.is_winding_up()).is_true()
	assert_int(b.rhythm.attack).is_equal(BrassbottomCycle.Attack.CHOP)
	for i: int in 59:
		b.step(DT)
	assert_float(_hp(_p1())).is_equal(hp)
	b.step(DT)
	assert_float(_hp(_p1())).is_equal(hp - 30.0)
	assert_bool(b.is_stuck()).is_true()
	var before: float = b.health.current
	_hit(b, 10.0)
	assert_float(before - b.health.current).is_equal_approx(15.0, 0.001)
	for i: int in 90:
		b.step(DT)
	assert_bool(b.is_stuck()).is_false()
	before = b.health.current
	_hit(b, 10.0)
	assert_float(before - b.health.current).is_equal_approx(10.0, 0.001)


func test_the_chop_misses_a_player_off_its_line() -> void:
	var b: SirBrassbottom = _champion()
	_p1().global_position = b.global_position + Vector2(0, 90)
	b.step(DT)
	_p1().global_position = b.global_position + Vector2(60, 90)
	var hp: float = _hp(_p1())
	for i: int in 60:
		b.step(DT)
	assert_float(_hp(_p1())).is_equal(hp)


func test_the_cleave_hits_20_in_its_half_circle_and_not_behind() -> void:
	var b: SirBrassbottom = _champion()
	b.rhythm.index = 1
	_p1().global_position = b.global_position + Vector2(0, 60)
	var hp: float = _hp(_p1())
	b.step(DT)
	assert_int(b.rhythm.attack).is_equal(BrassbottomCycle.Attack.CLEAVE)
	for i: int in 48:
		b.step(DT)
	assert_float(_hp(_p1())).is_equal(hp - 20.0)
	assert_bool(b.hits(BrassbottomCycle.Attack.CLEAVE, b.global_position + Vector2(0, -60))).is_false()
	assert_bool(b.hits(BrassbottomCycle.Attack.CLEAVE, b.global_position + Vector2(95, 5))).is_true()
	assert_bool(b.hits(BrassbottomCycle.Attack.CLEAVE, b.global_position + Vector2(0, 110))).is_false()


func test_the_charged_shockwave_staggers_him_and_nothing_knocks_him_back() -> void:
	var b: SirBrassbottom = _champion()
	_p1().global_position = b.global_position + Vector2(0, 90)
	b.step(DT)
	var hb: Hitbox = _hitbox(5.0)
	hb.staggers = true
	hb.knockback = 400.0
	var at: Vector2 = b.global_position
	b.receive_hit(hb)
	assert_bool(b.is_staggered()).is_true()
	assert_bool(b.rhythm.is_winding_up()).is_false()
	assert_str(b.last_stamp.text).is_equal("STAGGER")
	for i: int in 30:
		b.step(DT)
	assert_vector(b.global_position).is_equal(at)
	for i: int in 61:
		b.step(DT)
	assert_bool(b.is_staggered()).is_false()


func test_on_the_duel_route_he_salutes_before_every_attack() -> void:
	var b: SirBrassbottom = _champion(true)
	assert_bool(b.duel).is_true()
	_p1().global_position = b.global_position + Vector2(0, 90)
	var hp: float = _hp(_p1())
	b.step(DT)
	assert_bool(b.is_saluting()).is_true()
	assert_str(b.last_stamp.text).is_equal("*salutes*")
	for i: int in 95:
		b.step(DT)
	assert_float(_hp(_p1())).is_equal(hp)
	b.step(DT)
	assert_float(_hp(_p1())).is_equal(hp - 30.0)


# --- the meter ---

func test_kills_and_finishers_feed_the_meter() -> void:
	_load()
	var foes: Array[Enemy] = _call()
	_hit(foes[0], 99999.0)
	assert_float(_arena().meter.value).is_equal(29.0)
	var hb: Hitbox = _hitbox(99999.0)
	hb.finisher = true
	foes[1].receive_hit(hb)
	assert_float(_arena().meter.value).is_equal(43.0)


func test_a_bleed_kill_after_a_finisher_is_a_plain_kill() -> void:
	_load()
	var foes: Array[Enemy] = _call()
	var e: Enemy = foes[0]
	var hb: Hitbox = _hitbox(0.0)
	hb.finisher = true
	e.receive_hit(hb)
	assert_bool(e.last_hit_finisher).is_true()
	e.health.current = 1.0
	var before: float = _arena().meter.value
	e.add_bleed(1, Tuning.heroes[&"vampire"] as HeroStats, _p1(), &"vampire")
	for i: int in 600:
		if not e.alive:
			break
		e.tick_bleed(DT)
	assert_bool(e.alive).is_false()
	assert_bool(e.last_hit_finisher).is_false()
	assert_float(_arena().meter.value - before).is_equal(4.0)


func test_a_ricochet_chain_of_three_feeds_the_meter_once() -> void:
	_load()
	_call()
	_kill_all()
	_tick(DT)
	var foes: Array[Enemy] = _call()
	var shot: Projectile = auto_free((load("res://scenes/projectile.tscn") as PackedScene).instantiate())
	shot.source = _p1()
	shot.source_id = &"gunslinger"
	shot.damage = 1.0
	shot.chain = RicochetChain.new(1.0, 3, 1.0)
	var before: float = _arena().meter.value
	for i: int in 3:
		shot.chain.record_hit(foes[i].get_instance_id())
		foes[i].receive_hit(shot)
	assert_float(_arena().meter.value - before).is_equal(8.0)


func test_taking_damage_starts_the_no_hit_streak_over() -> void:
	_load()
	_call()
	_tick(9.0)
	_p1().take_damage(1.0)
	assert_float(_arena().meter.since_hurt).is_equal(0.0)


func test_roses_heal_ten_and_cabbages_only_splat() -> void:
	_load()
	_call()
	var p: Player = _p1()
	p.take_damage(30.0)
	var hp: float = _hp(p)
	var at: Vector2 = _arena().throw(ApplauseMeter.Throw.ROSE)
	assert_bool(_arena().throw_rect.grow(0.5).has_point(at)).is_true()
	assert_float(at.distance_to(p.global_position)).is_less_equal(200.0 + 1.0)
	p.global_position = at
	_arena().tick(DT)
	assert_float(_hp(p)).is_equal(hp + 10.0)
	assert_array(_arena().roses).is_empty()
	hp = _hp(p)
	var splat: Vector2 = _arena().throw(ApplauseMeter.Throw.CABBAGE)
	assert_str(_arena().last_stamp.text).is_equal("SPLAT!")
	p.global_position = splat
	_arena().tick(DT)
	assert_float(_hp(p)).is_equal(hp)


func test_the_nobles_throw_as_the_meter_says() -> void:
	_load()
	_call()
	var thrown: Array = []
	_arena().thrown.connect(func(kind: int, _at: Vector2) -> void: thrown.append(kind))
	_arena().meter.value = 70.0
	for i: int in 360:
		_arena().meter.dealt()
		_arena().tick(DT)
	assert_array(thrown).is_equal([ApplauseMeter.Throw.ROSE])


# --- the routes ---

func test_the_fight_route_three_bouts_won_pardon_him() -> void:
	_load()
	var routes: Array = []
	_arena().pardoned.connect(func(r: StringName) -> void: routes.append(r))
	for b: int in EnGarde.BOUT_COUNT:
		_call()
		_kill_all()
		_tick(DT)
		assert_int(EnGarde.bouts_won(_gs.data)).is_equal(b + 1)
		assert_str(_arena().last_stamp.text).is_equal("PARDONED!" if b == 2 else "BOUT WON!")
	assert_array(routes).is_equal([EnGarde.FIGHT])
	assert_int(EnGarde.stage(_gs.data)).is_equal(EnGarde.PARDON_STAGE)
	assert_bool(_gs.store.read().data.flag(EnGarde.PARDONED)).is_true()


func test_the_right_of_challenge_is_only_for_the_duelist_before_bout_one() -> void:
	_load()
	var book: ChallengeRulebook = _rulebook()
	assert_bool(book.is_in_group(&"hero_standin")).is_true()
	assert_bool(book.is_open()).is_true()
	assert_bool(book.interact(_p1())).is_false()
	assert_str(book.last_stamp.text).is_equal("DUELISTS ONLY")
	assert_bool(_arena().is_fighting()).is_false()
	_pretend(&"duelist")
	assert_bool(book.interact(_p1())).is_true()
	_freeze()
	assert_bool(_arena().duel).is_true()
	assert_object(_arena().champion).is_not_null()
	assert_bool(_arena().champion.duel).is_true()
	assert_bool(book.is_open()).is_false()
	_pretend(&"")


func test_the_rulebook_shuts_once_a_bout_is_won() -> void:
	_load()
	_call()
	_kill_all()
	_tick(DT)
	_pretend(&"duelist")
	assert_bool(_rulebook().is_open()).is_false()
	assert_bool(_rulebook().interact(_p1())).is_false()
	_pretend(&"")


func test_the_duel_route_pardons_him_when_brassbottom_falls() -> void:
	_load()
	_pretend(&"duelist")
	_rulebook().interact(_p1())
	_pretend(&"")
	_freeze()
	_kill_all()
	_tick(DT)
	assert_str(String(EnGarde.route(_gs.data))).is_equal("duel")
	assert_int(EnGarde.stage(_gs.data)).is_equal(EnGarde.PARDON_STAGE)
	assert_int(EnGarde.bouts_won(_gs.data)).is_equal(0)


