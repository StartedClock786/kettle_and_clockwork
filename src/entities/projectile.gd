class_name Projectile
extends Hitbox
## A Gunslinger bullet. Flies straight until it hits an enemy, a wall, or runs
## out of range (plan section 4.2). An enemy hit can start a ricochet chain:
## the bullet jumps to the nearest other valid enemy within the bounce range,
## in a fast 0.05 s visual hop, and deals its damage on arrival.
##
## It is a Hitbox (layer player_attacks), so enemies take its hits through the
## same Hurtbox path as any other attack. Its mask also has the world layer,
## so walls stop it. Unlike a plain Hitbox it hits one enemy, the closest of
## those it touches, and then either bounces or ends.
##
## Per-tick logic is in [method step]; [method _physics_process] forwards the
## fixed physics delta.

## The bullet is gone (range used up, wall, or chain over). Emitted once.
signal expired(projectile: Projectile)
## A ricochet bounce arrived at [param target] for [param raw_damage]
## (before matchup and shield).
signal bounced(target: Node2D, raw_damage: float)

enum State { FLYING, BOUNCING, DONE }

const RADIUS: float = 4.0

var state: State = State.FLYING
var flight: ProjectileFlight
var chain: RicochetChain
var bounce_range: float = 140.0
## Duration of the visual hop between ricochet targets.
var bounce_time: float = 0.05

var _bounce_from: Vector2 = Vector2.ZERO
var _bounce_target: Enemy
var _bounce_timer: float = 0.0
var _trail_from: Vector2 = Vector2.ZERO
var _wall_query: PhysicsShapeQueryParameters2D


func _init() -> void:
	collision_layer = CollisionLayers.PLAYER_ATTACKS
	collision_mask = CollisionLayers.ENEMIES | CollisionLayers.WORLD


## Sets up and arms the bullet. Call before adding it to the tree.
## Ricochet values come from [param globals] (max_bounces, bounce_range,
## bounce_damage_mult) as they are when the shot is fired.
## [param max_bounces] overrides [member GlobalTuning.max_bounces] when 0 or
## more (the Gunslinger passes its upgraded value, Slice 2 section 4.6).
func launch(origin: Vector2, dir: Vector2, speed: float, max_range: float,
		raw_damage: float, p_source: Node2D, p_source_id: StringName,
		globals: GlobalTuning, max_bounces: int = -1) -> void:
	position = origin
	_trail_from = origin
	flight = ProjectileFlight.new(dir, speed, max_range)
	var bounces: int = max_bounces if max_bounces >= 0 else globals.max_bounces
	chain = RicochetChain.new(raw_damage, bounces, globals.bounce_damage_mult)
	bounce_range = globals.bounce_range
	damage = raw_damage
	source = p_source
	source_id = p_source_id
	knockback = 0.0
	state = State.FLYING
	activate()


func _ready() -> void:
	super._ready()
	if get_child_count() == 0:
		var shape := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = RADIUS
		shape.shape = circle
		add_child(shape)


## A flying bullet comes from straight behind itself, whatever its offset from
## the target's centre; a ricochet hop comes from where the hop started.
func incoming_dir(target_pos: Vector2) -> Vector2:
	if state == State.BOUNCING:
		return (_bounce_from - target_pos).normalized()
	return -flight.direction if flight != null else super.incoming_dir(target_pos)


func is_done() -> bool:
	return state == State.DONE


func _physics_process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	match state:
		State.FLYING:
			_step_flying(delta)
		State.BOUNCING:
			_step_bouncing(delta)
	queue_redraw()


func _step_flying(delta: float) -> void:
	# Overlaps are from the last physics step, at the current position.
	if _touches_wall():
		_finish()
		return
	var hurtbox: Hurtbox = _closest_enemy_hurtbox()
	if hurtbox != null:
		var enemy: Enemy = hurtbox.get_parent() as Enemy
		damage = chain.record_hit(enemy.get_instance_id())
		hit.emit(hurtbox)
		hurtbox.receive(self)
		_after_hit(enemy)
		return
	if flight.is_spent():
		_finish()
		return
	_trail_from = position
	position += flight.advance(delta)


