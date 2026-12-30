extends GdUnitTestSuite
## The Vampire cannot cross running water, as a playable hero either (user,
## 29 Dec 2026), in the real Citadel: held back by the falls and the Wharf's
## river, over the bridges, never swapped in in the water; the others wade.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const VAMPIRE: StringName = &"vampire"
const FRONT := Vector2(3200, 6520)
const BEHIND := Vector2(3140, 6400)

var _dir: String
var _gs: Node
var _router: Node


func before_test() -> void:
	_dir = create_temp_dir("water_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	var host: Node2D = auto_free(Node2D.new())
	add_child(host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, host)
	add_child(_router)


func after_test() -> void:
	SaveStoreTestHelper.remove_tree(_dir)


func _region() -> Region:
	return _router.current_region() as Region


func _p(index: int = 1) -> Player:
	return _region().player(index)


func _falls() -> FallsCurtain:
	return _region().get_node("FallsCurtain") as FallsCurtain


## [param scene] after the rescue, player 1 with [param party].
func _load(party: Array[StringName], stopped: bool = false, players: int = 1,
		scene: StringName = WorldMap.CITADEL) -> void:
	_gs.player_count = players
	_gs.new_game()
	_router.start_game()
	_gs.data.roster.append(VAMPIRE)
	_gs.data.set_flag(FallsCurtain.LEDGE_FLAG, true)
	_gs.data.set_flag(FallsCurtain.STOPPED_FLAG, stopped)
	_gs.set_party(1, party)
	if players > 1:
		_gs.set_party(2, [&"brute", &"gunslinger"] as Array[StringName])
	_router.go_to(scene, WorldMap.CITADEL_ENTRY_SPAWN if scene == WorldMap.CITADEL else &"door")
	for p: Player in _region().players():
		p.set_physics_process(false)
	await _frames(2)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## Walks player 1 from [param from] towards [param dir] for [param ticks],
## dashing now and then.
func _walk(from: Vector2, dir: Vector2, ticks: int, dash: bool = false) -> Vector2:
	_p().global_position = from
	for i: int in ticks:
		_p().step(1.0 / 60.0, dir, dir, dash and i % 10 == 0)
		if _p().active_hero_id() == VAMPIRE:
			assert_float(_depth(_p().global_position)).is_less_equal(0.0)
	return _p().global_position


func _depth(at: Vector2) -> float:
	return RunningWater.depth(_region(), at)


## Walks down onto the cell's way out.
func _walk_out() -> void:
	for i: int in 60:
		if String(_router.current_scene_id) != "water_gaol":
			break
		_p().step(1.0 / 60.0, Vector2.DOWN, Vector2.DOWN, false)
		await get_tree().physics_frame
	await _frames(3)


func test_the_vampire_is_stopped_at_the_river_and_remarks_on_it_once() -> void:
	await _load([VAMPIRE, &"brute"])
	for x: float in [3600.0, 4500.0, 7500.0, 9400.0]:
		for dash: bool in [false, true]:
			assert_float(_walk(Vector2(x, 6600), Vector2.DOWN, 90, dash).y).is_less(6770.0)
			assert_float(_walk(Vector2(x, 6920), Vector2.UP, 90, dash).y).is_greater(6740.0)
		if x == 3600.0:
			assert_str(_p().speech_bubble.text).is_equal(RunningWater.RIVER_LINE)
			assert_bool(_gs.data.flag(RunningWater.RIVER_FLAG)).is_true()
			_p().speech_bubble.text = ""
	assert_str(_p().speech_bubble.text).is_not_equal(RunningWater.RIVER_LINE)


func test_the_vampire_is_stopped_at_the_falls_and_says_why() -> void:
	await _load([VAMPIRE, &"brute"])
	_walk(RunningWater.WEST_BANK, Vector2(1, -0.6), 90, true)
	assert_float(_p().global_position.distance_to(_falls().door.global_position)).is_greater(60.0)
	assert_str(_p().speech_bubble.text).is_equal(RunningWater.STOPPED_LINE)
	await _frames(3)
	assert_bool(_falls().door.monitoring).is_false()


func test_the_dash_strike_does_not_carry_the_vampire_over() -> void:
	await _load([VAMPIRE, &"brute"])
	_p().global_position = Vector2(4500, 6690)
	(_p().active_kit() as VampireKit).start_strike(Vector2.DOWN)
	assert_bool((_p().active_kit() as VampireKit).is_lunging()).is_true()
	for i: int in 30:
		_p().step(1.0 / 60.0, Vector2.ZERO, Vector2.DOWN, false)
	assert_float(_p().global_position.y).is_less(6770.0)
	assert_float(_depth(_p().global_position)).is_less_equal(0.0)


func test_the_bridges_carry_the_vampire_over() -> void:
	await _load([VAMPIRE, &"brute"])
	assert_float(_walk(Vector2(5760, 6620), Vector2.DOWN, 110).y).is_greater(6880.0)
	_gs.data.set_flag(Drawbridge.CITADEL_FLAG, true)
	_router.go_to(&"water_gaol", &"door")
	_router.go_to(WorldMap.CITADEL, WorldMap.CITADEL_ENTRY_SPAWN)
	_p().set_physics_process(false)
	await _frames(2)
	assert_float(_walk(Vector2(10700, 7392), Vector2.RIGHT, 340).x).is_greater(11560.0)


## However one runs and dashes along the banks, the Vampire neither gets wet nor
## gets stuck.
func test_along_the_banks_the_vampire_never_gets_wet_or_stuck() -> void:
	await _load([VAMPIRE, &"brute"])
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for from: Vector2 in [Vector2(3050, 6560), Vector2(3400, 6600), Vector2(4500, 6680), Vector2(3300, 6860),
			Vector2(5580, 6660), Vector2(10600, 6680)]:
		var dir := Vector2.DOWN
		_p().global_position = from
		for i: int in 600:
			if i % 25 == 0:
				dir = Vector2.from_angle(rng.randf() * TAU)
			_p().step(1.0 / 60.0, dir, dir, i % 40 == 0)
			assert_float(_depth(_p().global_position)).is_less_equal(0.0)
		# Free: in some direction there is room to walk.
		var at: Vector2 = _p().global_position
		var best: float = 0.0
		for k: int in 8:
			best = maxf(best, _walk(at, Vector2.from_angle(TAU * k / 8.0), 20).distance_to(at))
		assert_float(best).is_greater(40.0)


func test_the_others_still_wade_and_use_the_ledge() -> void:
	await _load([&"brute", VAMPIRE])
	assert_float(_walk(Vector2(4500, 6600), Vector2.DOWN, 120).y).is_greater(6860.0)
	assert_float(_walk(FRONT + Vector2(-60, 0), Vector2.UP, 70).y).is_less(6400.0)
	await _frames(2)
	assert_bool(_falls().door.monitoring).is_true()


func test_no_swap_to_the_vampire_in_the_water() -> void:
	await _load([&"brute", VAMPIRE])
	for at: Vector2 in [BEHIND, Vector2(4500, 6750), FRONT]:
		_p().global_position = at
		assert_bool(_p().request_swap()).is_false()
		assert_str(_p().speech_bubble.text).is_equal(RunningWater.SWAP_LINES[&"brute"])
	assert_str(String(_p().active_hero_id())).is_equal("brute")
	# Nothing used up: on dry land it works at once.
	_p().global_position = Vector2(4500, 6600)
	assert_bool(_p().request_swap()).is_true()


## The Guide leads the Vampire over the Stair Bridge, the others through the water.
func test_the_vampires_way_goes_round_and_reaches_the_whole_wharf() -> void:
	await _load([VAMPIRE, &"brute"])
	var grid: GuideGrid = _region().guide_grid(true)
	var south := Vector2(4500, 6900)
	assert_float(GuideGrid.length_of(_region().guide_grid().route(Vector2(4500, 6600), south))).is_less(400.0)
	assert_float(GuideGrid.length_of(grid.route(Vector2(4500, 6600), south))).is_greater(2000.0)
	for at: Vector2 in [RunningWater.WEST_BANK, Vector2(3420, 6560), Vector2(9400, 6600), Vector2(10600, 6900),
			Vector2(5760, 6400), _region().get_node("VampireRescue").global_position]:
		assert_float(_depth(at)).override_failure_message(str(at)).is_less_equal(0.0)
		assert_array(grid.route(Vector2(5760, 7900), at)).override_failure_message(str(at)).is_not_empty()


## Freed, the Vampire steps out on the west bank, and walks to the quay round
## the river's bend.
func test_out_of_the_dry_gaol_the_vampire_stands_on_the_west_bank() -> void:
	await _load([VAMPIRE, &"brute"], true, 1, &"water_gaol")
	_router.go_to(WorldMap.CITADEL, &"water_gaol_door")
	assert_vector(_p().global_position).is_equal(RunningWater.WEST_BANK)
	var walk: ScriptedWalk = (_region().get_node("VampireRescue") as VampireRescue).play_quay_walk(_p())
	for i: int in 600:
		if walk.done:
			break
		walk.advance(1.0 / 60.0)
		assert_float(_depth(_p().global_position)).is_less_equal(0.0)
	assert_float(walk.elapsed).is_less(ScriptedWalk.MAX_TIME)


func test_a_partner_falling_in_the_water_leaves_the_vampire_on_the_bank() -> void:
	for at: Vector2 in [BEHIND, Vector2(4500, 6750)]:
		await _load([&"brute", VAMPIRE])
		_p().global_position = at
		_p().take_damage(9999.0)
		assert_str(String(_p().active_hero_id())).is_equal("vampire")
		_p().step(1.0 / 60.0, Vector2.ZERO, Vector2.ZERO, false)
		assert_float(_depth(_p().global_position)).is_less_equal(0.0)
		if at == BEHIND:
			assert_vector(_p().global_position).is_equal(RunningWater.WEST_BANK)
		else:
			assert_float(_p().global_position.distance_to(at)).is_less(120.0)


## In the cell the Vampire may come out, but not leave (user, 29 Dec 2026).
func test_in_the_cell_swap_to_the_vampire_but_do_not_leave_with_her() -> void:
	await _load([&"brute", VAMPIRE], false, 1, &"water_gaol")
	assert_bool(_p().request_swap()).is_true()
	assert_str(String(_p().active_hero_id())).is_equal("vampire")
	await _frames(3)
	await _walk_out()
	assert_str(String(_router.current_scene_id)).is_equal("water_gaol")
	assert_str(_p().speech_bubble.text).is_equal(RunningWater.SHUT_IN_LINE)
	# The partner, already on the mat, walks out at once.
	_p().party.swap_cd.reset()
	assert_bool(_p().request_swap()).is_true()
	await _frames(5)
	assert_str(String(_router.current_scene_id)).is_equal("citadel")
	assert_str(String(_p().active_hero_id())).is_equal("brute")


func test_the_vampire_leaves_the_cell_while_the_falls_are_dry() -> void:
	await _load([VAMPIRE, &"brute"], true, 1, &"water_gaol")
	await _walk_out()
	assert_str(String(_router.current_scene_id)).is_equal("citadel")


func test_player_two_does_not_take_the_vampire_out_of_the_cell() -> void:
	await _load([VAMPIRE, &"brute"], false, 2, &"water_gaol")
	_p(2).global_position = Vector2(256, 272)
	await _frames(5)
	assert_str(String(_router.current_scene_id)).is_equal("water_gaol")
	assert_str(_p(1).speech_bubble.text).is_equal(RunningWater.SHUT_IN_LINE)


## A door takes both players along, so it waits until nobody is the Vampire.
func test_player_two_does_not_take_the_vampire_into_the_gaol() -> void:
	await _load([VAMPIRE, &"brute"], false, 2)
	_p(1).global_position = Vector2(3300, 6700)
	_p(2).global_position = _falls().door.global_position
	await _frames(5)
	assert_str(String(_router.current_scene_id)).is_equal("citadel")
	assert_str(_p(1).speech_bubble.text).is_equal(RunningWater.STOPPED_LINE)
	assert_bool(_p(1).request_swap()).is_true()
	await _frames(5)
	assert_str(String(_router.current_scene_id)).is_equal("water_gaol")
