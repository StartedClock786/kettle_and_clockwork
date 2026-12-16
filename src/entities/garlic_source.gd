class_name GarlicSource
extends Node2D
## The garlic an enemy carries (Slice 3 plan section 4.5, architecture rule
## 5: an attribute is a component, not a subclass). A child of its [Enemy],
## so a ring or cloud moves with its carrier; [Enemy] adds it in its
## [code]_ready[/code] when [member Enemy.garlic] is not NONE.
##
## It is in the group "garlic_sources". Players read [method ring_center]
## and [method cloud_center]; a source whose carrier is dead gives neither,
## so a ring or cloud disappears with its carrier and nothing lingers.
##
## Tells (placeholder art): a yellow ring on the floor (RING), a swinging
## censer and a yellow cloud (CENSER). BULLETS draws nothing on the floor:
## the carrier's bullets are yellow ([member EnemyBullet.garlic]).

const GROUP: StringName = &"garlic_sources"
const COLOR: Color = Color(1.0, 0.9, 0.25)
## How fast the censer swings, in radians per second (cosmetic).
const SWING_SPEED: float = 3.0

var kind: GarlicRules.Kind = GarlicRules.Kind.NONE
var carrier: Enemy

var _swing: float = 0.0
## Slice 4 (plan section 4.6): seconds left with the cloud put out by a
## flare. While above 0 a CENSER draws no cloud and gives no damage bonus;
## the Monk keeps swinging and the cloud comes back.
var burnt_left: float = 0.0


func _init(p_kind: GarlicRules.Kind = GarlicRules.Kind.NONE) -> void:
	kind = p_kind
	name = "GarlicSource"
	# Drawn under the carrier's body.
	z_index = -1
	show_behind_parent = true


func _ready() -> void:
	add_to_group(GROUP)
	if carrier == null:
		carrier = get_parent() as Enemy


func _physics_process(delta: float) -> void:
	step_burn(delta)


## Counts the burn down (every physics tick; tests call it).
func step_burn(delta: float) -> void:
	if burnt_left > 0.0:
		burnt_left = maxf(burnt_left - delta, 0.0)
		queue_redraw()


## A flare burst reached the carrier: a censer's cloud goes out for
## [param seconds]. Rings and garlic bullets are not affected. False when
## nothing burns.
func burn(seconds: float) -> bool:
	if kind != GarlicRules.Kind.CENSER or not is_active() or seconds <= 0.0:
		return false
	burnt_left = maxf(burnt_left, seconds)
	queue_redraw()
	return true


func is_burnt() -> bool:
	return burnt_left > 0.0


func _process(delta: float) -> void:
	if kind == GarlicRules.Kind.CENSER:
		_swing = fmod(_swing + delta * SWING_SPEED, TAU)
	queue_redraw()


## True while the carrier is alive (only then does its garlic act).
func is_active() -> bool:
	return kind != GarlicRules.Kind.NONE and carrier != null and is_instance_valid(carrier) \
			and carrier.alive


func has_ring() -> bool:
	return kind == GarlicRules.Kind.RING and is_active()


func has_cloud() -> bool:
	return kind == GarlicRules.Kind.CENSER and is_active() and not is_burnt()


## Every live ring center and cloud center in [param tree], as
## [code]{"rings": Array[Vector2], "clouds": Array[Vector2]}[/code].
static func centers(tree: SceneTree) -> Dictionary:
	var rings: Array[Vector2] = []
	var clouds: Array[Vector2] = []
	if tree != null:
		for node: Node in tree.get_nodes_in_group(GROUP):
			var src: GarlicSource = node as GarlicSource
			if src == null:
				continue
			if src.has_ring():
				rings.append(src.global_position)
			elif src.has_cloud():
				clouds.append(src.global_position)
	return {"rings": rings, "clouds": clouds}


func _draw() -> void:
	if not is_active():
		return
	var garlic: GarlicTuning = Tuning.garlic
	match kind:
		GarlicRules.Kind.RING:
			_draw_floor_ellipse(garlic.ring_radius, Color(COLOR, 0.12))
			_draw_floor_outline(garlic.ring_radius, Color(COLOR, 0.8), 2.0)
		GarlicRules.Kind.CENSER:
			if not is_burnt():
				_draw_floor_ellipse(garlic.censer_radius, Color(COLOR, 0.22))
			# The censer on its chain, swinging in front of the monk.
			var hand: Vector2 = Vector2(0, -6)
			var pot: Vector2 = hand + Vector2(sin(_swing) * 12.0, 14.0)
			draw_line(hand, pot, Color(0.6, 0.55, 0.4), 1.5)
			draw_circle(pot, 4.0, COLOR)


## A filled circle in world space (the ring and cloud are true circles: the
## rule measures plain distance).
func _draw_floor_ellipse(radius: float, color: Color) -> void:
	draw_circle(Vector2.ZERO, radius, color)


func _draw_floor_outline(radius: float, color: Color, width: float) -> void:
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, color, width)
