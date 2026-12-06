extends GdUnitTestSuite
## Chunk 11: Slice 1 acceptance.
##
## Part 1 checks the 2P-readiness rules (plan section 3, rule 8): two
## PlayerRigs share the arena, each reads only its own input prefix, enemies
## pick the nearest of the two, every rig owns its camera and HUD, and no
## source file assumes a single player.
##
## Part 2 is the full-arena integration test: the 10-second combo from
## section 1, played in the real arena with simulated input actions only
## (move, aim, skill, swap, attack). Everything runs on its own physics
## processing, so it exercises the same paths as a real playthrough.

const RIG: String = "res://scenes/player_rig.tscn"
const ARENA: String = "res://scenes/test_arena.tscn"
const P1_START: Vector2 = Vector2(112, 368)
const P2_START: Vector2 = Vector2(112, 432)
## The combo must clear Cluster A within this many physics frames, counted
## from the moment the Brute starts charging (plan: "the 10-second combo").
const COMBO_LIMIT_FRAMES: int = 10 * 60


func after_test() -> void:
	Tuning.load_all()
	_release_all()


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func _release_all() -> void:
	for prefix: String in [InputSetup.P1_PREFIX, InputSetup.P2_PREFIX]:
		for action_name: StringName in InputSetup.action_names(prefix):
			Input.action_release(action_name)


## The arena with a second rig (player 2) added before it enters the tree,
## the way a 2P session would build it.
func _two_player_arena() -> GdUnitSceneRunner:
	var arena: TestArena = (load(ARENA) as PackedScene).instantiate() as TestArena
	var p2: Player = (load(RIG) as PackedScene).instantiate() as Player
	p2.name = "PlayerRig2"
	p2.player_index = 2
	p2.position = P2_START
	arena.add_child(p2)
	return scene_runner(auto_free(arena))


func _p1(runner: GdUnitSceneRunner) -> Player:
	return runner.scene().get_node("PlayerRig") as Player


func _p2(runner: GdUnitSceneRunner) -> Player:
	return runner.scene().get_node("PlayerRig2") as Player


# --- 2P readiness: two rigs in one scene ---

func test_two_rigs_run_side_by_side_in_the_arena() -> void:
	var runner: GdUnitSceneRunner = _two_player_arena()
	var p1: Player = _p1(runner)
	var p2: Player = _p2(runner)
	await _frames(30)
	assert_int(get_tree().get_nodes_in_group(&"players").size()).is_equal(2)
	assert_str(p1.input_prefix()).is_equal("p1")
	assert_str(p2.input_prefix()).is_equal("p2")
	# Both have a full party of their own, and neither moved without input.
	assert_object(p1.party).is_not_same(p2.party)
	assert_str(String(p1.active_hero_id())).is_equal("brute")
	assert_str(String(p2.active_hero_id())).is_equal("brute")
	assert_vector(p1.global_position).is_equal(P1_START)
	assert_vector(p2.global_position).is_equal(P2_START)


func test_each_rig_has_its_own_kits() -> void:
	var runner: GdUnitSceneRunner = _two_player_arena()
	var p1: Player = _p1(runner)
	var p2: Player = _p2(runner)
	await _frames(2)
	for i: int in 2:
		assert_object(p1.kits[i]).is_not_null()
		assert_object(p1.kits[i]).is_not_same(p2.kits[i])
		assert_object(p1.kits[i].get_parent()).is_same(p1)
		assert_object(p2.kits[i].get_parent()).is_same(p2)


# --- 2P readiness: input prefixes ---

func test_p1_move_moves_only_player_one() -> void:
	var runner: GdUnitSceneRunner = _two_player_arena()
	var p1: Player = _p1(runner)
	var p2: Player = _p2(runner)
	await _frames(2)
	runner.simulate_action_press("p1_move_right")
	await _frames(20)
	runner.simulate_action_release("p1_move_right")
	assert_float(p1.global_position.x).is_greater(P1_START.x + 30.0)
	assert_vector(p2.global_position).is_equal(P2_START)


