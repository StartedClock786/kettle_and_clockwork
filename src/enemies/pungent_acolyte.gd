class_name PungentAcolyte
extends Walker
## One of Brother Pungent's two acolytes (Slice 4 plan section 4.9): a quest
## enemy on the Walker base. It pushes the cart ([PungentCart] places it
## behind the cart every tick) and never walks after a player; it still
## swings at one in reach.


## It pushes: the cart moves it.
func _walk_motion(_delta: float, _can_attack: bool) -> Vector2:
	return Vector2.ZERO


func _body_color() -> Color:
	return Color(0.5, 0.42, 0.55)
