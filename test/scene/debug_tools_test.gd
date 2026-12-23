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
## Tests of 0.2 s or more (16 Dec 2026 timing) are in test/slow/debug_tools_slow_test.gd;
## tools/test.sh dev leaves that folder out.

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
	menu.select_item("Ledger")
	menu.choose()
	var lines: Array[String] = menu.info_lines()
	menu.close()
	return lines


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


func test_overlay_at_camp_shows_no_loot() -> void:
	_camp()
	_panel().add_wax_seal()
	assert_array(_overlay().lines()).is_equal([
		"Debug (F2)",
		"Region: Camp (no loot)",
		"Wallet: 0 Cores, 0/10 Shards, 0 Gear Scrap, 1 Wax Seal, 0 Brass, 0 Tonics",
		"Phase: Day",  # Slice 4 section 4.11
	])