func test_p2_move_moves_only_player_two() -> void:
	var runner: GdUnitSceneRunner = _two_player_arena()
	var p1: Player = _p1(runner)
	var p2: Player = _p2(runner)
	await _frames(2)
	runner.simulate_action_press("p2_move_down")
	await _frames(20)
	runner.simulate_action_release("p2_move_down")
	assert_float(p2.global_position.y).is_greater(P2_START.y + 30.0)
	assert_vector(p1.global_position).is_equal(P1_START)


func test_aim_actions_stay_with_their_own_player() -> void:
	var runner: GdUnitSceneRunner = _two_player_arena()
	var p1: Player = _p1(runner)
	var p2: Player = _p2(runner)
	await _frames(2)
	runner.simulate_action_press("p1_aim_up")
	runner.simulate_action_press("p2_aim_down")
	await _frames(2)
	runner.simulate_action_release("p1_aim_up")
	runner.simulate_action_release("p2_aim_down")
	assert_vector(p1.aim_direction()).is_equal(Vector2.UP)
	assert_vector(p2.aim_direction()).is_equal(Vector2.DOWN)


func test_swap_action_swaps_only_its_own_party() -> void:
	var runner: GdUnitSceneRunner = _two_player_arena()
	var p1: Player = _p1(runner)
	var p2: Player = _p2(runner)
	await _frames(2)
	runner.simulate_action_press("p2_swap")
	await _frames(2)
	runner.simulate_action_release("p2_swap")
	assert_str(String(p2.active_hero_id())).is_equal("gunslinger")
	assert_str(String(p1.active_hero_id())).is_equal("brute")
	assert_bool(p1.party.swap_cd.is_ready()).is_true()


func test_dash_action_dashes_only_its_own_player() -> void:
	var runner: GdUnitSceneRunner = _two_player_arena()
	var p1: Player = _p1(runner)
	var p2: Player = _p2(runner)
	await _frames(2)
	runner.simulate_action_press("p1_dash")
	await _frames(2)
	runner.simulate_action_release("p1_dash")
	assert_bool(p1.is_invulnerable()).is_true()
	assert_bool(p2.is_invulnerable()).is_false()


# --- 2P readiness: enemies pick the nearest player ---

func test_awake_enemy_targets_the_nearer_of_two_players() -> void:
	var runner: GdUnitSceneRunner = _two_player_arena()
	var arena: TestArena = runner.scene() as TestArena
	var p1: Player = _p1(runner)
	var p2: Player = _p2(runner)
	var a: EncounterCluster = arena.cluster(&"A")
	a.aggro()
	var walker: Enemy = null
	for e: Enemy in a.members:
		if e is Walker:
			walker = e
			break
	p1.global_position = walker.global_position + Vector2(-150, 0)
	p2.global_position = walker.global_position + Vector2(-300, 0)
	await _frames(3)
	assert_object(walker.target).is_same(p1)
	# Player two steps in closer: the walker turns to them.
	p2.global_position = walker.global_position + Vector2(0, 90)
	await _frames(3)
	assert_object(walker.target).is_same(p2)


func test_either_player_can_wake_a_cluster() -> void:
	var runner: GdUnitSceneRunner = _two_player_arena()
	var arena: TestArena = runner.scene() as TestArena
	var p2: Player = _p2(runner)
	var a: EncounterCluster = arena.cluster(&"A")
	await _frames(3)
	assert_bool(a.is_aggroed()).is_false()
	p2.global_position = a.members[0].global_position + Vector2(-150, 0)
	await _frames(3)
	assert_bool(a.is_aggroed()).is_true()


# --- 2P readiness: own camera and HUD ---

