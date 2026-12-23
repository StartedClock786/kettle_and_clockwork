extends GdUnitTestSuite
## Slice 2 chunk 5 (plan section 4.4): cap legibility. The Audit Ledger in
## the Campfire menu (phase, Auditor, Audit Notices, never the kill count),
## the kill-90 bark (once per region per save, from the credited player's
## active hero), the first-poop "OVER QUOTA" stamp (once per save) and the
## poop quips (the toucher's active hero, at most one every 6 s), all shown
## in the speech bubble or as a world stamp.
##
## Every test uses its own GameState on a temporary save directory, its own
## SceneRouter, a seeded loot RNG and its own copy of the loot tuning. Time
## is driven by hand: pickups through the director, the quip clock and the
## stamps through CapBeats, the bubbles through each player's bubble.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const WALKER: PackedScene = preload("res://scenes/walker.tscn")
const K := PickupRules.Kind
const TICK: float = 1.0 / 60.0
const FAR := Vector2(1500, 640)

const BRUTE_BARK: String = "Pockets feel lighter round here."
const GUNSLINGER_BARK: String = "Slim pickings. These folks are tapped out."

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D
var _loot: LootTuning


func before_test() -> void:
	_dir = create_temp_dir("cap_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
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

func _field(players: int = 1) -> Region:
	_gs.player_count = players
	_gs.new_game()
	_router.start_game()
	return _enter_field()


## Into the Test Field at its Campfire, with this test's loot tuning and
## hand-driven time.
func _enter_field() -> Region:
	_router.go_to(WorldMap.TEST_FIELD, &"field_fire")
	_director().loot = _loot
	_director().auto_step = false
	_beats().auto_step = false
	for p: Player in _region().players():
		p.speech_bubble.auto_step = false
	return _region()


## Quit and Continue, back into the Test Field.
func _reload() -> void:
	_gs.end_game()
	assert_bool(_gs.continue_game()).is_true()
	_router.start_game()
	_enter_field()


func _region() -> Region:
	return _router.current_region()


func _director() -> LootDirector:
	return _region().loot_director()


func _beats() -> CapBeats:
	return _region().get_node("CapBeats") as CapBeats


func _state() -> RegionState:
	return _gs.region(WorldMap.TEST_FIELD)


func _p(index: int = 1) -> Player:
	return _region().player(index)


func _bubble(index: int = 1) -> String:
	return _p(index).speech_bubble.text


func _on_disk() -> SaveData:
	return SaveStore.new(_dir).read().data


## Kills a fresh counted Walker at [param at], credited to [param killer]
## (null: nobody, so the nearest player is credited).
func _kill_one(at: Vector2 = FAR, killer: Player = null) -> void:
	var w: Enemy = WALKER.instantiate() as Enemy
	_region().add_child(w)
	w.global_position = at
	w.last_hit_source = killer
	w.health.damage(w.health.current)
	w.call(&"_die")


func _poops_only() -> void:
	_loot.poop_chance_capped = 1.0
	_loot.material_chance = 0.0


func _drop(kind: PickupRules.Kind, at: Vector2) -> Pickup:
	var p: Pickup = _director().spawn(kind, at)
	p.step(p.rules.hop_time - 0.001)
	return p


## Puts a poop right next to [param player] and lets them step in it.
func _step_in_poop(player: Player) -> void:
	var poop: Pickup = _drop(K.POOP, player.global_position + Vector2(4, 0))
	_director().step(TICK)
	assert_bool(poop.done).is_true()


func _open_ledger() -> CampfireMenu:
	var p: Player = _p()
	_region().campfire(&"field").interact(p)
	var menu: CampfireMenu = p.modal as CampfireMenu
	menu.select_item("Ledger")
	menu.choose()
	return menu


# --- the scene ---

func test_the_test_field_has_cap_beats_wired_to_its_director() -> void:
	_field()
	assert_object(_beats()).is_not_null()
	assert_object(_beats().director).is_same(_director())


func test_every_rig_has_a_hidden_speech_bubble() -> void:
	_field(2)
	for p: Player in _region().players():
		assert_object(p.speech_bubble).is_not_null()
		assert_bool(p.speech_bubble.is_showing()).is_false()


# --- Audit Ledger ---

@warning_ignore("unused_parameter")
func test_ledger_shows_the_phase_and_never_the_kill_count(k: int, phase: String,
		test_parameters := [[50, "Plentiful"], [51, "Thinning"], [100, "Thinning"],
		[101, "Picked Clean. No more Shards. Brass still drops."]]) -> void:
	_field()
	_state().kill_count = k
	var lines: Array[String] = _open_ledger().info_lines()
	assert_array(lines).contains(["Test Field", "  " + phase])
	for line: String in lines:
		assert_bool(line.contains(str(k))).override_failure_message(
			"ledger line '%s' shows the kill count %d" % [line, k]).is_false()


func test_ledger_phase_follows_live_curve_tuning() -> void:
	_field()
	var before: int = Tuning.loot.taper_start
	Tuning.loot.taper_start = 10
	_state().kill_count = 11
	var lines: Array[String] = _open_ledger().info_lines()
	Tuning.loot.taper_start = before
	assert_array(lines).contains(["  Thinning"])


func test_ledger_shows_the_auditor_and_the_test_fields_two_notices() -> void:
	_field()
	var lines: Array[String] = _open_ledger().info_lines()
	assert_array(lines).contains(["  Auditor: at large", "  Audit Notices approved: 0 of 2"])


func test_ledger_shows_the_auditor_apprehended_and_approved_notices() -> void:
	_field()
	_state().runner_caught = true
	_state().complete_challenge(&"test_field_c4")
	var lines: Array[String] = _open_ledger().info_lines()
	assert_array(lines).contains(["  Auditor: apprehended", "  Audit Notices approved: 1 of 2"])


func test_ledger_at_camp_lists_the_field_once_visited() -> void:
	_gs.new_game()
	_router.start_game()
	_region().campfire(&"camp").interact(_p())
	var menu: CampfireMenu = _p().modal as CampfireMenu
	menu.select_item("Ledger")
	menu.choose()
	assert_array(menu.info_lines()).is_equal([CampfireMenu.LEDGER_EMPTY])
	menu.close()
	_router.go_to(WorldMap.TEST_FIELD, &"field_fire")
	_state().kill_count = 60
	_router.go_to(WorldMap.CAMP, &"camp_fire")
	_region().campfire(&"camp").interact(_p())
	menu = _p().modal as CampfireMenu
	menu.select_item("Ledger")
	menu.choose()
	assert_array(menu.info_lines()).contains(["Test Field", "  Thinning"])


# --- kill-90 bark ---

func test_the_bark_fires_on_the_ninetieth_kill() -> void:
	_field()
	_state().kill_count = 88
	_kill_one()
	assert_bool(_p().speech_bubble.is_showing()).is_false()
	_kill_one()
	assert_int(_state().kill_count).is_equal(90)
	assert_str(_bubble()).is_equal(BRUTE_BARK)
	assert_bool(_state().bark_fired).is_true()


func test_the_bark_shows_for_two_and_a_half_seconds() -> void:
	_field()
	_state().kill_count = 89
	_kill_one()
	var bubble: SpeechBubble = _p().speech_bubble
	bubble.step(2.4)
	assert_bool(bubble.is_showing()).is_true()
	bubble.step(0.11)
	assert_bool(bubble.is_showing()).is_false()


func test_the_gunslinger_barks_when_active() -> void:
	_field()
	_p().party.request_swap()
	_state().kill_count = 89
	_kill_one()
	assert_str(_bubble()).is_equal(GUNSLINGER_BARK)


func test_the_bark_fires_only_once() -> void:
	_field()
	_state().kill_count = 89
	var barks: Array = []
	_beats().barked.connect(func(p: Player, line: String) -> void: barks.append(line))
	_kill_one()
	_p().speech_bubble.clear()
	for i: int in 5:
		_kill_one()
	assert_int(barks.size()).is_equal(1)
	assert_bool(_p().speech_bubble.is_showing()).is_false()


func test_the_bark_is_saved_at_once_and_never_fires_again_after_reload() -> void:
	_field()
	_state().kill_count = 89
	_kill_one()
	assert_bool(_on_disk().region(WorldMap.TEST_FIELD).bark_fired).is_true()
	_reload()
	_state().kill_count = 89  # as if the count came round again
	_kill_one()
	assert_bool(_p().speech_bubble.is_showing()).is_false()


func test_a_kill_count_set_past_ninety_does_not_bark_late() -> void:
	_field()
	_state().kill_count = 95
	_kill_one()
	assert_bool(_p().speech_bubble.is_showing()).is_false()
	assert_bool(_state().bark_fired).is_false()


func test_the_bark_kill_is_tunable() -> void:
	_field()
	_loot.bark_kill = 3
	_kill_one()
	_kill_one()
	assert_bool(_p().speech_bubble.is_showing()).is_false()
	_kill_one()
	assert_str(_bubble()).is_equal(BRUTE_BARK)


func test_each_region_barks_once() -> void:
	_field()
	_state().kill_count = 89
	_kill_one()
	assert_bool(_state().bark_fired).is_true()
	_p().speech_bubble.clear()
	_director().region_id = &"other_region"
	_gs.region(&"other_region").kill_count = 89
	_kill_one()
	assert_str(_bubble()).is_equal(BRUTE_BARK)
	assert_bool(_gs.region(&"other_region").bark_fired).is_true()


func test_uncounted_kills_never_bark() -> void:
	_field()
	_state().kill_count = 89
	var w: Enemy = WALKER.instantiate() as Enemy
	w.counts_for_loot = false
	_region().add_child(w)
	w.global_position = FAR
	w.health.damage(w.health.current)
	w.call(&"_die")
	assert_int(_state().kill_count).is_equal(89)
	assert_bool(_p().speech_bubble.is_showing()).is_false()


func test_in_2p_the_bark_comes_from_the_player_who_landed_the_kill() -> void:
	_field(2)
	_p(2).party.request_swap()
	_state().kill_count = 89
	_kill_one(_p(1).global_position + Vector2(30, 0), _p(2))
	assert_str(_bubble(2)).is_equal(GUNSLINGER_BARK)
	assert_bool(_p(1).speech_bubble.is_showing()).is_false()


func test_in_2p_an_uncredited_kill_barks_from_the_nearest_player() -> void:
	_field(2)
	_p(2).global_position = FAR + Vector2(-40, 0)
	_state().kill_count = 89
	_kill_one(FAR, null)
	assert_bool(_p(2).speech_bubble.is_showing()).is_true()
	assert_bool(_p(1).speech_bubble.is_showing()).is_false()


func test_a_hit_records_its_source_on_the_enemy() -> void:
	_field()
	var w: Enemy = WALKER.instantiate() as Enemy
	_region().add_child(w)
	w.global_position = _p().global_position + Vector2(40, 0)
	var hb: Hitbox = auto_free(Hitbox.new())
	hb.source = _p()
	hb.source_id = &"brute"
	hb.damage = 1.0
	_region().add_child(hb)
	hb.global_position = _p().global_position
	w.receive_hit(hb)
	assert_object(w.last_hit_source).is_same(_p())


# --- first poop: OVER QUOTA ---

func test_the_first_poop_gets_an_over_quota_stamp_where_it_lands() -> void:
	_field()
	_poops_only()
	_state().kill_count = 100
	_kill_one()
	var poop: Pickup = _director().pickups()[0]
	assert_int(poop.kind).is_equal(K.POOP)
	var stamps: Array[WorldStamp] = _beats().stamps()
	assert_int(stamps.size()).is_equal(1)
	assert_str(stamps[0].text).is_equal("OVER QUOTA")
	assert_vector(stamps[0].global_position).is_equal_approx(
		poop.origin + poop.landing, Vector2.ONE * 0.01)
	assert_bool(_gs.data.flag(SaveData.FLAG_FIRST_POOP_SEEN)).is_true()


func test_the_stamp_slams_down_and_goes_after_1_2_seconds() -> void:
	_field()
	_poops_only()
	_state().kill_count = 100
	_kill_one()
	var stamp: WorldStamp = _beats().stamps()[0]
	assert_float(stamp.scale.x).is_greater(1.5)
	_beats().step(WorldStamp.SLAM_TIME)
	assert_float(stamp.scale.x).is_equal_approx(1.0, 0.001)
	_beats().step(1.0)
	assert_int(_beats().stamps().size()).is_equal(1)
	_beats().step(0.06)
	assert_array(_beats().stamps()).is_empty()


func test_only_the_first_poop_of_the_save_is_stamped() -> void:
	_field()
	_poops_only()
	_state().kill_count = 100
	var stamped: Array = []
	_beats().stamped.connect(func(s: WorldStamp) -> void: stamped.append(s))
	for i: int in 4:
		_kill_one(FAR + Vector2(0, 60 * i))
	assert_int(stamped.size()).is_equal(1)


func test_the_first_poop_is_saved_at_once_and_never_stamped_again_after_reload() -> void:
	_field()
	_poops_only()
	_state().kill_count = 100
	_kill_one()
	assert_bool(_on_disk().flag(SaveData.FLAG_FIRST_POOP_SEEN)).is_true()
	_reload()
	_kill_one()
	assert_array(_beats().stamps()).is_empty()


func test_a_poop_seen_in_another_region_means_no_stamp_here() -> void:
	_field()
	_gs.data.set_flag(SaveData.FLAG_FIRST_POOP_SEEN, true)  # another region's poop
	_poops_only()
	_state().kill_count = 100
	_kill_one()
	assert_array(_beats().stamps()).is_empty()


func test_the_first_poop_in_a_second_region_is_stamped_if_none_came_before() -> void:
	_field()
	_director().region_id = &"other_region"
	_poops_only()
	_gs.region(&"other_region").kill_count = 100
	_kill_one()
	assert_int(_beats().stamps().size()).is_equal(1)
	_director().region_id = WorldMap.TEST_FIELD
	_state().kill_count = 100
	_kill_one(FAR + Vector2(0, 80))
	assert_int(_beats().stamps().size()).is_equal(1)


func test_no_stamp_before_the_cap() -> void:
	_field()
	for i: int in 30:
		_kill_one(FAR + Vector2(0, 10 * i))
	assert_array(_beats().stamps()).is_empty()
	assert_bool(_gs.data.flag(SaveData.FLAG_FIRST_POOP_SEEN)).is_false()


# --- poop quips ---

func test_stepping_in_poop_makes_the_active_hero_quip() -> void:
	_field()
	_step_in_poop(_p())
	assert_array(Tuning.hero(&"brute").poop_quips).contains([_bubble()])


func test_the_gunslinger_quips_its_own_lines() -> void:
	_field()
	_p().party.request_swap()
	_step_in_poop(_p())
	assert_array(Tuning.hero(&"gunslinger").poop_quips).contains([_bubble()])


func test_every_hero_has_a_bark_and_two_quips() -> void:
	for id: StringName in [&"brute", &"gunslinger"]:
		assert_str(Tuning.hero(id).bark_line).is_not_empty()
		assert_int(Tuning.hero(id).poop_quips.size()).is_equal(2)


func test_quips_are_picked_by_the_loot_rng() -> void:
	_field()
	var twin := RandomNumberGenerator.new()
	twin.state = _gs.rng.state
	var lines: Array[String] = Tuning.hero(&"brute").poop_quips
	for i: int in 6:
		_step_in_poop(_p())
		assert_str(_bubble()).is_equal(lines[twin.randi_range(0, lines.size() - 1)])
		_beats().step(6.0)
	assert_int(_gs.rng.state).is_equal(twin.state)


func test_quips_are_throttled_to_one_every_six_seconds() -> void:
	_field()
	var quips: Array = []
	_beats().quipped.connect(func(p: Player, line: String) -> void: quips.append(line))
	_step_in_poop(_p())
	_p().speech_bubble.clear()
	_beats().step(5.9)
	_step_in_poop(_p())
	assert_int(quips.size()).is_equal(1)
	assert_bool(_p().speech_bubble.is_showing()).is_false()
	_beats().step(0.1)
	_step_in_poop(_p())
	assert_int(quips.size()).is_equal(2)
	assert_bool(_p().speech_bubble.is_showing()).is_true()


func test_the_quip_interval_is_tunable() -> void:
	_field()
	_loot.quip_interval = 1.0
	var quips: Array = []
	_beats().quipped.connect(func(p: Player, line: String) -> void: quips.append(line))
	_step_in_poop(_p())
	_beats().step(1.0)
	_step_in_poop(_p())
	assert_int(quips.size()).is_equal(2)


func test_in_2p_the_quip_comes_from_the_toucher_only() -> void:
	_field(2)
	_p(2).global_position = FAR
	_p(2).party.request_swap()
	_step_in_poop(_p(2))
	assert_array(Tuning.hero(&"gunslinger").poop_quips).contains([_bubble(2)])
	assert_bool(_p(1).speech_bubble.is_showing()).is_false()


func test_in_2p_each_player_has_its_own_quip_throttle() -> void:
	_field(2)
	_p(2).global_position = FAR
	_step_in_poop(_p(1))
	_step_in_poop(_p(2))
	assert_bool(_p(1).speech_bubble.is_showing()).is_true()
	assert_bool(_p(2).speech_bubble.is_showing()).is_true()


func test_other_pickups_never_quip() -> void:
	_field()
	var quips: Array = []
	_beats().quipped.connect(func(p: Player, line: String) -> void: quips.append(line))
	for kind: PickupRules.Kind in [K.SHARD, K.CORE, K.BRASS_SCRAP, K.COIN]:
		var pk: Pickup = _drop(kind, _p().global_position + Vector2(4, 0))
		_director().step(TICK)
		assert_bool(pk.done).is_true()
	assert_array(quips).is_empty()
	assert_bool(_p().speech_bubble.is_showing()).is_false()


# --- acceptance scene: set to 99, kill two ---

func test_kill_count_99_then_two_kills_shows_the_stamp_and_picked_clean() -> void:
	_field()
	_state().kill_count = 99
	_state().shards_dropped = roundi(LootCurve.new().expected_shards(99))
	_poops_only()
	_kill_one()
	_kill_one(FAR + Vector2(0, 60))
	assert_int(_state().kill_count).is_equal(101)
	assert_int(_beats().stamps().size()).is_equal(1)
	assert_array(_open_ledger().info_lines()).contains(
		["  Picked Clean. No more Shards. Brass still drops."])
