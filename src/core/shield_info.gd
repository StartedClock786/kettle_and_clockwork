class_name ShieldInfo
extends RefCounted
## Plain-data view of one shield: where it is, whether it is still worth
## breaking (alive and intact), and which way its front arc faces. Used by the
## opportunity cue and by shield cover against shockwaves.

var id: int = 0
var position: Vector2 = Vector2.ZERO
## False once the shield is broken (or its owner is dead).
var intact: bool = true
## Unit vector the shield faces.
var facing: Vector2 = Vector2.RIGHT
## Front arc is +/- this many degrees around [member facing].
var arc_half_angle_deg: float = 60.0


func _init(p_id: int = 0, p_position: Vector2 = Vector2.ZERO, p_intact: bool = true,
		p_facing: Vector2 = Vector2.RIGHT, p_arc_half_angle_deg: float = 60.0) -> void:
	id = p_id
	position = p_position
	intact = p_intact
	facing = p_facing.normalized() if not p_facing.is_zero_approx() else Vector2.RIGHT
	arc_half_angle_deg = p_arc_half_angle_deg