func test_each_rig_has_its_own_camera_and_hud_layer() -> void:
	var runner: GdUnitSceneRunner = _two_player_arena()
	var p1: Player = _p1(runner)
	var p2: Player = _p2(runner)
	await _frames(2)
	var cam1: Camera2D = p1.get_node("Camera2D") as Camera2D
	var cam2: Camera2D = p2.get_node("Camera2D") as Camera2D
	assert_object(cam1).is_not_null()
	assert_object(cam2).is_not_null()
	assert_object(cam1).is_not_same(cam2)
	var hud1: CanvasLayer = p1.get_node("HUD") as CanvasLayer
	var hud2: CanvasLayer = p2.get_node("HUD") as CanvasLayer
	assert_object(hud1).is_not_same(hud2)
	assert_object(p1.hud_view).is_not_same(p2.hud_view)
	assert_object(p1.hud_view.get_parent()).is_same(hud1)
	assert_object(p2.hud_view.get_parent()).is_same(hud2)
	assert_object(p1.wipe_fade).is_not_same(p2.wipe_fade)


func test_arena_sets_camera_limits_on_both_rigs() -> void:
	var runner: GdUnitSceneRunner = _two_player_arena()
	var arena: TestArena = runner.scene() as TestArena
	await _frames(1)
	var size: Vector2 = arena.world_size()
	for p: Player in [_p1(runner), _p2(runner)]:
		var cam: Camera2D = p.get_node("Camera2D") as Camera2D
		assert_int(cam.limit_right).is_equal(int(size.x))
		assert_int(cam.limit_bottom).is_equal(int(size.y))


func test_each_hud_shows_only_its_own_party() -> void:
	var runner: GdUnitSceneRunner = _two_player_arena()
	var p1: Player = _p1(runner)
	var p2: Player = _p2(runner)
	await _frames(2)
	p1.take_damage(30.0)
	runner.simulate_action_press("p2_swap")
	await _frames(2)
	runner.simulate_action_release("p2_swap")
	assert_float(p1.hud_view.model.active_hp).is_equal(110.0)
	assert_str(String(p1.hud_view.model.active_hero)).is_equal("brute")
	assert_bool(p1.hud_view.model.swap_ready).is_true()
	assert_float(p2.hud_view.model.active_hp).is_equal(80.0)
	assert_str(String(p2.hud_view.model.active_hero)).is_equal("gunslinger")
	assert_bool(p2.hud_view.model.swap_ready).is_false()


func test_wipe_fades_only_the_wiping_players_screen() -> void:
	var runner: GdUnitSceneRunner = _two_player_arena()
	var p1: Player = _p1(runner)
	var p2: Player = _p2(runner)
	await _frames(2)
	p2.take_damage(10000.0)
	await _frames(15)  # past the tag-in invulnerability
	p2.take_damage(10000.0)
	assert_bool(p2.wipe_fade.is_playing()).is_true()
	assert_bool(p1.wipe_fade.is_playing()).is_false()
	assert_float(p1.party.active_slot().health.current).is_equal(140.0)


func test_either_players_wipe_resets_the_clusters() -> void:
	var runner: GdUnitSceneRunner = _two_player_arena()
	var arena: TestArena = runner.scene() as TestArena
	var p2: Player = _p2(runner)
	var a: EncounterCluster = arena.cluster(&"A")
	await _frames(2)
	a.aggro()
	assert_bool(a.is_aggroed()).is_true()
	p2.take_damage(10000.0)
	await _frames(15)
	p2.take_damage(10000.0)
	await _frames(2)
	assert_bool(arena.cluster(&"A").is_aggroed()).is_false()


# --- 2P readiness: no single-player assumptions in the source ---

