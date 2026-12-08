extends GdUnitTestSuite
## Slice 2 chunk 10 (plan section 4.9): the F1 panel's Slice 2 sliders and
## debug buttons, and the F2 overlay, in the real region scenes.
##
## Sliders write into the live Tuning resources, so every test restores them
## with Tuning.load_all(). Region tests use their own GameState on a
## temporary save directory, their own SceneRouter under a host node and a
## seeded loot RNG; the region's panel and overlay find them through the
## region.
##
## Slow half: tests here take 1 s or more each. The rest of this suite is
## in test/scene/debug_tools_test.gd; tools/test.sh dev leaves this folder out.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const RIG: String = "res://scenes/player_rig.tscn"
const DT: float = 1.0 / 60.0
const ORIGIN: Vector2 = Vector2(400, 400)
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
