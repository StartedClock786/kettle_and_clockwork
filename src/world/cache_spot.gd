class_name CacheSpot
extends Node2D
## A reserved spot for a hidden cache (Slice 3 plan chunk 16, area doc
## section 10): hand-placed, at least two per district, with no content in
## Slice 3 (Slice 4 fills them). It shows nothing in play; it is a point of
## interest so the one-reason-per-screen check knows the spot is planned.

@export var cache_id: StringName = &""
## Where it is, for whoever fills it ("behind the great falls").
@export var note: String = ""


func _enter_tree() -> void:
	add_to_group(&"cache_spots")
	add_to_group(&"poi")
