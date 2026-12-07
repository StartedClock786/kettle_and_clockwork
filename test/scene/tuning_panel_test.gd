extends GdUnitTestSuite
## Chunk 10: the F1 tuning panel. Hidden by default, toggled with F1; every
## slider writes through to the live Tuning values and gameplay follows on the
## next use; "Print values" outputs every tuned key.

const DT: float = 1.0 / 60.0
const MAIN: String = "res://scenes/main.tscn"
const RIG: String = "res://scenes/player_rig.tscn"
const WALKER: String = "res://scenes/walker.tscn"
const SHIELDED: String = "res://scenes/shielded.tscn"
const ORIGIN: Vector2 = Vector2(400, 400)
const WALKER_HP: float = 40.0
const SHIELDED_HP: float = 60.0


func after_test() -> void:
	Tuning.load_all()


func _panel() -> TuningPanel:
	var panel: TuningPanel = auto_free(TuningPanel.new()) as TuningPanel
	add_child(panel)
	return panel


func _walker(offset: Vector2) -> Walker:
	var w: Walker = auto_free(load(WALKER).instantiate()) as Walker
	add_child(w)
	w.set_physics_process(false)
	w.global_position = ORIGIN + offset
	return w


func _shielded(offset: Vector2) -> Shielded:
	var s: Shielded = auto_free(load(SHIELDED).instantiate()) as Shielded
	add_child(s)
	s.set_physics_process(false)
	s.global_position = ORIGIN + offset
	s.shield.facing = Vector2.LEFT
	return s


## A bare hit from a source standing at [param from].
func _hit(target: Enemy, from: Vector2, damage: float, source_id: StringName = &"brute") -> void:
	var src: Node2D = auto_free(Node2D.new()) as Node2D
	add_child(src)
	src.global_position = from
	var hb: Hitbox = auto_free(Hitbox.new()) as Hitbox
	hb.source = src
	hb.source_id = source_id
	hb.damage = damage
	target.receive_hit(hb)


func _gunslinger() -> Player:
	var p: Player = scene_runner(RIG).scene() as Player
	p.set_physics_process(false)
	p.global_position = ORIGIN
	p.step(DT, Vector2.ZERO, Vector2.ZERO, false, true)  # Quick-Swap
	return p


func _drive(p: Player, ticks: int, attack: bool = false, swap: bool = false) -> void:
	for i: int in ticks:
		p.step(DT, Vector2.ZERO, Vector2.ZERO, false, swap and i == 0, attack, false)
		await get_tree().physics_frame


## A slider value different from the default and on the slider's step.
func _other_value(p: TuningParam, current: float) -> float:
	var target: float = p.max_value if not is_equal_approx(current, p.max_value) else p.min_value
	return snappedf(target, p.step)


# --- visibility and F1 ---

func test_panel_is_hidden_by_default() -> void:
	assert_bool(_panel().is_open()).is_false()


func test_main_scene_has_the_panel_hidden() -> void:
	var main: Node = scene_runner(MAIN).scene()
	var panel: TuningPanel = main.get_node("TuningPanel") as TuningPanel
	assert_object(panel).is_not_null()
	assert_bool(panel.is_open()).is_false()


func test_toggle_opens_and_closes() -> void:
	var panel: TuningPanel = _panel()
	panel.toggle()
	assert_bool(panel.is_open()).is_true()
	panel.toggle()
	assert_bool(panel.is_open()).is_false()


func test_f1_action_toggles_the_panel_in_the_main_scene() -> void:
	var runner: GdUnitSceneRunner = scene_runner(MAIN)
	var panel: TuningPanel = runner.scene().get_node("TuningPanel") as TuningPanel
	runner.simulate_action_pressed(InputSetup.DEBUG_TUNING_PANEL)
	await runner.simulate_frames(2)
	assert_bool(panel.is_open()).is_true()
	runner.simulate_action_pressed(InputSetup.DEBUG_TUNING_PANEL)
	await runner.simulate_frames(2)
	assert_bool(panel.is_open()).is_false()


