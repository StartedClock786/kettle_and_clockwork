class_name FlareShot
extends Node2D
## The Flare Round's shot (Slice 4 plan section 4.6): flies at
## [member FlareTuning.speed] along the aim-assisted aim and bursts
## ([FlareBurst]) on the first enemy it reaches, on a wall, or at
## [member FlareTuning.max_range]. It is a burst, not a bullet: it never
## ricochets and ignores Heavier Rounds (section 4.6).
##
## Time is injected through [method step]; [member auto_step] lets play feed
## it from [method Node._physics_process].

## It burst ([param burst] is the burst it made).
signal burst_made(burst: FlareBurst)

## An enemy this close to the shot is reached (px).
const HIT_RADIUS: float = 20.0
## The shot's size for walls (px).
const RADIUS: float = 4.0

var dir: Vector2 = Vector2.RIGHT
var speed: float = 360.0
var max_range: float = 320.0
var travelled: float = 0.0
## The rig that fired it (kill credit) and its hero id (matchups).
var source: Node2D = null
var source_id: StringName = &"gunslinger"
var done: bool = false
var auto_step: bool = true
## The burst, once made (tests).
var burst: FlareBurst = null

var _wall_query: PhysicsShapeQueryParameters2D


## Sets it off from [param origin] along [param p_dir] with the live tuning.
func launch(origin: Vector2, p_dir: Vector2, p_source: Node2D, p_source_id: StringName,
		tuning: FlareTuning) -> void:
	global_position = origin
	position = origin
	dir = p_dir.normalized() if not p_dir.is_zero_approx() else Vector2.RIGHT
	source = p_source
	source_id = p_source_id
	speed = tuning.speed
	max_range = tuning.max_range


func _physics_process(delta: float) -> void:
	if auto_step:
		step(delta)


func step(delta: float) -> void:
	if done:
		return
	var move: float = minf(speed * delta, max_range - travelled)
	global_position += dir * move
	travelled += move
	queue_redraw()
	if _enemy_reached() or _touches_wall() or travelled >= max_range - 0.001:
		explode()


## Bursts here and goes.
func explode() -> FlareBurst:
	if done:
		return burst
	done = true
	burst = FlareBurst.new()
	burst.source = source if is_instance_valid(source) else null
	burst.source_id = source_id
	var parent: Node = get_parent()
	if parent != null:
		parent.add_child(burst)
	burst.global_position = global_position
	burst.explode()
	burst_made.emit(burst)
	queue_free()
	return burst


func _enemy_reached() -> bool:
	if not is_inside_tree():
		return false
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		var e: Enemy = node as Enemy
		if e != null and e.is_targetable() \
				and e.global_position.distance_to(global_position) <= HIT_RADIUS:
			return true
	return false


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


func _draw() -> void:
	if done:
		return
	BulletLook.draw_shadow(self)
	var at: Vector2 = BulletLook.lift()
	draw_circle(at, 5.0, Color(1.0, 0.55, 0.15))
	draw_line(at, at - dir * 14.0, Color(1.0, 0.8, 0.3, 0.7), 3.0)