func _step_bouncing(delta: float) -> void:
	var target_alive: bool = is_instance_valid(_bounce_target) and _bounce_target.alive
	if not target_alive:
		_finish()
		return
	_bounce_timer -= delta
	var t: float = 1.0 if bounce_time <= 0.0 else clampf(1.0 - _bounce_timer / bounce_time, 0.0, 1.0)
	_trail_from = _bounce_from
	global_position = _bounce_from.lerp(_bounce_target.global_position, t)
	if _bounce_timer > StrikeCycle.EPSILON:
		return
	# Arrival: the bounce lands on the target wherever it is now.
	var target: Enemy = _bounce_target
	_bounce_target = null
	if not target.is_targetable():
		_finish()
		return
	damage = chain.record_hit(target.get_instance_id())
	target.receive_hit(self)
	bounced.emit(target, damage)
	_after_hit(target)


## After any hit: end here, or hop to the next ricochet target.
func _after_hit(enemy: Enemy) -> void:
	if enemy.stops_ricochet(incoming_dir(enemy.global_position)):
		_finish()
		return
	var next: TargetInfo = chain.next_target(enemy.global_position, _enemy_targets(), bounce_range)
	if next == null:
		_finish()
		return
	_bounce_target = instance_from_id(next.id) as Enemy
	if _bounce_target == null:
		_finish()
		return
	_bounce_from = global_position
	_bounce_timer = bounce_time
	state = State.BOUNCING
	monitoring = false


## The enemy hurtbox nearest the bullet among those it overlaps; dead and
## untargetable enemies (burrowed Diggers) are passed over.
func _closest_enemy_hurtbox() -> Hurtbox:
	var best: Hurtbox = null
	var best_dist: float = INF
	for area: Area2D in get_overlapping_areas():
		var hurtbox: Hurtbox = area as Hurtbox
		if hurtbox == null:
			continue
		var enemy: Enemy = hurtbox.get_parent() as Enemy
		if enemy == null or not enemy.is_targetable():
			continue
		if chain.hit_ids.has(enemy.get_instance_id()):
			continue
		var dist: float = global_position.distance_squared_to(hurtbox.global_position)
		if dist < best_dist:
			best = hurtbox
			best_dist = dist
	return best


## True when the bullet overlaps a wall (anything on the world layer, the
## arena tiles included). A direct shape query, so it sees the bullet's
## current position without waiting a physics step.
func _touches_wall() -> bool:
	if not is_inside_tree():
		return false
	if _wall_query == null:
		var circle := CircleShape2D.new()
		circle.radius = RADIUS
		_wall_query = PhysicsShapeQueryParameters2D.new()
		_wall_query.shape = circle
		_wall_query.collision_mask = CollisionLayers.WORLD
		_wall_query.collide_with_areas = false
		_wall_query.collide_with_bodies = true
	_wall_query.transform = Transform2D(0.0, global_position)
	return not get_world_2d().direct_space_state.intersect_shape(_wall_query, 1).is_empty()


func _enemy_targets() -> Array[TargetInfo]:
	var out: Array[TargetInfo] = []
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		if node.has_method("target_info"):
			var info: TargetInfo = node.call("target_info") as TargetInfo
			if info != null:
				out.append(info)
	return out


func _finish() -> void:
	if state == State.DONE:
		return
	state = State.DONE
	_bounce_target = null
	deactivate()
	expired.emit(self)
	queue_free()


func _draw() -> void:
	if state == State.DONE:
		return
	BulletLook.draw_shadow(self)
	var at: Vector2 = BulletLook.lift()
	var tail: Vector2 = at + _trail_from - global_position
	draw_line(tail, at, Color(1.0, 0.95, 0.6, 0.6), 2.0)
	draw_circle(at, RADIUS, Color(1.0, 0.9, 0.3))
