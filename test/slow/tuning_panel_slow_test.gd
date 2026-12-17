extends GdUnitTestSuite
## Chunk 10: the F1 tuning panel. Hidden by default, toggled with F1; every
## slider writes through to the live Tuning values and gameplay follows on the
## next use; "Print values" outputs every tuned key.
##
## Slow half: tests here take 1 s or more each. The rest of this suite is
## in test/scene/tuning_panel_test.gd; tools/test.sh dev leaves this folder out.

const DT: float = 1.0 / 60.0
const RIG: String = "res://scenes/player_rig.tscn"
const WALKER: String = "res://scenes/walker.tscn"
const ORIGIN: Vector2 = Vector2(400, 400)
const WALKER_HP: float = 40.0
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
const MAIN: String = "res://scenes/main.tscn"
const SHIELDED: String = "res://scenes/shielded.tscn"
const SHIELDED_HP: float = 60.0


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


## A slider value different from the default and on the slider's step.
func _other_value(p: TuningParam, current: float) -> float:
	var target: float = p.max_value if not is_equal_approx(current, p.max_value) else p.min_value
	return snappedf(target, p.step)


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
