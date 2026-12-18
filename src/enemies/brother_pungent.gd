class_name BrotherPungent
extends GarlicCenserMonk
## Brother Pungent (Slice 4 plan section 4.9; Side Quests doc, Side Quest 7,
## bout 2): a quest enemy on the Garlic-Censer Monk base (Walker stats and
## matchups, the censer's garlic cloud). The twist: he rides a cart that two
## acolytes push round a circle ([PungentCart]), so he never walks; his
## cloud goes where the cart goes. He still swings at a player in reach.
## Once both acolytes are down the cart stops where it is.

func _init() -> void:
	super._init()


## He rides: the cart moves him.
func _walk_motion(_delta: float, _can_attack: bool) -> Vector2:
	return Vector2.ZERO


func _body_color() -> Color:
	return Color(0.7, 0.5, 0.62)
