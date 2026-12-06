class_name Campfire
extends Area2D
## Campfire stub. Interacting heals and revives the player's whole party and
## resets its cooldowns. It also emits [signal rested] so whoever owns the
## encounters (chunk 9) can reset them: signals up, calls down.

signal rested(player: Player)


func _ready() -> void:
	collision_layer = CollisionLayers.TRIGGERS
	collision_mask = 0
	add_to_group(&"interactables")


## Called by a player's interact sensor.
func interact(player: Player) -> void:
	player.rest()
	rested.emit(player)


func _draw() -> void:
	# Placeholder: log ring and flame.
	draw_arc(Vector2.ZERO, 14.0, 0.0, TAU, 20, Color(0.45, 0.3, 0.18), 5.0)
	draw_circle(Vector2(0, -4), 8.0, Color(1.0, 0.55, 0.15))
	draw_circle(Vector2(0, -6), 4.0, Color(1.0, 0.85, 0.35))
