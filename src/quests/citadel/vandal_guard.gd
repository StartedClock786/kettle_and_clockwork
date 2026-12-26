class_name VandalGuard
extends Node2D
## What happens when a hero hits something the Citadel has approved (Slice 4.5
## plan chunk 6, *Structurally Unsound*): nothing, but a red stamp. It watches
## [member areas] (local rects: the Toll House's front, a post) for a live
## player attack and slams [constant StructurallyUnsound.VANDALISM] there. It
## has no health and no hurtbox: there is nothing here to damage.

## Seconds between two stamps, so one swing stamps once.
const GAP: float = 0.8

## Emitted for each stamp.
signal stamped(at: Vector2)

var areas: Array[Rect2] = []
## False once what it guards is gone.
var active: bool = true
var last_stamp: WorldStamp = null
var _gap_left: float = 0.0


func _physics_process(delta: float) -> void:
	_gap_left = maxf(_gap_left - delta, 0.0)
	if not active or _gap_left > 0.0:
		return
	for r: Rect2 in areas:
		if is_hit(r):
			_stamp(to_global(r.get_center()))
			return


## True when a player attack that is live now reaches [param area] (local).
func is_hit(area: Rect2) -> bool:
	var box := RectangleShape2D.new()
	box.size = area.size
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = box
	query.transform = Transform2D(0.0, to_global(area.get_center()))
	query.collision_mask = CollisionLayers.PLAYER_ATTACKS
	query.collide_with_areas = true
	query.collide_with_bodies = false
	for found: Dictionary in get_world_2d().direct_space_state.intersect_shape(query):
		var hitbox: Hitbox = found["collider"] as Hitbox
		if hitbox == null or not hitbox.is_active():
			continue
		# A punch or a wave reaches only what is inside its arc.
		var from: Vector2 = to_local(hitbox.global_position)
		var nearest: Vector2 = from.clamp(area.position, area.end)
		if ArcUtil.contains(from, hitbox.arc_dir, nearest, hitbox.arc_deg, hitbox.arc_radius):
			return true
	return false


func _stamp(at: Vector2) -> void:
	_gap_left = GAP
	var parent: Node = Region.of(self)
	last_stamp = WorldStamp.create(StructurallyUnsound.VANDALISM, at, 1.2, WorldStamp.COLOR_RED)
	(parent if parent != null else get_parent()).add_child(last_stamp)
	stamped.emit(at)
