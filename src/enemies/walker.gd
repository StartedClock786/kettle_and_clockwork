class_name Walker
extends Enemy
## The Walker: walks straight at the nearest player, then a telegraphed melee
## swing. All numbers come from the "walker" EnemyStats.


func _init() -> void:
	enemy_id = &"walker"


func art_id() -> StringName:
	return _own_art(Walker, &"walker")


func _body_color() -> Color:
	return Color(0.55, 0.72, 0.35)
