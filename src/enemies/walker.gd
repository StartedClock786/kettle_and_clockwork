class_name Walker
extends Enemy
## The Walker: walks straight at the nearest player, then a telegraphed melee
## swing. All numbers come from the "walker" EnemyStats. A man or a woman, for
## looks only.

## Picks who is a woman. Its own numbers, so the game's stay as they are.
static var _looks: RandomNumberGenerator = _new_looks()

## Drawn as a woman (Slice 5 plan section 2 row 21). Half of them are, picked
## when one is made; a named soldier is set by its story. Changes nothing in play.
var female: bool = _looks.randf() < 0.5:
	set(value):
		female = value
		if body_sprite != null:
			body_sprite.set_art(art_id())


func _init() -> void:
	enemy_id = &"walker"


func art_id() -> StringName:
	return _own_art(Walker, &"walker_f" if female else &"walker")


func _body_color() -> Color:
	return Color(0.55, 0.72, 0.35)


static func _new_looks() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return rng
