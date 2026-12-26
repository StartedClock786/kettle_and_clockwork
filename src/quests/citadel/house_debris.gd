class_name HouseDebris
extends Hitbox
## A piece of the Toll House's roof coming down (*Structurally Unsound*,
## Slice 4.5 plan chunk 6): its shadow marks the spot for a while, then it
## lands once on whoever still stands there, and is gone.

const LAND_TIME: float = 0.12

var telegraph_left: float = 0.0
var telegraph: float = 0.0
var radius: float = 0.0
var _land_left: float = LAND_TIME


static func create(at: Vector2, t: QuestMinigameTuning) -> HouseDebris:
	var d := HouseDebris.new()
	d.position = at
	d.telegraph = t.debris_telegraph
	d.telegraph_left = t.debris_telegraph
	d.radius = t.debris_radius
	d.damage = t.debris_damage
	d.source_id = &"house_debris"
	d.collision_layer = CollisionLayers.ENEMY_ATTACKS
	d.collision_mask = CollisionLayers.PLAYERS
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = t.debris_radius
	shape.shape = circle
	d.add_child(shape)
	return d


## Driven by [TollHouseWorks]. True once it is over.
func step(delta: float) -> bool:
	queue_redraw()
	if telegraph_left > 0.0:
		telegraph_left -= delta
		if telegraph_left <= 0.0:
			activate()
		return false
	_land_left -= delta
	return _land_left <= 0.0


func _draw() -> void:
	if telegraph_left > 0.0:
		var t: float = 1.0 - telegraph_left / maxf(telegraph, 0.01)
		draw_circle(Vector2.ZERO, radius * (0.4 + 0.6 * t), Color(0, 0, 0, 0.2 + 0.3 * t))
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, Color(1.0, 0.15, 0.1, 0.7), 1.5)
	else:
		draw_rect(Rect2(-radius * 0.8, -8, radius * 1.6, 12), Color(0.5, 0.38, 0.24))
		draw_rect(Rect2(-10, -radius * 0.7, 12, radius * 1.4), Color(0.42, 0.32, 0.2))
