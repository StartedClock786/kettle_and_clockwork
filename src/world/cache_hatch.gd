class_name CacheHatch
extends Area2D
## The part of a [CacheSpot] a player's Interact finds (Slice 4 chunk 2): an
## Area2D on the triggers layer. The spot puts it in the interactables group
## only while the cache can be opened.

var spot: CacheSpot = null


func _ready() -> void:
	collision_layer = CollisionLayers.TRIGGERS
	collision_mask = 0
	var shape := CollisionShape2D.new()
	shape.name = "CollisionShape2D"
	var circle := CircleShape2D.new()
	circle.radius = CacheSpot.HATCH_RADIUS
	shape.shape = circle
	add_child(shape)


## Called by a player's interact sensor.
func interact(player: Player) -> void:
	if spot != null:
		spot.open_by(player)
