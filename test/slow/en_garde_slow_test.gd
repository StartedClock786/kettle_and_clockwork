extends GdUnitTestSuite
## The slow half of test/scene/en_garde_test.gd (0.2 s or more each).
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
## off, so only the ticks the test drives happen.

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


# --- slow cases ---

func test_the_tax_arena_is_an_arena_of_about_24_by_16_tiles() -> void:
	_load(-1)
	assert_int(_region.cols).is_equal(24)
	assert_int(_region.rows).is_equal(16)
	assert_bool(_arena().doors_locked()).is_false()


func test_the_herald_calls_nothing_outside_the_bouts_stage() -> void:
	_load(-1)
	assert_bool(_arena().can_call()).is_false()
	assert_bool(_arena().call_bout()).is_false()
	assert_str(_herald().prompt_text()).is_equal("Talk")
	_region.free()
	_load(EnGarde.PARDON_STAGE)
	assert_bool(_arena().call_bout()).is_false()


func test_a_wipe_resets_the_bout_but_keeps_the_bouts_won() -> void:
	_load()
	_call()
	_kill_all()
	_tick(DT)
	_call()
	_arena().meter.value = 80.0
	# The real signal also sends the party to a Campfire (the region's own
	# wipe), which would outlive the test: check the wiring, call the arena's.
	assert_bool(_p1().wiped.is_connected(_arena()._on_player_wiped)).is_true()
	_arena()._on_player_wiped()
	assert_bool(_arena().is_fighting()).is_false()
	assert_bool(_arena().doors_locked()).is_false()
	assert_array(_arena().foes).is_empty()
	assert_object(_arena().cart).is_null()
	assert_float(_arena().meter.value).is_equal(25.0)
	assert_int(EnGarde.bouts_won(_gs.data)).is_equal(1)
	assert_int(EnGarde.next_bout(_gs.data)).is_equal(EnGarde.PUNGENT)


func test_a_full_meter_pardons_him_in_any_bout() -> void:
	for won: int in EnGarde.BOUT_COUNT:
		if _region != null and is_instance_valid(_region):
			_region.free()
		_gs.data.set_counter(EnGarde.BOUTS, won)
		_load()
		var foes: Array[Enemy] = _call()
		assert_int(_arena().bout).is_equal(won)
		_arena().meter.value = 99.0
		_hit(foes[0], 99999.0)
		_arena().tick(DT)
		assert_bool(_arena().is_fighting()).is_false()
		assert_str(String(EnGarde.route(_gs.data))).is_equal("crowd")
		assert_int(EnGarde.stage(_gs.data)).is_equal(EnGarde.PARDON_STAGE)
		assert_str(_arena().last_stamp.text).is_equal("POINTE! POINTE! POINTE!")
		assert_array(_arena().foes).is_empty()
		assert_bool(_arena().can_call()).is_false()
		_gs.data.quests[EnGarde.QUEST] = {"stage": EnGarde.BOUTS_STAGE, "done": false}
		for r: StringName in EnGarde.ROUTES:
			_gs.data.set_flag(EnGarde.route_flag(r), false)
		_gs.data.set_flag(EnGarde.PARDONED, false)


func test_the_three_routes_pay_the_same_core_at_florians_return() -> void:
	for route: StringName in EnGarde.ROUTES:
		if _region != null and is_instance_valid(_region):
			_region.free()
		_gs.new_game()
		_load()
		var cores: int = _gs.wallet().cores
		match route:
			EnGarde.FIGHT:
				for b: int in EnGarde.BOUT_COUNT:
					_call()
					_kill_all()
					_tick(DT)
			EnGarde.CROWD:
				_call()
				_arena().meter.value = 100.0
				_arena().tick(DT)
			EnGarde.DUEL:
				_arena().invoke_challenge()
				_freeze()
				_kill_all()
				_tick(DT)
		assert_int(EnGarde.stage(_gs.data)).override_failure_message(String(route)) \
			.is_equal(EnGarde.PARDON_STAGE)
		assert_int(_gs.wallet().cores).is_equal(cores)
		_gs.quest_event(O.TALK, EnGarde.FLORIAN)
		assert_int(_gs.wallet().cores).override_failure_message(String(route)).is_equal(cores + 1)
		assert_bool(EnGarde.is_done(_gs.data)).is_true()
