extends GdUnitTestSuite
## Slice 4 chunk 11 (plan section 4.8 quest 6 and 4.9, chunk 11 tests): *The
## Glorious Heritage Tour* in a small hand-built region (the city's
## [Dossie], a twin, the four stops' [TourProp]s), so no test depends on the
## Citadel's layout. Covered: Dossie at her post by day before the tour,
## both phases during it; she walks the current stop's leg at the follow
## speed, waits while the nearest player is beyond 400 px and resumes, and
## starts the next leg where she stands; a plaque needs its exhibit first;
## one ambush (three Brass Shield-Guards, quest enemies counting nothing)
## per chalked plaque, and none again; the guards walk only toward their
## plaque and always face the nearest player; she is never hurt; a twin
## stands at its stop only and walks out after its plaque; both endings
## place her correctly.
##
## Every test uses its own GameState on a temporary save directory. Enemies
## and players have their own physics off; the test drives the ticks.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const DT: float = 1.0 / 60.0
## Where each stop's props stand in this test region (exhibit, plaque).
const PROPS: Array = [
	[Vector2(100, 100), Vector2(160, 100)],
	[Vector2(100, 200), Vector2(160, 200)],
	[Vector2(100, 300), Vector2(160, 300)],
	[Vector2(100, 400), Vector2(160, 400)],
]
const AMBUSH: Vector2 = Vector2(300, 0)

var _dir: String
var _gs: Node
var _region: Region
var _dossie: Dossie
var _twin: Dossie
var _exhibits: Array[TourProp] = []
var _plaques: Array[TourProp] = []


