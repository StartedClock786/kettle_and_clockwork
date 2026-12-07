extends GdUnitTestSuite
## Slice 2 chunk 10 (plan section 4.9): the F1 panel's Slice 2 sliders and
## debug buttons, and the F2 overlay, in the real region scenes.
##
## Sliders write into the live Tuning resources, so every test restores them
## with Tuning.load_all(). Region tests use their own GameState on a
## temporary save directory, their own SceneRouter under a host node and a
## seeded loot RNG; the region's panel and overlay find them through the
## region.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const RIG: String = "res://scenes/player_rig.tscn"
const WALKER: String = "res://scenes/walker.tscn"
const MAIN: String = "res://scenes/main.tscn"
const C4: StringName = &"test_field_c4"
const DT: float = 1.0 / 60.0
const ORIGIN: Vector2 = Vector2(400, 400)
const FAR := Vector2(1500, 640)

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	_dir = create_temp_dir("debug_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	var rng := RandomNumberGenerator.new()
	rng.seed = 1010
	_gs.set_rng(rng)
	add_child(_gs)
	_host = auto_free(Node2D.new())
	add_child(_host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, _host)
	add_child(_router)


func after_test() -> void:
	Tuning.load_all()
	SaveStoreTestHelper.remove_tree(_dir)


# --- helpers ---

func _camp() -> Region:
	_gs.new_game()
	_router.start_game()
	return _region()


func _field() -> Region:
	_camp()
	_router.go_to(WorldMap.TEST_FIELD, &"field_fire")
	var director: LootDirector = _region().loot_director()
	director.auto_step = false
	for ch: AuditChallenge in _region().challenges():
		ch.auto_step = false
	for p: Player in _region().players():
		p.set_physics_process(false)
	return _region()


func _region() -> Region:
	return _router.current_region()


func _panel() -> TuningPanel:
	return _region().get_node("TuningPanel") as TuningPanel


func _overlay() -> DebugOverlay:
	return _region().get_node("DebugOverlay") as DebugOverlay


func _state() -> RegionState:
	return _gs.region(WorldMap.TEST_FIELD)


func _on_disk() -> SaveData:
	return SaveStore.new(_dir).read().data


## Records one counted kill far from everything; returns the drop.
func _kill() -> LootCurve.Drop:
	var drops: Array = []
	var director: LootDirector = _region().loot_director()
	var on_kill: Callable = func(_k: int, drop: LootCurve.Drop, _m: bool) -> void:
		drops.append(drop)
	director.kill_recorded.connect(on_kill)
	director.record_kill(FAR)
	director.kill_recorded.disconnect(on_kill)
	return drops[0] as LootCurve.Drop


func _open_ledger() -> Array[String]:
	var p: Player = _region().player(1)
	_region().campfire(&"field").interact(p)
	var menu: CampfireMenu = p.modal as CampfireMenu
	menu.select_item("Audit Ledger")
	menu.choose()
	var lines: Array[String] = menu.info_lines()
	menu.close()
	return lines


# --- the scenes ---

func test_every_region_scene_has_the_overlay_hidden() -> void:
	_camp()
	assert_bool(_overlay().is_open()).is_false()
	assert_bool(_panel().is_open()).is_false()
	_router.go_to(WorldMap.TEST_FIELD, &"field_fire")
	assert_bool(_overlay().is_open()).is_false()
	assert_bool(_panel().is_open()).is_false()


func test_the_test_arena_has_the_overlay_hidden() -> void:
	var main: Node = scene_runner(MAIN).scene()
	var overlay: DebugOverlay = main.get_node("DebugOverlay") as DebugOverlay
	assert_object(overlay).is_not_null()
	assert_bool(overlay.is_open()).is_false()


func test_f2_is_bound_once() -> void:
	assert_bool(InputMap.has_action(InputSetup.DEBUG_OVERLAY)).is_true()
	var events: Array[InputEvent] = InputMap.action_get_events(InputSetup.DEBUG_OVERLAY)
	assert_int(events.size()).is_equal(1)
	assert_int((events[0] as InputEventKey).physical_keycode).is_equal(KEY_F2)


func test_f2_toggles_the_overlay_and_not_the_panel() -> void:
	var runner: GdUnitSceneRunner = scene_runner(MAIN)
	var overlay: DebugOverlay = runner.scene().get_node("DebugOverlay") as DebugOverlay
	var panel: TuningPanel = runner.scene().get_node("TuningPanel") as TuningPanel
	runner.simulate_action_pressed(InputSetup.DEBUG_OVERLAY)
	await runner.simulate_frames(2)
	assert_bool(overlay.is_open()).is_true()
	assert_bool(panel.is_open()).is_false()
	runner.simulate_action_pressed(InputSetup.DEBUG_OVERLAY)
	await runner.simulate_frames(2)
	assert_bool(overlay.is_open()).is_false()


func test_f1_does_not_open_the_overlay() -> void:
	var runner: GdUnitSceneRunner = scene_runner(MAIN)
	var overlay: DebugOverlay = runner.scene().get_node("DebugOverlay") as DebugOverlay
	runner.simulate_action_pressed(InputSetup.DEBUG_TUNING_PANEL)
	await runner.simulate_frames(2)
	assert_bool(overlay.is_open()).is_false()


func test_panel_has_a_slider_for_every_slice2_value_under_its_heading() -> void:
	_field()
	for p: TuningParam in TuningParams.slice2():
		assert_object(_panel().sliders.get(p.key)).override_failure_message(
			"no slider %s" % p.key).is_not_null()
	var headings: Array[String] = []
	for label: Node in _panel().find_children("*", "Label", true, false):
		headings.append((label as Label).text)
	for heading: String in ["Basic attack", "Loot curve", "Pickups", "Cap legibility",
			"Challenges and Audit Notice", "Loot Runner", "Debug"]:
		assert_bool(headings.has(heading)).override_failure_message("no heading %s" % heading).is_true()


func test_panel_has_the_debug_buttons() -> void:
	_field()
	var panel: TuningPanel = _panel()
	assert_str(panel.set_kill_count_button.text).is_equal("Set kill count")
	assert_str(panel.add_core_button.text).is_equal("+1 Core")
	assert_str(panel.add_brass_scrap_button.text).is_equal("+5 Brass Scrap")
	assert_str(panel.add_wax_seal_button.text).is_equal("+1 Wax Seal")
	assert_str(panel.reset_save_button.text).is_equal("Reset save")


# --- sliders write through and gameplay follows ---

func test_every_slice2_slider_writes_through() -> void:
	_field()
	var panel: TuningPanel = _panel()
	panel.open()
	var x: Dictionary = TuningParams.extra_from(Tuning)
	for p: TuningParam in TuningParams.slice2():
		var current: float = TuningParams.read(p, Tuning.globals, Tuning.matchups, Tuning.heroes, x)
		var target: float = p.max_value if not is_equal_approx(current, p.max_value) else p.min_value
		target = snappedf(target, p.step)
		assert_bool(panel.set_value(p.key, target)).is_true()
		assert_float(TuningParams.read(p, Tuning.globals, Tuning.matchups, Tuning.heroes, x)) \
				.override_failure_message("%s did not write through" % p.key) \
				.is_equal_approx(target, 0.0001)


func test_opening_shows_the_live_slice2_values() -> void:
	Tuning.loot.challenge_shards = 10
	Tuning.runner.flee_speed = 190.0
	_field()
	_panel().open()
	assert_float((_panel().sliders["loot/challenge_shards"] as HSlider).value).is_equal(10.0)
	assert_str((_panel().value_labels["loot/challenge_shards"] as Label).text).is_equal("10")
	assert_float((_panel().sliders["runner/flee_speed"] as HSlider).value).is_equal(190.0)


func test_challenge_shards_slider_changes_the_next_payout() -> void:
	_field()
	_panel().set_value("loot/challenge_shards", 10.0)
	_region().cluster(&"4").aggro()
	for e: Enemy in _region().cluster(&"4").living_members():
		e.health.damage(e.health.current)
		e.call(&"_die")
	assert_bool(_state().is_challenge_completed(C4)).is_true()
	# Kill Shards still lie on the ground, so the wallet holds only the
	# payout: 10 Shards, a whole Core, where the default 5 would be half.
	var wallet: Wallet = _gs.wallet()
	assert_int(wallet.cores).is_equal(1)
	assert_int(wallet.shards).is_equal(0)
	assert_int(wallet.material(Wallet.WAX_SEAL)).is_equal(1)


func test_challenge_time_limit_slider_applies_to_the_next_attempt() -> void:
	_field()
	_panel().set_value("challenge/test_field_c4/seconds", 10.0)
	var ch: AuditChallenge = _region().challenge(C4)
	_region().cluster(&"4").aggro()
	ch.step(0.0)
	var t: float = 0.0
	while t < 10.0 + DT:
		ch.step(DT)
		t += DT
	assert_int(ch.state()).is_equal(ChallengeRules.State.FAILED)


func test_luck_band_0_turns_smoothing_off_for_the_next_kill() -> void:
	_field()
	_panel().set_value("loot/shard_chance_early", 1.0)
	_state().shards_dropped = 10  # 10 ahead of the curve
	assert_int(_kill()).is_equal(LootCurve.Drop.HEALTH)  # smoothed
	_panel().set_value("loot/luck_band", 0.0)
	assert_int(_kill()).is_equal(LootCurve.Drop.SHARD)  # rolled at 1.0


func test_luck_band_slider_widens_the_band_for_the_next_kill() -> void:
	_field()
	_panel().set_value("loot/shard_chance_early", 1.0)
	_state().shards_dropped = 4  # 4 ahead
	_panel().set_value("loot/luck_band", 5.0)
	assert_int(_kill()).is_equal(LootCurve.Drop.SHARD)


func _rig() -> Player:
	var p: Player = scene_runner(RIG).scene() as Player
	p.set_physics_process(false)
	p.global_position = ORIGIN
	return p


func _press_at(p: Player, ticks: int, down: Array) -> Array[int]:
	var at: Array[int] = []
	var tick: Array[int] = [0]
	var kit: BruteKit = p.kits[0] as BruteKit
	var on_punch: Callable = func(_d: Vector2) -> void: at.append(tick[0])
	kit.punched.connect(on_punch)
	for i: int in ticks:
		tick[0] = i
		p.step(DT, Vector2.ZERO, Vector2.ZERO, false, false, down.has(i), false)
		await get_tree().physics_frame
	kit.punched.disconnect(on_punch)
	return at


func _bare_panel() -> TuningPanel:
	var panel: TuningPanel = auto_free(TuningPanel.new()) as TuningPanel
	add_child(panel)
	return panel


func test_attack_buffer_slider_changes_the_next_attack() -> void:
	var panel: TuningPanel = _bare_panel()
	panel.set_value("attack_buffer", 0.0)
	var p: Player = _rig()
	# Tick 22 = 0.367 s: inside the default 0.10 s buffer, outside 0.
	assert_array(await _press_at(p, 60, [0, 22])).is_equal([0])
	panel.set_value("attack_buffer", 0.2)
	# 0.15 s left at tick 18: buffered under 0.2 s, fires when the gap ends.
	assert_array(await _press_at(p, 60, [0, 18])).is_equal([0, 27])


func test_attack_interval_slider_changes_the_next_gap() -> void:
	var panel: TuningPanel = _bare_panel()
	panel.set_value("brute/attack_interval", 1.0)
	var p: Player = _rig()
	assert_array(await _press_at(p, 90, [0, 40, 70])).is_equal([0, 70])


func test_punch_max_targets_slider_changes_the_next_punch() -> void:
	var panel: TuningPanel = _bare_panel()
	Tuning.globals.aim_cone_half_angle = 0.0
	var p: Player = _rig()
	var walkers: Array[Enemy] = []
	for deg: float in [0.0, 20.0, -30.0]:
		var w: Enemy = auto_free(load(WALKER).instantiate()) as Enemy
		add_child(w)
		w.set_physics_process(false)
		w.global_position = ORIGIN + Vector2.from_angle(deg_to_rad(deg)) * 40.0
		walkers.append(w)
	panel.set_value("brute/punch_max_targets", 3.0)
	await _press_at(p, 20, [0])
	for w: Enemy in walkers:
		assert_float(w.health.current).is_equal(22.0)


func test_runner_slider_applies_to_the_runner() -> void:
	_field()
	_panel().set_value("runner/flee_speed", 120.0)
	_panel().set_value("runner/spot_radius", 300.0)
	var runner: LootRunner = _region().loot_runner()
	assert_object(runner).is_not_null()
	var brain: RunnerBrain = Tuning.runner.apply_to()
	assert_float(brain.flee_speed).is_equal(120.0)
	assert_float(brain.spot_radius).is_equal(300.0)
	assert_object(runner.tuning()).is_same(Tuning.runner)
	runner.step(DT)
	assert_float(runner.brain.flee_speed).is_equal(120.0)


# --- Set kill count ---

func test_set_kill_count_sets_the_count_and_the_expected_tally() -> void:
	_field()
	assert_bool(_panel().set_kill_count(95)).is_true()
	assert_int(_state().kill_count).is_equal(95)
	assert_int(_state().shards_dropped).is_equal(54)
	assert_bool(_state().bark_fired).is_true()


func test_set_kill_count_uses_the_spin_box_value() -> void:
	_field()
	_panel().kill_count_field.value = 60
	_panel().set_kill_count_button.pressed.emit()
	assert_int(_state().kill_count).is_equal(60)


func test_set_kill_count_updates_the_ledger_phase() -> void:
	_field()
	assert_array(_open_ledger()).contains(["  Plentiful"])
	_panel().set_kill_count(51)
	assert_array(_open_ledger()).contains(["  Thinning"])
	_panel().set_kill_count(101)
	assert_array(_open_ledger()).contains(["  Picked Clean"])


func test_set_kill_count_changes_the_next_drop_decision() -> void:
	_field()
	_panel().set_value("loot/poop_chance_capped", 1.0)
	_panel().set_kill_count(100)
	assert_int(_kill()).is_equal(LootCurve.Drop.POOP)
	assert_int(_state().kill_count).is_equal(101)


func test_set_kill_count_does_not_force_a_burst_of_drops() -> void:
	_field()
	_panel().set_kill_count(40)
	# The tally sits on the expected value, so the next kills are ordinary
	# rolls: with a Shard chance of 1.0 the first one is a Shard.
	_panel().set_value("loot/shard_chance_early", 1.0)
	assert_int(_kill()).is_equal(LootCurve.Drop.SHARD)


func test_set_kill_count_then_a_kill_at_bark_kill_barks_once() -> void:
	_field()
	_panel().set_kill_count(89)
	assert_bool(_state().bark_fired).is_false()
	_kill()
	assert_bool(_state().bark_fired).is_true()


func test_set_kill_count_is_saved() -> void:
	_field()
	_panel().set_kill_count(77)
	var disk: RegionState = _on_disk().region(WorldMap.TEST_FIELD)
	assert_int(disk.kill_count).is_equal(77)
	assert_int(disk.shards_dropped).is_equal(roundi(LootCurve.new().expected_shards(77)))


func test_set_kill_count_follows_live_curve_tuning() -> void:
	_field()
	_panel().set_value("loot/shard_chance_early", 1.0)
	_panel().set_kill_count(30)
	assert_int(_state().shards_dropped).is_equal(30)


func test_set_kill_count_does_nothing_at_camp() -> void:
	_camp()
	assert_bool(_panel().set_kill_count(50)).is_false()
	assert_bool(_gs.data.regions.has(WorldMap.TEST_FIELD)).is_false()


# --- wallet buttons ---

func test_wallet_buttons_add_and_save() -> void:
	_camp()
	_panel().add_core_button.pressed.emit()
	_panel().add_brass_scrap_button.pressed.emit()
	_panel().add_wax_seal_button.pressed.emit()
	assert_int(_gs.wallet().cores).is_equal(1)
	assert_int(_gs.wallet().material(Wallet.BRASS_SCRAP)).is_equal(5)
	assert_int(_gs.wallet().material(Wallet.WAX_SEAL)).is_equal(1)
	var disk: Wallet = _on_disk().wallet
	assert_int(disk.cores).is_equal(1)
	assert_int(disk.material(Wallet.BRASS_SCRAP)).is_equal(5)
	assert_int(disk.material(Wallet.WAX_SEAL)).is_equal(1)


func test_wallet_buttons_emit_wallet_changed() -> void:
	_field()
	var changes: Array = []
	_gs.wallet_changed.connect(func() -> void: changes.append(1))
	_panel().add_core()
	_panel().add_brass_scrap()
	_panel().add_wax_seal()
	assert_int(changes.size()).is_equal(3)


func test_debug_core_and_scrap_buy_ricochet_2() -> void:
	_camp()
	_panel().add_core()
	_panel().add_brass_scrap()
	assert_bool(_gs.buy_upgrade(&"gs_ricochet_2")).is_true()
	assert_int(_gs.wallet().material(Wallet.BRASS_SCRAP)).is_equal(3)


# --- reset save ---

func test_reset_save_deletes_the_save_and_returns_to_the_title() -> void:
	_field()
	_panel().add_core()
	_panel().set_kill_count(80)
	_panel().reset_save_button.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	var title: TitleScreen = _router.current_scene() as TitleScreen
	assert_object(title).is_not_null()
	assert_object(_router.current_region()).is_null()
	assert_str(String(_router.current_scene_id)).is_equal("")
	assert_bool(_gs.has_save()).is_false()
	assert_bool(_gs.in_game).is_false()
	assert_bool(title.continue_button.visible).is_false()
	assert_int(_gs.wallet().cores).is_equal(0)
	assert_bool(_gs.data.regions.is_empty()).is_true()


func test_after_reset_save_new_game_starts_fresh() -> void:
	_field()
	_panel().set_kill_count(80)
	_panel().reset_save()
	await get_tree().process_frame
	var title: TitleScreen = _router.current_scene() as TitleScreen
	title.press_new_game()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_object(_router.current_region()).is_not_null()
	assert_str(String(_router.current_scene_id)).is_equal(String(WorldMap.CAMP))
	assert_int(_gs.region(WorldMap.TEST_FIELD).kill_count).is_equal(0)


# --- print values ---

func test_print_values_includes_every_new_key() -> void:
	_field()
	_panel().set_value("loot/challenge_shards", 7.0)
	var printed: Array = []
	_panel().values_printed.connect(func(text: String) -> void: printed.append(text))
	_panel().print_button.pressed.emit()
	assert_int(printed.size()).is_equal(1)
	var text: String = printed[0] as String
	for p: TuningParam in TuningParams.all():
		var needle: String = ("\"%s\": " % p.field) if p.is_matchup() else ("%s = " % p.field)
		assert_str(text).override_failure_message("print is missing %s" % p.key).contains(needle)
	assert_str(text).contains("[loot_tuning.tres]")
	assert_str(text).contains("[runner_stats.tres]")
	assert_str(text).contains("challenge_shards = 7\n")


# --- the F2 overlay ---

func test_overlay_shows_the_raw_kill_count_chance_tally_and_wallet() -> void:
	_field()
	_panel().set_kill_count(42)
	_panel().add_core()
	var lines: Array[String] = _overlay().lines()
	assert_array(lines).contains([
		"Region: Test Field",
		"Kill count: 42 (Plentiful)",
		"Next kill 43: Shard chance 0.700",
		"Shards dropped: 29 / expected 29.4 (ahead -0.4, band 3.0)",
		"Wallet: 1 Cores, 0/10 Shards, 0 Brass Scrap, 0 Wax Seal",
	])


func test_overlay_follows_kills_while_open() -> void:
	_field()
	_overlay().open()
	_kill()
	await get_tree().process_frame
	assert_str(_overlay().label.text).contains("Kill count: 1 (Plentiful)")


func test_overlay_follows_live_curve_tuning() -> void:
	_field()
	_panel().set_value("loot/shard_chance_early", 0.5)
	assert_array(_overlay().lines()).contains(["Next kill 1: Shard chance 0.500"])


func test_overlay_at_camp_shows_no_loot() -> void:
	_camp()
	_panel().add_wax_seal()
	assert_array(_overlay().lines()).is_equal([
		"Debug (F2)",
		"Region: Camp (no loot)",
		"Wallet: 0 Cores, 0/10 Shards, 0 Brass Scrap, 1 Wax Seal",
	])