func test_has_a_slider_for_every_tuning_key() -> void:
	var panel: TuningPanel = _panel()
	for key: String in TuningParams.keys():
		assert_object(panel.sliders.get(key)).override_failure_message("no slider %s" % key).is_not_null()
	assert_int(panel.sliders.size()).is_equal(TuningParams.keys().size())


func test_opening_shows_the_live_values() -> void:
	Tuning.globals.bounce_range = 250.0
	Tuning.matchups.set_taken(&"brute", &"walker", 0.7)
	var panel: TuningPanel = _panel()
	panel.open()
	assert_float((panel.sliders["bounce_range"] as HSlider).value).is_equal(250.0)
	assert_float((panel.sliders["taken/brute/walker"] as HSlider).value).is_equal_approx(0.7, 0.0001)
	assert_str((panel.value_labels["bounce_range"] as Label).text).is_equal("250.00")


func test_opening_does_not_write_anything() -> void:
	var before: String = TuningParams.print_text(Tuning.globals, Tuning.matchups, Tuning.heroes, TuningParams.extra_from(Tuning))
	_panel().open()
	assert_str(TuningParams.print_text(Tuning.globals, Tuning.matchups, Tuning.heroes, TuningParams.extra_from(Tuning))).is_equal(before)


# --- write-through ---

func test_every_slider_writes_through_to_tuning() -> void:
	var panel: TuningPanel = _panel()
	panel.open()
	for p: TuningParam in TuningParams.all():
		var current: float = TuningParams.read(p, Tuning.globals, Tuning.matchups, Tuning.heroes, TuningParams.extra_from(Tuning))
		var target: float = _other_value(p, current)
		assert_bool(panel.set_value(p.key, target)).is_true()
		assert_float(TuningParams.read(p, Tuning.globals, Tuning.matchups, Tuning.heroes, TuningParams.extra_from(Tuning))).override_failure_message(
			"%s did not write through" % p.key).is_equal_approx(target, 0.0001)


func test_max_bounces_slider_writes_a_whole_number() -> void:
	var panel: TuningPanel = _panel()
	panel.set_value("max_bounces", 3.0)
	assert_int(Tuning.globals.max_bounces).is_equal(3)
	assert_str((panel.value_labels["max_bounces"] as Label).text).is_equal("3")


func test_writes_go_to_the_new_resources_after_a_reload() -> void:
	var panel: TuningPanel = _panel()
	Tuning.load_all()
	panel.set_value("shield_absorb", 0.25)
	assert_float(Tuning.globals.shield_absorb).is_equal(0.25)


func test_unknown_key_is_rejected() -> void:
	assert_bool(_panel().set_value("no_such_key", 1.0)).is_false()


# --- live gameplay follows the panel ---

func test_raising_shield_absorb_changes_the_next_front_hit() -> void:
	var panel: TuningPanel = _panel()
	var s: Shielded = _shielded(Vector2(200, 0))
	_hit(s, s.global_position + Vector2(-50, 0), 10.0)
	assert_float(s.health.current).is_equal_approx(SHIELDED_HP - 4.0, 0.0001)
	panel.set_value("shield_absorb", 0.9)
	_hit(s, s.global_position + Vector2(-50, 0), 10.0)
	assert_float(s.health.current).is_equal_approx(SHIELDED_HP - 4.0 - 1.0, 0.0001)


func test_matchup_dealt_slider_changes_damage_to_the_enemy() -> void:
	var panel: TuningPanel = _panel()
	var w: Walker = _walker(Vector2(200, 0))
	panel.set_value("dealt/brute/walker", 1.5)
	_hit(w, w.global_position + Vector2(-30, 0), 10.0)
	assert_float(w.health.current).is_equal_approx(WALKER_HP - 15.0, 0.0001)


func test_matchup_taken_slider_changes_damage_to_the_hero() -> void:
	var panel: TuningPanel = _panel()
	var p: Player = scene_runner(RIG).scene() as Player
	p.set_physics_process(false)
	panel.set_value("taken/brute/walker", 1.5)
	var hb: Hitbox = auto_free(Hitbox.new()) as Hitbox
	hb.source_id = &"walker"
	hb.damage = 10.0
	p.receive_hit(hb)
	assert_float(p.party.active_slot().health.current).is_equal_approx(140.0 - 15.0, 0.0001)