func before_test() -> void:
	_dir = create_temp_dir("heritage_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	_gs.new_game()


func after_test() -> void:
	SaveStoreTestHelper.remove_tree(_dir)
	Tuning.load_all()


# --- helpers ---

## A 30 x 16 tile region "citadel" with the city's Dossie (with her day
## PhaseOnly), a twin for stop 1 at (600, 200) leaving by (600, 480), the
## four stops' exhibit and plaque, and a LootDirector.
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
	_dossie = Dossie.new()
	_dossie.name = "Dossie"
	_dossie.auto_step = false
	var po := PhaseOnly.new()
	po.name = "PhaseOnly"
	po.when = DayPhase.Show.DAY
	_dossie.add_child(po)
	r.add_child(_dossie)
	_twin = Dossie.new()
	_twin.name = "Twin"
	_twin.stop = HeritageTour.HALL_OF_SMILES
	_twin.exit_at = Vector2(600, 480)
	_twin.position = Vector2(600, 200)
	_twin.auto_step = false
	r.add_child(_twin)
	_exhibits = []
	_plaques = []
	for stop: int in 4:
		var ex := TourProp.new()
		ex.name = "Exhibit%d" % stop
		ex.kind = TourProp.Kind.EXHIBIT
		ex.stop = stop
		ex.position = PROPS[stop][0]
		r.add_child(ex)
		_exhibits.append(ex)
		var pl := TourProp.new()
		pl.name = "Plaque%d" % stop
		pl.kind = TourProp.Kind.PLAQUE
		pl.stop = stop
		pl.ambush_offset = AMBUSH
		pl.position = PROPS[stop][1]
		r.add_child(pl)
		_plaques.append(pl)
	add_child(r)
	auto_free(r)
	_region = r
	for p: Player in r.players():
		p.position = Vector2(320, 360)
		p.set_physics_process(false)
	return r


func _settle() -> void:
	await get_tree().process_frame
	await get_tree().process_frame


func _p() -> Player:
	return _region.player(1)


## The quest started (Dossie's first talk).
func _start() -> void:
	_gs.quests.notify(QuestStageDef.Objective.TALK, HeritageTour.DOSSIE)


## The guards in the region.
func _guards() -> Array[BrassShieldGuard]:
	var out: Array[BrassShieldGuard] = []
	for n: Node in _region.get_children():
		if n is BrassShieldGuard and not n.is_queued_for_deletion():
			out.append(n as BrassShieldGuard)
	return out


## Ticks the city's Dossie [param seconds], the player kept [param gap] px
## from her (east) every tick.
func _walk(seconds: float, gap: float = 50.0) -> void:
	for i: int in int(round(seconds / DT)):
		_p().global_position = _dossie.global_position + Vector2(gap, 0)
		_dossie.tick(DT)


func _done(option: StringName) -> void:
	_gs.data.quests[HeritageTour.QUEST] = {"stage": HeritageTour.STAGE_COUNT, "done": true}
	_gs.data.set_counter(HeritageTour.PLAQUES, 4)
	_gs.data.set_counter(HeritageTour.EXHIBITS, 4)
	_gs.data.set_flag(QuestRules.choice_flag(HeritageTour.QUEST, option), true)


# --- Dossie ---

func test_before_the_tour_she_stands_at_her_post_by_day_only() -> void:
	_build()
	await _settle()
	assert_vector(_dossie.global_position).is_equal(HeritageTour.START)
	assert_str(String(_dossie.npc_id)).is_equal("dossie")
	assert_bool(_dossie.is_present()).is_true()
	assert_bool(_dossie.visible).is_true()
	_gs.set_phase(SaveData.PHASE_NIGHT)
	assert_bool(_dossie.visible).is_false()
	_gs.set_phase(SaveData.PHASE_DAY)
	_walk(1.0)
	assert_vector(_dossie.global_position).is_equal(HeritageTour.START)


func test_during_the_tour_she_keeps_both_phases() -> void:
	_build()
	await _settle()
	_start()
	_dossie.tick(DT)
	_gs.set_phase(SaveData.PHASE_NIGHT)
	assert_bool(_dossie.visible).is_true()
	assert_int(PhaseOnly.of(_dossie).when).is_equal(DayPhase.Show.BOTH)


func test_she_walks_the_leg_at_the_follow_speed_and_arrives() -> void:
	_build()
	await _settle()
	_start()
	_walk(0.5)
	var leg: PackedVector2Array = HeritageTour.leg(HeritageTour.FOUNTAIN)
	var expect: Vector2 = leg[0].move_toward(leg[1], 120.0 * 0.5)
	assert_vector(_dossie.global_position).is_equal_approx(expect, Vector2(0.5, 0.5))
	assert_bool(_dossie.has_arrived()).is_false()
	_walk(3.0)
	assert_bool(_dossie.has_arrived()).is_true()
	assert_vector(_dossie.global_position).is_equal(HeritageTour.leg_end(HeritageTour.FOUNTAIN))


func test_she_waits_beyond_400_px_and_resumes() -> void:
	_build()
	await _settle()
	_start()
	_walk(0.3)
	var at: Vector2 = _dossie.global_position
	_walk(1.0, 401.0)
	assert_bool(_dossie.is_waiting()).is_true()
	assert_vector(_dossie.global_position).is_equal(at)
	_walk(0.5, 399.0)
	assert_bool(_dossie.is_waiting()).is_false()
	assert_float(_dossie.global_position.distance_to(at)).is_equal_approx(60.0, 0.5)


func test_the_follow_speed_and_wait_distance_are_live_tuning() -> void:
	_build()
	await _settle()
	_start()
	Tuning.quest_minigames.follow_speed = 60.0
	Tuning.quest_minigames.follow_wait_distance = 100.0
	_walk(0.5, 50.0)
	var leg: PackedVector2Array = HeritageTour.leg(HeritageTour.FOUNTAIN)
	assert_float(_dossie.global_position.distance_to(leg[0])).is_equal_approx(30.0, 0.5)
	var at: Vector2 = _dossie.global_position
	_walk(0.5, 150.0)
	assert_vector(_dossie.global_position).is_equal(at)


func test_each_stop_gives_her_its_leg_starting_where_she_stands() -> void:
	_build()
	await _settle()
	_start()
	_walk(0.5)
	var mid: Vector2 = _dossie.global_position
	# The fountain is done before she got there: she heads on from here.
	HeritageTour.inspect(_gs.quests, 0)
	HeritageTour.chalk(_gs.quests, 0)
	_dossie.tick(0.0)
	assert_int(_dossie.route_stop).is_equal(HeritageTour.HALL_OF_SMILES)
	assert_vector(_dossie.route.path[0]).is_equal(mid)
	assert_vector(_dossie.route.end()).is_equal(HeritageTour.leg_end(HeritageTour.HALL_OF_SMILES))
	assert_vector(_dossie.global_position).is_equal(mid)


func test_a_scene_loaded_mid_tour_starts_her_at_the_legs_first_point() -> void:
	_start()
	HeritageTour.inspect(_gs.quests, 0)
	HeritageTour.chalk(_gs.quests, 0)
	HeritageTour.inspect(_gs.quests, 1)
	HeritageTour.chalk(_gs.quests, 1)
	_build()
	await _settle()
	assert_int(_dossie.route_stop).is_equal(HeritageTour.GUEST_WING)
	assert_vector(_dossie.global_position).is_equal(HeritageTour.leg(HeritageTour.GUEST_WING)[0])


func test_for_the_honest_tour_she_stands_at_the_last_stop() -> void:
	_build()
	await _settle()
	_start()
	for stop: int in 4:
		HeritageTour.inspect(_gs.quests, stop)
		HeritageTour.chalk(_gs.quests, stop)
	_dossie.tick(DT)
	assert_object(_dossie.route).is_null()
	assert_vector(_dossie.global_position).is_equal(HeritageTour.leg_end(HeritageTour.FIRST_COIN))
	# She is the honest stage's TALK.
	_dossie.talked.emit(_dossie.npc_id, _p())
	assert_bool(HeritageTour.is_done(_gs.data)).is_true()
	assert_int(_gs.data.wallet.cores).is_equal(1)


func test_the_kept_truth_puts_her_by_the_camp_gate_with_her_crowd() -> void:
	_done(HeritageTour.TRUTH)
	_build()
	await _settle()
	assert_vector(_dossie.global_position).is_equal(HeritageTour.GATE_WALK)
	_walk(1.0)
	assert_vector(_dossie.global_position).is_equal(HeritageTour.GATE_WALK)
	assert_int(PhaseOnly.of(_dossie).when).is_equal(DayPhase.Show.DAY)


func test_the_restored_lies_put_her_back_at_her_post() -> void:
	_done(HeritageTour.LIES)
	_build()
	await _settle()
	assert_vector(_dossie.global_position).is_equal(HeritageTour.START)
	_gs.set_phase(SaveData.PHASE_NIGHT)
	assert_bool(_dossie.visible).is_false()


func test_she_is_never_hurt() -> void:
	_build()
	await _settle()
	_start()
	# Nothing to hit: no hurtbox, on the npcs layer, never a target.
	assert_array(_dossie.find_children("*", "Hurtbox", true, false)).is_empty()
	assert_int(_dossie.collision_layer).is_equal(CollisionLayers.NPCS)
	assert_bool(_dossie.is_in_group(&"enemies")).is_false()
	assert_bool(_dossie.is_in_group(&"players")).is_false()
	# A guard right beside her picks the player, far away.
	_dossie.global_position = Vector2(600, 100)
	_dossie.route = null
	var g: BrassShieldGuard = (load(TourProp.BRASS_GUARD_SCENE) as PackedScene).instantiate()
	g.quest_enemy = true
	_region.add_child(g)
	g.set_physics_process(false)
	g.global_position = Vector2(610, 100)
	_p().global_position = Vector2(100, 450)
	for i: int in 30:
		g.process_tick(DT)
	assert_object(g.target).is_same(_p())


# --- the twin ---

func test_a_twin_stands_at_its_stop_only_and_walks_out_after_its_plaque() -> void:
	_build()
	await _settle()
	assert_bool(_twin.visible).is_false()
	assert_bool(_twin.is_in_group(&"interactables")).is_false()
	assert_str(String(_twin.npc_id)).is_equal("dossie_hall_of_smiles")
	_start()
	HeritageTour.inspect(_gs.quests, 0)
	HeritageTour.chalk(_gs.quests, 0)
	_twin.tick(DT)
	assert_bool(_twin.is_present()).is_true()
	assert_bool(_twin.visible).is_true()
	assert_bool(_twin.is_in_group(&"interactables")).is_true()
	assert_vector(_twin.global_position).is_equal(Vector2(600, 200))
	HeritageTour.inspect(_gs.quests, 1)
	HeritageTour.chalk(_gs.quests, 1)
	_twin.tick(DT)
	assert_int(_twin.state).is_equal(Dossie.State.LEAVING)
	assert_bool(_twin.is_in_group(&"interactables")).is_false()
	assert_object(_twin.interact(_p())).is_null()
	for i: int in 300:
		_twin.tick(DT)
	assert_int(_twin.state).is_equal(Dossie.State.HIDDEN)
	assert_bool(_twin.visible).is_false()


# --- the props ---

func test_a_plaque_before_its_exhibit_is_refused() -> void:
	_build()
	await _settle()
	_start()
	assert_str(_plaques[0].prompt_text()).is_equal("Read")
	assert_bool(_plaques[0].use()).is_false()
	assert_str(_plaques[0].last_stamp.text).is_equal("EXHIBIT FIRST")
	assert_int(HeritageTour.plaques(_gs.data)).is_equal(0)
	assert_array(_guards()).is_empty()
	assert_str(_exhibits[0].prompt_text()).is_equal("Inspect")
	assert_bool(_exhibits[0].use()).is_true()
	assert_str(_exhibits[0].prompt_text()).is_equal("Read")
	assert_str(_plaques[0].prompt_text()).is_equal("Chalk")
	assert_bool(_plaques[0].use()).is_true()
	assert_str(_plaques[0].last_stamp.text).is_equal("CORRECTED")
	assert_int(HeritageTour.plaques(_gs.data)).is_equal(1)
	# Saved.
	var back: SaveData = SaveStore.new(_dir).read().data
	assert_int(back.counter(HeritageTour.PLAQUES)).is_equal(1)
	assert_int(back.counter(HeritageTour.EXHIBITS)).is_equal(1)


func test_other_stops_props_are_shut_until_their_turn() -> void:
	_build()
	await _settle()
	_start()
	for stop: int in [1, 2, 3]:
		assert_bool(_exhibits[stop].use()).is_false()
		assert_bool(_plaques[stop].use()).is_false()
		assert_object(_plaques[stop].last_stamp).is_null()
	assert_int(HeritageTour.exhibits(_gs.data)).is_equal(0)


func test_each_chalked_plaque_sends_one_ambush_of_three_quest_guards() -> void:
	_build()
	await _settle()
	_start()
	var k: int = _gs.region(&"citadel").kill_count
	for stop: int in 4:
		_exhibits[stop].use()
		assert_array(_guards()).override_failure_message("before %d" % stop).has_size(3 * stop)
		_plaques[stop].use()
		var sent: Array[Enemy] = _plaques[stop].ambush
		assert_array(sent).has_size(HeritageTour.AMBUSH_SIZE)
		assert_array(_guards()).has_size(3 * (stop + 1))
		for e: Enemy in sent:
			var g: BrassShieldGuard = e as BrassShieldGuard
			assert_object(g).is_not_null()
			assert_str(String(g.enemy_id)).is_equal("shielded")
			assert_bool(g.quest_enemy).is_true()
			assert_str(String(g.quest_id)).is_equal(String(HeritageTour.QUEST))
			assert_int(g.quest_stage).is_equal(-1)
			assert_bool(g.counts_for_loot).is_false()
			assert_bool(g.is_in_group(Enemy.QUEST_ENEMY_GROUP)).is_true()
			assert_vector(g.goal).is_equal(_plaques[stop].global_position)
			assert_float(g.global_position.distance_to(_plaques[stop].global_position + AMBUSH)) \
				.is_less_equal(TourProp.AMBUSH_SPACING + 0.01)
		# Chalked once: using it again sends nobody.
		assert_bool(_plaques[stop].use()).is_false()
		assert_array(_guards()).has_size(3 * (stop + 1))
	assert_int(HeritageTour.stage(_gs.data)).is_equal(HeritageTour.HONEST_STAGE)
	# Beaten, they count nothing.
	for g: BrassShieldGuard in _guards():
		g.health.damage(9999.0)
		g._reach_zero()
	assert_int(_gs.region(&"citadel").kill_count).is_equal(k)


# --- the Brass Shield-Guard ---

func _guard(at: Vector2, goal: Vector2) -> BrassShieldGuard:
	var g: BrassShieldGuard = (load(TourProp.BRASS_GUARD_SCENE) as PackedScene).instantiate()
	g.quest_enemy = true
	g.goal = goal
	_region.add_child(g)
	g.set_physics_process(false)
	g.global_position = at
	return g


func test_a_guard_walks_only_toward_its_plaque_and_stops_there() -> void:
	_build()
	await _settle()
	var g: BrassShieldGuard = _guard(Vector2(600, 200), Vector2(300, 200))
	# The player is the other way (east), out of reach.
	_p().global_position = Vector2(800, 200)
	for i: int in 30:
		g.process_tick(DT)
	assert_float(g.global_position.x).is_less(600.0)
	assert_float(g.global_position.y).is_equal_approx(200.0, 0.5)
	for i: int in 600:
		g.process_tick(DT)
	assert_bool(g.at_goal()).is_true()
	var at: Vector2 = g.global_position
	for i: int in 60:
		g.process_tick(DT)
	assert_vector(g.global_position).is_equal_approx(at, Vector2(0.5, 0.5))


func test_a_guard_always_faces_the_nearest_player() -> void:
	_build()
	await _settle()
	var g: BrassShieldGuard = _guard(Vector2(600, 200), Vector2(300, 200))
	g.shield.facing = Vector2.LEFT
	# Behind it, in one tick, the shield is round to face the player.
	for at: Vector2 in [Vector2(800, 200), Vector2(600, 450), Vector2(350, 60)]:
		_p().global_position = at
		g.process_tick(DT)
		var want: Vector2 = (at - g.global_position).normalized()
		assert_vector(g.shield.facing).override_failure_message(str(at)) \
			.is_equal_approx(want, Vector2(0.001, 0.001))
	# A plain Shielded turns at its rate only.
	var s: Enemy = (load("res://scenes/shielded.tscn") as PackedScene).instantiate() as Enemy
	_region.add_child(s)
	s.set_physics_process(false)
	s.global_position = Vector2(600, 300)
	s.shield.facing = Vector2.UP
	s.process_tick(DT)
	assert_bool(s.shield.facing.is_equal_approx(Vector2.DOWN)).is_false()


func test_a_guard_strikes_a_player_in_reach() -> void:
	_build()
	await _settle()
	var g: BrassShieldGuard = _guard(Vector2(600, 200), Vector2(300, 200))
	_p().global_position = Vector2(620, 200)
	var started: Array[bool] = []
	g.cycle.windup_started.connect(func() -> void: started.append(true))
	for i: int in 120:
		g.process_tick(DT)
	assert_bool(started.is_empty()).is_false()
