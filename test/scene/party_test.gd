extends GdUnitTestSuite
## Chunk 3 scene tests: the Player owns a party, Quick-Swap, auto-tag, wipe
## respawn and the Campfire stub.

const DT: float = 1.0 / 60.0
const RIG: String = "res://scenes/player_rig.tscn"
const ARENA: String = "res://scenes/test_arena.tscn"


func after_test() -> void:
	Tuning.load_all()


func _physics_frames(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func _rig() -> Player:
	return scene_runner(RIG).scene() as Player


func _run_steps(p: Player, count: int) -> void:
	for i: int in count:
		p.step(DT, Vector2.ZERO, Vector2.ZERO, false)


func _swap(p: Player) -> void:
	p.step(DT, Vector2.ZERO, Vector2.ZERO, false, true)


# --- party on the player ---

func test_player_builds_a_brute_and_gunslinger_party() -> void:
	var p: Player = _rig()
	assert_str(String(p.party.slots[0].hero_id())).is_equal("brute")
	assert_str(String(p.party.slots[1].hero_id())).is_equal("gunslinger")
	assert_str(String(p.active_hero_id())).is_equal("brute")


func test_each_player_gets_its_own_party() -> void:
	var a: Player = _rig()
	var b: Player = _rig()
	assert_bool(a.party != b.party).is_true()
	a.take_damage(30.0)
	assert_float(b.party.slots[0].health.current).is_equal(140.0)


# --- swap on the player ---

func test_swap_changes_the_active_hero_and_stats() -> void:
	var p: Player = _rig()
	_swap(p)
	assert_str(String(p.active_hero_id())).is_equal("gunslinger")
	assert_float(p.active_stats().move_speed).is_equal(190.0)


func test_swap_emits_the_swapped_signal_with_the_new_index() -> void:
	var p: Player = _rig()
	var seen: Array = []
	p.swapped.connect(func(index: int) -> void: seen.append(index))
	_swap(p)
	assert_array(seen).is_equal([1])


func test_incoming_hero_is_invulnerable_for_a_moment() -> void:
	var p: Player = _rig()
	_swap(p)
	assert_bool(p.is_invulnerable()).is_true()
	assert_float(p.take_damage(10.0)).is_equal(0.0)
	_run_steps(p, 10)  # 0.17 s
	assert_bool(p.is_invulnerable()).is_false()
	assert_float(p.take_damage(10.0)).is_equal(10.0)


func test_swap_is_rejected_during_the_cooldown_and_allowed_after() -> void:
	var p: Player = _rig()
	_swap(p)
	_run_steps(p, 60)
	_swap(p)  # 1 s later: still on cooldown
	assert_str(String(p.active_hero_id())).is_equal("gunslinger")
	_run_steps(p, 60)  # past 2 s
	_swap(p)
	assert_str(String(p.active_hero_id())).is_equal("brute")


func test_swap_cooldown_follows_the_tuning_panel_value() -> void:
	var p: Player = _rig()
	Tuning.globals.swap_cooldown = 1.0
	_swap(p)
	_run_steps(p, 62)
	_swap(p)
	assert_str(String(p.active_hero_id())).is_equal("brute")


func test_dash_cooldown_is_per_hero() -> void:
	var p: Player = _rig()
	p.global_position = Vector2.ZERO
	p.step(DT, Vector2.RIGHT, Vector2.ZERO, true)  # Brute dashes
	_run_steps(p, 10)
	_swap(p)  # Gunslinger takes over; its own dash is ready
	var before: float = p.global_position.x
	p.step(DT, Vector2.RIGHT, Vector2.ZERO, true)
	_run_steps(p, 20)
	assert_float(p.global_position.x - before).is_equal_approx(90.0, 2.0)


func test_stowed_brute_dash_recovers_in_the_background() -> void:
	var p: Player = _rig()
	p.step(DT, Vector2.RIGHT, Vector2.ZERO, true)
	_swap(p)
	_run_steps(p, 80)  # 1.3 s later, the Brute's 1.2 s dash cooldown is over
	assert_bool(p.party.slots[0].dash.cooldown.is_ready()).is_true()


func test_dash_is_cancelled_by_a_swap() -> void:
	var p: Player = _rig()
	p.global_position = Vector2.ZERO
	p.step(DT, Vector2.RIGHT, Vector2.ZERO, true)
	_run_steps(p, 2)
	_swap(p)
	var at_swap: float = p.global_position.x
	_run_steps(p, 20)
	# The Gunslinger stands still: the old dash must not keep carrying it.
	assert_float(p.global_position.x).is_equal_approx(at_swap, 0.5)


func test_hero_color_changes_with_the_active_hero() -> void:
	var p: Player = _rig()
	assert_object(Player.HERO_COLORS[p.active_hero_id()]).is_equal(Player.HERO_COLORS[&"brute"])
	_swap(p)
	assert_object(Player.HERO_COLORS[p.active_hero_id()]).is_equal(Player.HERO_COLORS[&"gunslinger"])
	assert_bool(Player.HERO_COLORS[&"brute"] != Player.HERO_COLORS[&"gunslinger"]).is_true()


# --- damage, auto-tag and wipe on the player ---

func test_auto_tag_through_the_player() -> void:
	var p: Player = _rig()
	p.take_damage(140.0)
	assert_str(String(p.active_hero_id())).is_equal("gunslinger")


func test_wipe_respawns_heals_and_signals_once() -> void:
	var p: Player = _rig()
	p.spawn_position = Vector2(40, 60)
	p.global_position = Vector2(300, 200)
	var count: Array = [0]
	p.wiped.connect(func() -> void: count[0] += 1)
	p.take_damage(140.0)
	_run_steps(p, 15)
	p.take_damage(80.0)
	assert_int(count[0]).is_equal(1)
	assert_vector(p.global_position).is_equal(Vector2(40, 60))
	assert_float(p.party.slots[0].health.current).is_equal(140.0)
	assert_float(p.party.slots[1].health.current).is_equal(80.0)
	assert_str(String(p.active_hero_id())).is_equal("brute")
	assert_bool(p.party.is_wiped()).is_false()


func test_spawn_position_is_where_the_player_started() -> void:
	var runner: GdUnitSceneRunner = scene_runner(ARENA)
	var p: Player = (runner.scene() as TestArena).get_node("PlayerRig") as Player
	assert_vector(p.spawn_position).is_equal(Vector2(112, 368))


# --- campfire ---

func _arena_player() -> Array:
	var runner: GdUnitSceneRunner = scene_runner(ARENA)
	var arena: TestArena = runner.scene() as TestArena
	await _physics_frames(3)
	return [runner, arena, arena.get_node("PlayerRig") as Player, arena.get_node("Campfire") as Campfire]


func test_campfire_heals_and_revives_both_heroes() -> void:
	var got: Array = await _arena_player()
	var p: Player = got[2]
	var fire: Campfire = got[3]
	p.take_damage(140.0)  # Brute down, Gunslinger active
	_run_steps(p, 15)
	p.take_damage(30.0)
	p.global_position = fire.global_position + Vector2(20, 0)
	await _physics_frames(3)
	assert_bool(p.try_interact()).is_true()
	assert_float(p.party.slots[0].health.current).is_equal(140.0)
	assert_float(p.party.slots[1].health.current).is_equal(80.0)


func test_campfire_resets_cooldowns() -> void:
	var got: Array = await _arena_player()
	var p: Player = got[2]
	var fire: Campfire = got[3]
	_swap(p)
	p.party.slots[0].skill_cd.start()
	p.global_position = fire.global_position + Vector2(20, 0)
	await _physics_frames(3)
	p.try_interact()
	assert_bool(p.party.swap_cd.is_ready()).is_true()
	assert_bool(p.party.slots[0].skill_cd.is_ready()).is_true()


func test_campfire_emits_rested_with_the_player() -> void:
	var got: Array = await _arena_player()
	var p: Player = got[2]
	var fire: Campfire = got[3]
	var who: Array = []
	fire.rested.connect(func(player: Player) -> void: who.append(player))
	p.global_position = fire.global_position + Vector2(20, 0)
	await _physics_frames(3)
	p.try_interact()
	assert_array(who).has_size(1)
	assert_bool(who[0] == p).is_true()


func test_interact_does_nothing_out_of_range() -> void:
	var got: Array = await _arena_player()
	var p: Player = got[2]
	p.take_damage(50.0)
	p.global_position = Vector2(900, 300)
	await _physics_frames(3)
	assert_bool(p.try_interact()).is_false()
	assert_float(p.party.slots[0].health.current).is_equal(90.0)


# --- real input ---

func test_swap_action_swaps_and_the_cooldown_blocks_a_second_press() -> void:
	var runner: GdUnitSceneRunner = scene_runner(RIG)
	var p: Player = runner.scene() as Player
	await _physics_frames(2)
	runner.simulate_action_press("p1_swap")
	await _physics_frames(2)
	runner.simulate_action_release("p1_swap")
	assert_str(String(p.active_hero_id())).is_equal("gunslinger")
	runner.simulate_action_press("p1_swap")  # a few ticks later: still on cooldown
	await _physics_frames(2)
	runner.simulate_action_release("p1_swap")
	assert_str(String(p.active_hero_id())).is_equal("gunslinger")


func test_swap_action_works_again_after_two_seconds() -> void:
	var runner: GdUnitSceneRunner = scene_runner(RIG)
	var p: Player = runner.scene() as Player
	await _physics_frames(2)
	runner.simulate_action_press("p1_swap")
	await _physics_frames(2)
	runner.simulate_action_release("p1_swap")
	await _physics_frames(125)
	runner.simulate_action_press("p1_swap")
	await _physics_frames(2)
	runner.simulate_action_release("p1_swap")
	assert_str(String(p.active_hero_id())).is_equal("brute")


func test_interact_action_uses_the_campfire() -> void:
	var got: Array = await _arena_player()
	var runner: GdUnitSceneRunner = got[0]
	var p: Player = got[2]
	var fire: Campfire = got[3]
	p.take_damage(50.0)
	p.global_position = fire.global_position + Vector2(20, 0)
	await _physics_frames(3)
	runner.simulate_action_press("p1_interact")
	await _physics_frames(2)
	runner.simulate_action_release("p1_interact")
	assert_float(p.party.slots[0].health.current).is_equal(140.0)


func test_player_two_does_not_swap_on_player_one_input() -> void:
	var runner: GdUnitSceneRunner = scene_runner(RIG)
	var p: Player = runner.scene() as Player
	p.player_index = 2
	await _physics_frames(2)
	runner.simulate_action_press("p1_swap")
	await _physics_frames(2)
	runner.simulate_action_release("p1_swap")
	assert_str(String(p.active_hero_id())).is_equal("brute")