func test_swap_cooldown_slider_applies_to_the_next_swap() -> void:
	var panel: TuningPanel = _panel()
	var p: Player = scene_runner(RIG).scene() as Player
	p.set_physics_process(false)
	panel.set_value("swap_cooldown", 0.5)
	await _drive(p, 1, false, true)
	assert_str(String(p.active_hero_id())).is_equal("gunslinger")
	await _drive(p, 31)  # just over 0.5 s
	await _drive(p, 1, false, true)
	assert_str(String(p.active_hero_id())).is_equal("brute")


func test_bounce_range_slider_lets_the_next_shot_reach_further() -> void:
	var panel: TuningPanel = _panel()
	var p: Player = _gunslinger()
	_walker(Vector2(120, 0))
	var other: Walker = _walker(Vector2(120, 180))  # 180 px from the first
	panel.set_value("bounce_range", 200.0)
	await _drive(p, 1, true)
	await _drive(p, 70)
	assert_float(other.health.current).is_equal_approx(WALKER_HP - 8.0, 0.0001)


func test_max_bounces_slider_adds_a_bounce_to_the_next_shot() -> void:
	var panel: TuningPanel = _panel()
	var p: Player = _gunslinger()
	_walker(Vector2(120, 0))
	var second: Walker = _walker(Vector2(120, 100))
	var third: Walker = _walker(Vector2(120, 200))
	panel.set_value("max_bounces", 2.0)
	await _drive(p, 1, true)
	await _drive(p, 70)
	assert_float(second.health.current).is_equal_approx(WALKER_HP - 8.0, 0.0001)
	assert_float(third.health.current).is_equal_approx(WALKER_HP - 6.4, 0.0001)


func _brute() -> Player:
	var p: Player = scene_runner(RIG).scene() as Player
	p.set_physics_process(false)
	p.global_position = ORIGIN
	return p


func _charged_wave(p: Player) -> void:
	for i: int in 48:
		p.step(DT, Vector2.ZERO, Vector2.ZERO, false, false, false, true)
		await get_tree().physics_frame
	for i: int in 11:
		p.step(DT, Vector2.ZERO, Vector2.ZERO, false, false, false, false)
		await get_tree().physics_frame


func test_charge_cone_slider_widens_the_next_charged_wave() -> void:
	var panel: TuningPanel = _panel()
	var p: Player = _brute()
	var behind: Walker = _walker(Vector2(-60, 0))
	panel.set_value("charge_cone_deg", 360.0)
	await _charged_wave(p)
	assert_float(behind.health.current).is_equal(WALKER_HP - 35.0)


func test_shield_block_half_width_slider_changes_the_next_waves_cover() -> void:
	var panel: TuningPanel = _panel()
	var p: Player = _brute()
	_shielded(Vector2(60, 12))  # 12 px off the line to the Walker: covered at 24
	var behind: Walker = _walker(Vector2(120, 0))
	panel.set_value("shield_block_half_width", 5.0)
	await _charged_wave(p)
	assert_float(behind.health.current).is_equal(WALKER_HP - 35.0)


# --- print values ---

func test_print_button_outputs_every_tuned_key() -> void:
	var panel: TuningPanel = _panel()
	panel.set_value("bounce_range", 180.0)
	var printed: Array = []
	panel.values_printed.connect(func(text: String) -> void: printed.append(text))
	panel.print_button.pressed.emit()
	assert_int(printed.size()).is_equal(1)
	var text: String = printed[0] as String
	for p: TuningParam in TuningParams.all():
		var needle: String = ("\"%s\": " % p.field) if p.is_matchup() else ("%s = " % p.field)
		assert_str(text).override_failure_message("print is missing %s" % p.key).contains(needle)
	assert_str(text).contains("bounce_range = 180.0")


func test_set_value_writes_before_the_panel_is_ever_opened() -> void:
	# The sliders start at their minimum; setting the minimum must still write.
	Tuning.globals.shield_absorb = 0.6
	_panel().set_value("shield_absorb", 0.0)
	assert_float(Tuning.globals.shield_absorb).is_equal(0.0)
