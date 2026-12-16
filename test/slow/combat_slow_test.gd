extends GdUnitTestSuite
const RIG: String = "res://scenes/player_rig.tscn"
const WALKER: String = "res://scenes/walker.tscn"
func after_test() -> void:
	Tuning.load_all()


func _physics_frames(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


# --- Walker targeting and chasing ---

func _add_player(at: Vector2) -> Player:
	var p: Player = auto_free(load(RIG).instantiate()) as Player
	add_child(p)
	p.global_position = at
	return p
## Chunk 4: hit/hurt components, matchup damage both ways, damage numbers and
## the Walker.

const DT: float = 1.0 / 60.0
const ARENA: String = "res://scenes/test_arena.tscn"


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


# --- Walker setup ---

func _walker() -> Walker:
	return scene_runner(WALKER).scene() as Walker


# --- matchup damage taken by the player ---

func _hit_from(source: StringName, damage: float) -> Hitbox:
	var hb: Hitbox = auto_free(Hitbox.new())
	hb.damage = damage
	hb.source_id = source
	return hb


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


func test_walker_misses_a_player_who_steps_away_during_the_windup() -> void:
	var runner: GdUnitSceneRunner = scene_runner(WALKER)
	var w: Walker = runner.scene() as Walker
	w.global_position = Vector2.ZERO
	var p: Player = _add_player(Vector2(28, 0))
	await _physics_frames(10)
	p.global_position = Vector2(200, 0)  # dodged
	await _physics_frames(40)
	assert_float(p.party.slots[0].health.current).is_equal(140.0)
