class_name EnemyBullet
extends Hitbox
## An enemy bullet (Slice 3 section 4.3: the Shooter's shot). Flies straight
## until it hits a player, a wall, or runs out of range. It is a Hitbox on
## layer enemy_attacks masking players, so players take it through the same
## Hurtbox path as any enemy hit, and nothing a player does can touch it:
## player attacks mask only enemies, so punches, shockwaves and player
## bullets pass through it, and it cannot be destroyed.
##
## [member Hitbox.enemy_bullet] is set: a dashing hero takes
## [member GlobalTuning.dash_bullet_mult] of it (see [method Player.receive_hit]).
##
## Per-tick logic is in [method step]; [method _physics_process] forwards the
## fixed physics delta.

## The bullet is gone (hit a player, a wall, or its range is used up).
## Emitted once.
signal expired(bullet: EnemyBullet)

const RADIUS: float = 4.0
const COLOR: Color = Color(1.0, 0.45, 0.2)
## A garlic bullet is yellow (Slice 3 section 4.5).
const GARLIC_COLOR: Color = GarlicSource.COLOR

var flight: ProjectileFlight
var done: bool = false

var _trail_from: Vector2 = Vector2.ZERO
var _wall_query: PhysicsShapeQueryParameters2D


func _init() -> void:
	collision_layer = CollisionLayers.ENEMY_ATTACKS
	collision_mask = CollisionLayers.PLAYERS
	enemy_bullet = true


## Sets up and arms the bullet. Call before adding it to the tree.
func launch(origin: Vector2, dir: Vector2, speed: float, max_range: float,
		raw_damage: float, p_source: Node2D, p_source_id: StringName) -> void:
	position = origin
	_trail_from = origin
	flight = ProjectileFlight.new(dir, speed, max_range)
	damage = raw_damage
	source = p_source
	source_id = p_source_id
	knockback = 0.0
	done = false
	activate()


func _ready() -> void:
	super._ready()
	if get_child_count() == 0:
		var shape := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = RADIUS
		shape.shape = circle
		add_child(shape)


## A bullet comes from straight behind itself.
func incoming_dir(target_pos: Vector2) -> Vector2:
	return -flight.direction if flight != null else super.incoming_dir(target_pos)


func is_done() -> bool:
	return done


## Distance flown so far, in px.
func travelled() -> float:
	return flight.travelled if flight != null else 0.0


func _physics_process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	if done:
		return
	# Overlaps are from the last physics step, at the current position.
	if _touches_wall():
		_finish()
		return
	var hurtbox: Hurtbox = _first_player_hurtbox()
	if hurtbox != null:
		hit.emit(hurtbox)
		hurtbox.receive(self)
		_finish()
		return
	if flight.is_spent():
		_finish()
		return
	_trail_from = position
	position += flight.advance(delta)
	queue_redraw()


## The player hurtbox nearest the bullet among those it overlaps, or null.
func _first_player_hurtbox() -> Hurtbox:
	var best: Hurtbox = null
	var best_dist: float = INF
	for area: Area2D in get_overlapping_areas():
		var hurtbox: Hurtbox = area as Hurtbox
		if hurtbox == null:
			continue
		var dist: float = global_position.distance_squared_to(hurtbox.global_position)
		if dist < best_dist:
			best = hurtbox
			best_dist = dist
	return best


## True when the bullet overlaps a wall (anything on the world layer). A
## direct shape query, so it sees the current position without waiting a
## physics step.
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


func _finish() -> void:
	if done:
		return
	done = true
	deactivate()
	expired.emit(self)
	queue_free()


func _draw() -> void:
	if done:
		return
	BulletLook.draw_shadow(self)
	var at: Vector2 = BulletLook.lift()
	var tail: Vector2 = at + _trail_from - global_position
	var color: Color = GARLIC_COLOR if garlic else COLOR
	draw_line(tail, at, Color(color, 0.6), 2.0)
	draw_circle(at, RADIUS, color)
