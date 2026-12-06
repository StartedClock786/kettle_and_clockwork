class_name TargetInfo
extends RefCounted
## Plain-data description of something that can be aimed at or ricocheted to.
## Game objects build these so the pure logic never touches the scene.

var id: int = 0
var position: Vector2 = Vector2.ZERO
## False for burrowed Diggers and anything else that cannot be targeted.
var targetable: bool = true
var alive: bool = true


func _init(p_id: int = 0, p_position: Vector2 = Vector2.ZERO,
		p_targetable: bool = true, p_alive: bool = true) -> void:
	id = p_id
	position = p_position
	targetable = p_targetable
	alive = p_alive


func is_valid_target() -> bool:
	return alive and targetable
