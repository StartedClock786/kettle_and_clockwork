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
