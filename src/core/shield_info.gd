class_name ShieldInfo
extends RefCounted
## Plain-data view of one shield for the opportunity cue: where it is and
## whether it is still worth breaking (alive and intact).

var id: int = 0
var position: Vector2 = Vector2.ZERO
## False once the shield is broken (or its owner is dead).
var intact: bool = true


func _init(p_id: int = 0, p_position: Vector2 = Vector2.ZERO, p_intact: bool = true) -> void:
	id = p_id
	position = p_position
	intact = p_intact