## Every .gd file under [param dir], recursively.
func _scripts(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for sub: String in DirAccess.get_directories_at(dir):
		out.append_array(_scripts(dir.path_join(sub)))
	for file: String in DirAccess.get_files_at(dir):
		if file.ends_with(".gd"):
			out.append(dir.path_join(file))
	return out


func test_source_never_calls_get_first_node_in_group() -> void:
	var files: PackedStringArray = _scripts("res://src")
	assert_int(files.size()).is_greater(40)
	var offenders: Array[String] = []
	for path: String in files:
		var text: String = FileAccess.get_file_as_string(path)
		if text.contains("get_first_node_in_group"):
			offenders.append(path)
	assert_array(offenders).is_empty()


func test_source_never_indexes_the_players_group() -> void:
	# Taking element 0 (or the front) of the players group is the same
	# single-player assumption in another form.
	var regex := RegEx.create_from_string(
		"get_nodes_in_group\\(\\s*&?\"players\"\\s*\\)\\s*(\\[|\\.front\\(|\\.back\\(|\\.pick_random\\()")
	var offenders: Array[String] = []
	for path: String in _scripts("res://src"):
		if regex.search(FileAccess.get_file_as_string(path)) != null:
			offenders.append(path)
	assert_array(offenders).is_empty()


func test_only_input_setup_names_a_player_prefix() -> void:
	# Rule 5: actions are built from the player's prefix, never "p1_..." literals.
	var regex := RegEx.create_from_string("\"p[12]_")
	var offenders: Array[String] = []
	for path: String in _scripts("res://src"):
		if path.ends_with("autoload/input_setup.gd"):
			continue
		if regex.search(FileAccess.get_file_as_string(path)) != null:
			offenders.append(path)
	assert_array(offenders).is_empty()


func test_source_scan_detects_an_offender() -> void:
	# Guards the scans above against passing vacuously.
	var regex := RegEx.create_from_string(
		"get_nodes_in_group\\(\\s*&?\"players\"\\s*\\)\\s*(\\[|\\.front\\(|\\.back\\(|\\.pick_random\\()")
	assert_object(regex.search("var p = get_tree().get_nodes_in_group(&\"players\")[0]")).is_not_null()
	assert_object(regex.search("for n in get_tree().get_nodes_in_group(&\"players\"):")).is_null()
	assert_bool("x.get_first_node_in_group(&\"players\")".contains("get_first_node_in_group")).is_true()


# --- full-arena integration: the 10-second combo ---

const AIM_KEYS: Dictionary = {
	"left": Vector2.LEFT, "right": Vector2.RIGHT, "up": Vector2.UP, "down": Vector2.DOWN,
}


## Presses the p1 keys of one group ("aim" or "move") so they point toward
## [param dir] in 8 directions, releasing the others. Zero releases all.
func _point(group: String, dir: Vector2) -> void:
	for side: String in AIM_KEYS:
		var action_name: StringName = InputSetup.action("p1", "%s_%s" % [group, side])
		var axis: Vector2 = AIM_KEYS[side] as Vector2
		var on: bool = not dir.is_zero_approx() and dir.normalized().dot(axis) > 0.38
		if on:
			Input.action_press(action_name)
		else:
			Input.action_release(action_name)


func _tap_action(runner: GdUnitSceneRunner, action_name: String) -> void:
	runner.simulate_action_press(action_name)
	await _frames(2)
	runner.simulate_action_release(action_name)


func _nearest_alive(from: Vector2, enemies: Array[Enemy]) -> Enemy:
	var best: Enemy = null
	for e: Enemy in enemies:
		if is_instance_valid(e) and e.alive and (best == null
				or from.distance_squared_to(e.global_position) < from.distance_squared_to(best.global_position)):
			best = e
	return best


func test_full_arena_combo_breaks_the_shield_chains_and_clears_cluster_a() -> void:
	var runner: GdUnitSceneRunner = scene_runner(ARENA)
	var arena: TestArena = runner.scene() as TestArena
	var p: Player = arena.get_node("PlayerRig") as Player
	var a: EncounterCluster = arena.cluster(&"A")
	var shielded: Shielded = null
	for e: Enemy in a.members:
		if e is Shielded:
			shielded = e
	assert_object(shielded).is_not_null()
	var members: Array[Enemy] = a.members.duplicate()

	var log: Dictionary = {"cleared": 0, "wiped": 0, "bounces": 0, "shield_hits": [], "labels": []}
	a.cluster_cleared.connect(func(_c: EncounterCluster) -> void: log["cleared"] += 1)
	p.wiped.connect(func() -> void: log["wiped"] += 1)
	shielded.damaged.connect(func(r: DamageResult) -> void: (log["shield_hits"] as Array).append(r))
	var on_added := func(node: Node) -> void:
		if node is Projectile:
			(node as Projectile).bounced.connect(
				func(_t: Node2D, _d: float) -> void: log["bounces"] += 1)
		elif node is DamageNumber:
			# The label text is set right after the node enters the tree.
			(func() -> void:
				if is_instance_valid(node):
					(log["labels"] as Array).append((node as DamageNumber).text)).call_deferred()
	get_tree().node_added.connect(on_added)

	await _frames(2)

	# 1. Walk the Brute up to Cluster A (this wakes it at 200 px).
	_point("move", Vector2.RIGHT)
	var walked: int = 0
	while p.global_position.distance_to(shielded.global_position) > 110.0 and walked < 600:
		await _frames(1)
		walked += 1
	_point("move", Vector2.ZERO)
	assert_int(walked).is_less(600)
	assert_bool(a.is_aggroed()).is_true()

	# 2. Hold E aimed at the shield for a full charge, then release.
	var combo_start: int = Engine.get_physics_frames()
	_point("aim", shielded.global_position - p.global_position)
	runner.simulate_action_press("p1_skill")
	await _frames(52)
	assert_bool((p.active_kit() as BruteKit).charge.is_full()).is_true()
	runner.simulate_action_release("p1_skill")
	await _frames(8)
	assert_bool(shielded.shield.is_broken()).override_failure_message(
		"the charged wave did not break the shield").is_true()
	assert_float(shielded.health.current).is_equal(60.0)
	var hits: Array = log["shield_hits"]
	assert_int(hits.size()).is_equal(1)
	assert_float((hits[0] as DamageResult).final_damage).is_equal(0.0)
	assert_float((hits[0] as DamageResult).absorbed).is_equal(35.0)
	assert_array(log["labels"] as Array).contains(["BREAK"])

	# 3. Quick-Swap to the Gunslinger.
	await _tap_action(runner, "p1_swap")
	assert_str(String(p.active_hero_id())).is_equal("gunslinger")

	# 4. Fan Volley into the crowd, aimed at the nearest enemy.
	var target: Enemy = _nearest_alive(p.global_position, members)
	_point("aim", target.global_position - p.global_position)
	await _tap_action(runner, "p1_skill")
	assert_bool(p.party.active_slot().skill_cd.is_ready()).is_false()

	# 5. Keep shooting at the nearest enemy, backing off when one gets close.
	# One press = one shot (Slice 2 chunk 0b): press for 2 frames, release for 2.
	var mash: int = 0
	while log["cleared"] == 0 and Engine.get_physics_frames() - combo_start < COMBO_LIMIT_FRAMES + 120:
		target = _nearest_alive(p.global_position, members)
		if target == null:
			await _frames(1)
			continue
		var to: Vector2 = target.global_position - p.global_position
		_point("aim", to)
		_point("move", -to if to.length() < 90.0 else Vector2.ZERO)
		if mash % 4 == 0:
			runner.simulate_action_press("p1_attack")
		elif mash % 4 == 2:
			runner.simulate_action_release("p1_attack")
		mash += 1
		await _frames(1)
	runner.simulate_action_release("p1_attack")
	_point("aim", Vector2.ZERO)
	_point("move", Vector2.ZERO)
	var combo_frames: int = Engine.get_physics_frames() - combo_start
	get_tree().node_added.disconnect(on_added)

	assert_int(log["bounces"] as int).override_failure_message(
		"no ricochet bounce happened").is_greater_equal(1)
	assert_int(log["cleared"] as int).is_equal(1)
	assert_bool(a.is_cleared()).is_true()
	assert_int(log["wiped"] as int).is_equal(0)
	assert_int(combo_frames).override_failure_message(
		"combo took %d frames" % combo_frames).is_less_equal(COMBO_LIMIT_FRAMES)
	# Only Cluster A was fought.
	assert_bool(arena.cluster(&"B").is_aggroed()).is_false()
	assert_bool(arena.cluster(&"C").is_aggroed()).is_false()
	print("[slice1 combo] cleared Cluster A in %.2f s with %d bounces" % [combo_frames / 60.0, log["bounces"]])
