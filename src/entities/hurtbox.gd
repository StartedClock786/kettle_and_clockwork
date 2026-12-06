class_name Hurtbox
extends Area2D
## The part of an entity that can be hit. Put it on the entity's own side of
## the layer table (players, or enemies); it never detects anything itself.
## The owner connects [signal hit_received] and decides what the hit means.

signal hit_received(hitbox: Hitbox)


func _ready() -> void:
	monitoring = false
	collision_mask = 0


func receive(hitbox: Hitbox) -> void:
	hit_received.emit(hitbox)
