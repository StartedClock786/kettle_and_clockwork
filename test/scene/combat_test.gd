extends GdUnitTestSuite
## Chunk 4: hit/hurt components, matchup damage both ways, damage numbers and
## the Walker.

const DT: float = 1.0 / 60.0
const RIG: String = "res://scenes/player_rig.tscn"
const WALKER: String = "res://scenes/walker.tscn"
const ARENA: String = "res://scenes/test_arena.tscn"


func after_test() -> void:
	Tuning.load_all()


func _physics_frames(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func _circle(radius: float) -> CollisionShape2D:
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius
	shape.shape = circle
	return shape


func _world() -> Node2D:
	var world: Node2D = auto_free(Node2D.new())
	add_child(world)
	return world


func _hurtbox(world: Node2D, layer: int, at: Vector2) -> Hurtbox:
	var h := Hurtbox.new()
	h.collision_layer = layer
	h.add_child(_circle(10.0))
	world.add_child(h)
	h.global_position = at
	return h


func _hitbox(world: Node2D, layer: int, mask: int, at: Vector2) -> Hitbox:
	var h := Hitbox.new()
	h.collision_layer = layer
	h.collision_mask = mask
	h.damage = 10.0
	h.source_id = &"walker"
	h.add_child(_circle(14.0))
	world.add_child(h)
	h.global_position = at
	return h


func _count_hits(hurtbox: Hurtbox) -> Array:
	var counter: Array = [0]
	hurtbox.hit_received.connect(func(_hb: Hitbox) -> void: counter[0] += 1)
	return counter


## Scene roots are added under /root, which every test shares, so numbers from
## earlier tests can still be floating there. Take a snapshot before acting,
## then ask only for the numbers created since.
func _known_numbers(parent: Node) -> Dictionary:
	var known: Dictionary = {}
	for child: Node in parent.get_children():
		if child is DamageNumber:
			known[child.get_instance_id()] = true
	return known


func _fresh_numbers(parent: Node, known: Dictionary) -> Array[DamageNumber]:
	var out: Array[DamageNumber] = []
	for child: Node in parent.get_children():
		if child is DamageNumber and not known.has(child.get_instance_id()):
			out.append(child as DamageNumber)
	return out


# --- hitbox / hurtbox ---

func test_enemy_attack_hits_player_hurtboxes_only() -> void:
	var world: Node2D = _world()
	var on_player: Hurtbox = _hurtbox(world, CollisionLayers.PLAYERS, Vector2(5, 0))
	var on_enemy: Hurtbox = _hurtbox(world, CollisionLayers.ENEMIES, Vector2(0, 5))
	var on_world: Hurtbox = _hurtbox(world, CollisionLayers.WORLD, Vector2(-5, 0))
	var player_hits: Array = _count_hits(on_player)
	var enemy_hits: Array = _count_hits(on_enemy)
	var world_hits: Array = _count_hits(on_world)
	var attack: Hitbox = _hitbox(world, CollisionLayers.ENEMY_ATTACKS, CollisionLayers.PLAYERS, Vector2.ZERO)
	attack.activate()
	await _physics_frames(4)
	assert_int(player_hits[0]).is_equal(1)
	assert_int(enemy_hits[0]).is_equal(0)
	assert_int(world_hits[0]).is_equal(0)


func test_player_attack_hits_enemy_hurtboxes_only() -> void:
	var world: Node2D = _world()
	var on_player: Hurtbox = _hurtbox(world, CollisionLayers.PLAYERS, Vector2(5, 0))
	var on_enemy: Hurtbox = _hurtbox(world, CollisionLayers.ENEMIES, Vector2(0, 5))
	var player_hits: Array = _count_hits(on_player)
	var enemy_hits: Array = _count_hits(on_enemy)
	var attack: Hitbox = _hitbox(world, CollisionLayers.PLAYER_ATTACKS, CollisionLayers.ENEMIES, Vector2.ZERO)
	attack.activate()
	await _physics_frames(4)
	assert_int(enemy_hits[0]).is_equal(1)
	assert_int(player_hits[0]).is_equal(0)


func test_inactive_hitbox_hits_nothing() -> void:
	var world: Node2D = _world()
	var target: Hurtbox = _hurtbox(world, CollisionLayers.PLAYERS, Vector2(5, 0))
	var hits: Array = _count_hits(target)
	_hitbox(world, CollisionLayers.ENEMY_ATTACKS, CollisionLayers.PLAYERS, Vector2.ZERO)
	await _physics_frames(6)
	assert_int(hits[0]).is_equal(0)


func test_one_hit_per_target_per_activation() -> void:
	var world: Node2D = _world()
	var target: Hurtbox = _hurtbox(world, CollisionLayers.PLAYERS, Vector2(5, 0))
	var hits: Array = _count_hits(target)
	var attack: Hitbox = _hitbox(world, CollisionLayers.ENEMY_ATTACKS, CollisionLayers.PLAYERS, Vector2.ZERO)
	attack.activate()
	await _physics_frames(20)  # overlapping for many ticks
	assert_int(hits[0]).is_equal(1)


func test_a_new_activation_can_hit_the_same_target_again() -> void:
	var world: Node2D = _world()
	var target: Hurtbox = _hurtbox(world, CollisionLayers.PLAYERS, Vector2(5, 0))
	var hits: Array = _count_hits(target)
	var attack: Hitbox = _hitbox(world, CollisionLayers.ENEMY_ATTACKS, CollisionLayers.PLAYERS, Vector2.ZERO)
	attack.activate()
	await _physics_frames(6)
	attack.deactivate()
	await _physics_frames(2)
	attack.activate()
	await _physics_frames(6)
	assert_int(hits[0]).is_equal(2)


func test_every_overlapped_target_is_hit_once() -> void:
	var world: Node2D = _world()
	var a: Hurtbox = _hurtbox(world, CollisionLayers.PLAYERS, Vector2(8, 0))
	var b: Hurtbox = _hurtbox(world, CollisionLayers.PLAYERS, Vector2(-8, 0))
	var hits_a: Array = _count_hits(a)
	var hits_b: Array = _count_hits(b)
	var attack: Hitbox = _hitbox(world, CollisionLayers.ENEMY_ATTACKS, CollisionLayers.PLAYERS, Vector2.ZERO)
	attack.activate()
	await _physics_frames(8)
	assert_int(hits_a[0]).is_equal(1)
	assert_int(hits_b[0]).is_equal(1)


func test_the_hit_carries_the_hitbox() -> void:
	var world: Node2D = _world()
	var target: Hurtbox = _hurtbox(world, CollisionLayers.PLAYERS, Vector2(5, 0))
	var seen: Array = []
	target.hit_received.connect(func(hb: Hitbox) -> void: seen.append(hb))
	var attack: Hitbox = _hitbox(world, CollisionLayers.ENEMY_ATTACKS, CollisionLayers.PLAYERS, Vector2.ZERO)
	attack.activate()
	await _physics_frames(4)
	assert_array(seen).has_size(1)
	assert_bool(seen[0] == attack).is_true()
	assert_float((seen[0] as Hitbox).damage).is_equal(10.0)
	assert_str(String((seen[0] as Hitbox).source_id)).is_equal("walker")


func test_hitbox_ignores_overlapping_bodies_that_are_not_hurtboxes() -> void:
	var world: Node2D = _world()
	var body := StaticBody2D.new()
	body.collision_layer = CollisionLayers.PLAYERS
	body.add_child(_circle(10.0))
	world.add_child(body)
	var attack: Hitbox = _hitbox(world, CollisionLayers.ENEMY_ATTACKS, CollisionLayers.PLAYERS, Vector2.ZERO)
	var emitted: Array = [0]
	attack.hit.connect(func(_h: Hurtbox) -> void: emitted[0] += 1)
	attack.activate()
	await _physics_frames(6)
	assert_int(emitted[0]).is_equal(0)


# --- Walker setup ---

func _walker() -> Walker:
	return scene_runner(WALKER).scene() as Walker


func test_walker_uses_the_walker_stats() -> void:
	var w: Walker = _walker()
	assert_str(String(w.enemy_id)).is_equal("walker")
	assert_float(w.health.max_hp).is_equal(40.0)
	assert_float(w.stats.move_speed).is_equal(70.0)
	assert_bool(w.is_in_group(&"enemies")).is_true()


func test_walker_collision_layers() -> void:
	var w: Walker = _walker()
	assert_int(w.collision_layer).is_equal(CollisionLayers.ENEMIES)
	assert_int(w.collision_mask).is_equal(CollisionLayers.WORLD | CollisionLayers.ENEMIES)
	var hit_box: Hitbox = w.get_node("Hitbox") as Hitbox
	assert_int(hit_box.collision_layer).is_equal(CollisionLayers.ENEMY_ATTACKS)
	assert_int(hit_box.collision_mask).is_equal(CollisionLayers.PLAYERS)
	var hurt_box: Hurtbox = w.get_node("Hurtbox") as Hurtbox
	assert_int(hurt_box.collision_layer).is_equal(CollisionLayers.ENEMIES)


func test_player_hurtbox_is_on_the_players_layer() -> void:
	var p: Player = scene_runner(RIG).scene() as Player
	var hurt_box: Hurtbox = p.get_node("Hurtbox") as Hurtbox
	assert_int(hurt_box.collision_layer).is_equal(CollisionLayers.PLAYERS)
	assert_int(hurt_box.collision_mask).is_equal(0)


# --- Walker targeting and chasing ---

func _add_player(at: Vector2) -> Player:
	var p: Player = auto_free(load(RIG).instantiate()) as Player
	add_child(p)
	p.global_position = at
	return p


func test_walker_targets_the_nearest_of_two_players() -> void:
	var w: Walker = _walker()
	w.global_position = Vector2.ZERO
	var far: Player = _add_player(Vector2(400, 0))
	var near: Player = _add_player(Vector2(250, 0))
	w.step(DT)
	assert_bool(w.target == near).is_true()
	near.global_position = Vector2(900, 0)
	w.step(DT)
	assert_bool(w.target == far).is_true()


func test_walker_with_no_players_stands_still() -> void:
	var w: Walker = _walker()
	w.global_position = Vector2(30, 30)
	w.step(DT)
	assert_object(w.target).is_null()
	assert_vector(w.global_position).is_equal(Vector2(30, 30))


func test_walker_walks_toward_the_player_at_its_speed() -> void:
	var w: Walker = _walker()
	w.global_position = Vector2.ZERO
	_add_player(Vector2(1000, 0))
	for i: int in 60:
		w.step(DT)
	assert_float(w.global_position.x).is_equal_approx(70.0, 0.5)
	assert_float(w.global_position.y).is_equal_approx(0.0, 0.001)


func test_walker_stops_and_winds_up_when_in_range() -> void:
	var w: Walker = _walker()
	w.global_position = Vector2.ZERO
	_add_player(Vector2(30, 0))
	w.step(DT)
	assert_int(w.cycle.state).is_equal(MeleeCycle.State.WINDUP)
	var at: Vector2 = w.global_position
	for i: int in 10:
		w.step(DT)
	assert_vector(w.global_position).is_equal(at)


func test_walker_locks_its_attack_direction_when_the_windup_starts() -> void:
	var w: Walker = _walker()
	w.global_position = Vector2.ZERO
	var p: Player = _add_player(Vector2(0, 30))
	w.step(DT)
	assert_vector(w.facing).is_equal(Vector2.DOWN)
	p.global_position = Vector2(30, 0)  # player slips to the side during the wind-up
	w.step(DT)
	assert_vector(w.facing).is_equal(Vector2.DOWN)


func test_walker_is_blocked_by_the_arena_wall() -> void:
	var runner: GdUnitSceneRunner = scene_runner(ARENA)
	var arena: TestArena = runner.scene() as TestArena
	await _physics_frames(3)
	var w: Walker = arena.get_node("ClusterA/Walker") as Walker
	var p: Player = arena.get_node("PlayerRig") as Player
	w.dormant = false  # awake, so it chases into the wall
	w.global_position = arena.tile_center(Vector2i(TestArena.COLS - 4, 10))
	p.global_position = arena.tile_center(Vector2i(TestArena.COLS - 1, 10))  # inside the wall tile
	var start_x: float = w.global_position.x
	for i: int in 100:
		w.step(DT)
	assert_float(w.global_position.x).is_greater(start_x + 30.0)  # it did walk
	assert_float(w.global_position.x).is_less(arena.world_size().x - 32.0)


func test_walker_stands_still_between_attacks_while_in_range() -> void:
	var w: Walker = _walker()
	w.global_position = Vector2.ZERO
	_add_player(Vector2(28, 0))
	for i: int in 40:  # first attack finished (about tick 32), now cooling down
		w.step(DT)
	assert_int(w.cycle.state).is_equal(MeleeCycle.State.CHASE)
	var at: Vector2 = w.global_position
	for i: int in 30:  # still before the second attack at tick 73
		w.step(DT)
	assert_int(w.cycle.state).is_equal(MeleeCycle.State.CHASE)
	assert_vector(w.global_position).is_equal(at)


func test_walker_killed_mid_swing_does_not_hit() -> void:
	var runner: GdUnitSceneRunner = scene_runner(WALKER)
	var w: Walker = runner.scene() as Walker
	w.global_position = Vector2.ZERO
	var p: Player = _add_player(Vector2(28, 0))
	var guard: int = 0
	while w.cycle.state != MeleeCycle.State.STRIKE and guard < 80:
		await _physics_frames(1)
		guard += 1
	assert_int(w.cycle.state).is_equal(MeleeCycle.State.STRIKE)
	assert_float(p.party.slots[0].health.current).is_equal(140.0)  # not hit yet
	w.receive_hit(_hit_from(&"brute", 100.0))  # killed as the strike begins
	await _physics_frames(12)
	assert_float(p.party.slots[0].health.current).is_equal(140.0)
	assert_bool(w.get_node("Hitbox").is_active()).is_false()


# --- damage timing ---

func test_walker_damages_a_player_only_after_the_windup() -> void:
	var runner: GdUnitSceneRunner = scene_runner(WALKER)
	var w: Walker = runner.scene() as Walker
	w.global_position = Vector2.ZERO
	var p: Player = _add_player(Vector2(28, 0))
	var hp: Health = p.party.slots[0].health
	await _physics_frames(15)
	assert_float(hp.current).is_equal(140.0)  # still winding up (0.4 s = 24 ticks)
	await _physics_frames(30)
	assert_float(hp.current).is_equal(131.5)  # 10 * 0.85 (Brute takes 15% less from Walkers)
	await _physics_frames(20)
	assert_float(hp.current).is_equal(131.5)  # the single strike window hit only once


func test_walker_attacks_again_after_its_interval() -> void:
	var runner: GdUnitSceneRunner = scene_runner(WALKER)
	var w: Walker = runner.scene() as Walker
	w.global_position = Vector2.ZERO
	var p: Player = _add_player(Vector2(28, 0))
	await _physics_frames(125)  # 1.2 s interval plus the second wind-up
	assert_float(p.party.slots[0].health.current).is_equal(123.0)


func test_walker_misses_a_player_who_steps_away_during_the_windup() -> void:
	var runner: GdUnitSceneRunner = scene_runner(WALKER)
	var w: Walker = runner.scene() as Walker
	w.global_position = Vector2.ZERO
	var p: Player = _add_player(Vector2(28, 0))
	await _physics_frames(10)
	p.global_position = Vector2(200, 0)  # dodged
	await _physics_frames(40)
	assert_float(p.party.slots[0].health.current).is_equal(140.0)


# --- matchup damage taken by the player ---

func _hit_from(source: StringName, damage: float) -> Hitbox:
	var hb: Hitbox = auto_free(Hitbox.new())
	hb.damage = damage
	hb.source_id = source
	return hb


func test_brute_takes_less_from_a_walker() -> void:
	var p: Player = scene_runner(RIG).scene() as Player
	p.receive_hit(_hit_from(&"walker", 10.0))
	assert_float(p.party.slots[0].health.current).is_equal_approx(140.0 - 8.5, 0.0001)


func test_gunslinger_takes_more_from_a_walker() -> void:
	var p: Player = scene_runner(RIG).scene() as Player
	p.step(DT, Vector2.ZERO, Vector2.ZERO, false, true)  # swap to the Gunslinger
	for i: int in 12:
		p.step(DT, Vector2.ZERO, Vector2.ZERO, false)  # let the swap invulnerability end
	p.receive_hit(_hit_from(&"walker", 10.0))
	assert_float(p.party.slots[1].health.current).is_equal_approx(80.0 - 12.0, 0.0001)


func test_unlisted_matchups_default_to_neutral() -> void:
	var p: Player = scene_runner(RIG).scene() as Player
	p.receive_hit(_hit_from(&"shielded", 12.0))
	assert_float(p.party.slots[0].health.current).is_equal_approx(128.0, 0.0001)


func test_player_takes_no_damage_while_invulnerable() -> void:
	var p: Player = scene_runner(RIG).scene() as Player
	p.step(DT, Vector2.RIGHT, Vector2.ZERO, true)  # dash
	var known: Dictionary = _known_numbers(p.get_parent())
	p.receive_hit(_hit_from(&"walker", 10.0))
	assert_float(p.party.slots[0].health.current).is_equal(140.0)
	assert_array(_fresh_numbers(p.get_parent(), known)).is_empty()


func test_player_damage_number_is_grey_when_the_matchup_helps_the_player() -> void:
	var p: Player = scene_runner(RIG).scene() as Player
	var known: Dictionary = _known_numbers(p.get_parent())
	p.receive_hit(_hit_from(&"walker", 10.0))  # taken x0.85
	var numbers: Array[DamageNumber] = _fresh_numbers(p.get_parent(), known)
	assert_array(numbers).has_size(1)
	assert_str(numbers[0].text).is_equal("9")
	assert_object(numbers[0].tint).is_equal(DamageCalc.TINT_NERF)


func test_player_damage_number_is_green_when_the_matchup_hurts_the_player() -> void:
	var p: Player = scene_runner(RIG).scene() as Player
	p.step(DT, Vector2.ZERO, Vector2.ZERO, false, true)
	for i: int in 12:
		p.step(DT, Vector2.ZERO, Vector2.ZERO, false)
	var known: Dictionary = _known_numbers(p.get_parent())
	p.receive_hit(_hit_from(&"walker", 10.0))  # taken x1.2
	var numbers: Array[DamageNumber] = _fresh_numbers(p.get_parent(), known)
	assert_array(numbers).has_size(1)
	assert_str(numbers[0].text).is_equal("12")
	assert_object(numbers[0].tint).is_equal(DamageCalc.TINT_BUFF)


func test_player_damage_number_is_white_when_neutral() -> void:
	var p: Player = scene_runner(RIG).scene() as Player
	var known: Dictionary = _known_numbers(p.get_parent())
	p.receive_hit(_hit_from(&"shielded", 12.0))
	var numbers: Array[DamageNumber] = _fresh_numbers(p.get_parent(), known)
	assert_array(numbers).has_size(1)
	assert_object(numbers[0].tint).is_equal(DamageCalc.TINT_NEUTRAL)


# --- enemy taking damage ---

func test_enemy_takes_damage_through_receive_hit() -> void:
	var w: Walker = _walker()
	w.receive_hit(_hit_from(&"brute", 18.0))
	assert_float(w.health.current).is_equal(22.0)


func test_enemy_damage_number_tint_follows_the_dealt_multiplier() -> void:
	var w: Walker = _walker()
	var known: Dictionary = _known_numbers(w.get_parent())
	w.receive_hit(_hit_from(&"brute", 10.0))  # 1.0
	Tuning.matchups.set_dealt(&"brute", &"walker", 1.2)
	w.receive_hit(_hit_from(&"brute", 10.0))
	Tuning.matchups.set_dealt(&"brute", &"walker", 0.8)
	w.receive_hit(_hit_from(&"brute", 10.0))
	var numbers: Array[DamageNumber] = _fresh_numbers(w.get_parent(), known)
	assert_array(numbers).has_size(3)
	assert_object(numbers[0].tint).is_equal(DamageCalc.TINT_NEUTRAL)
	assert_object(numbers[1].tint).is_equal(DamageCalc.TINT_BUFF)
	assert_object(numbers[2].tint).is_equal(DamageCalc.TINT_NERF)
	assert_str(numbers[1].text).is_equal("12")
	assert_str(numbers[2].text).is_equal("8")


func test_enemy_hit_by_an_unknown_source_is_neutral() -> void:
	var w: Walker = _walker()
	w.receive_hit(_hit_from(&"vampire", 10.0))
	assert_float(w.health.current).is_equal(30.0)


func test_died_is_emitted_exactly_once() -> void:
	var w: Walker = _walker()
	var count: Array = [0]
	w.died.connect(func(_e: Enemy) -> void: count[0] += 1)
	w.receive_hit(_hit_from(&"brute", 100.0))
	w.receive_hit(_hit_from(&"brute", 100.0))
	assert_int(count[0]).is_equal(1)
	assert_bool(w.alive).is_false()
	assert_float(w.health.current).is_equal(0.0)


func test_died_passes_the_enemy() -> void:
	var w: Walker = _walker()
	var who: Array = []
	w.died.connect(func(e: Enemy) -> void: who.append(e))
	w.receive_hit(_hit_from(&"brute", 100.0))
	assert_bool(who[0] == w).is_true()


func test_dead_walker_stops_moving_and_attacking() -> void:
	var w: Walker = _walker()
	w.global_position = Vector2.ZERO
	_add_player(Vector2(500, 0))
	w.receive_hit(_hit_from(&"brute", 100.0))
	for i: int in 30:
		w.step(DT)
	assert_vector(w.global_position).is_equal(Vector2.ZERO)
	assert_int(w.collision_layer).is_equal(0)
	assert_bool(w.visible).is_false()


func test_dead_walker_ignores_further_hits_and_shows_no_more_numbers() -> void:
	var w: Walker = _walker()
	var known: Dictionary = _known_numbers(w.get_parent())
	w.receive_hit(_hit_from(&"brute", 100.0))
	assert_array(_fresh_numbers(w.get_parent(), known)).has_size(1)
	w.receive_hit(_hit_from(&"brute", 100.0))
	assert_array(_fresh_numbers(w.get_parent(), known)).has_size(1)


func test_damaged_signal_reports_the_resolved_damage() -> void:
	var w: Walker = _walker()
	var results: Array = []
	w.damaged.connect(func(r: DamageResult) -> void: results.append(r))
	Tuning.matchups.set_dealt(&"gunslinger", &"walker", 1.15)
	w.receive_hit(_hit_from(&"gunslinger", 10.0))
	assert_array(results).has_size(1)
	assert_float((results[0] as DamageResult).final_damage).is_equal_approx(11.5, 0.0001)


func test_arena_removes_a_walker_that_dies() -> void:
	var runner: GdUnitSceneRunner = scene_runner(ARENA)
	var arena: TestArena = runner.scene() as TestArena
	var w: Walker = arena.get_node("ClusterA/Walker") as Walker
	w.receive_hit(_hit_from(&"brute", 100.0))
	await _physics_frames(2)
	assert_bool(is_instance_valid(w)).is_false()
