class_name CampSite
extends Node2D
## What stands round a [Campfire] out in a region: a tent behind it, crates
## and barrels. Only looks, no game logic. The tent is solid; the crates and
## barrels are not, so nobody gets stuck beside the fire.

## Art id -> [where it stands from the fire, its solid ground].
const THINGS: Dictionary = {
	&"camp_tent": [Vector2(104, -52), Rect2(-72, -16, 144, 16)],
	&"camp_crates": [Vector2(206, -34), Rect2()],
	&"camp_barrels": [Vector2(-84, -62), Rect2()],
}


func _ready() -> void:
	y_sort_enabled = true
	for id: StringName in THINGS:
		var prop := ArtProp.new()
		prop.name = String(id).to_pascal_case()
		prop.art_id = id
		prop.position = THINGS[id][0]
		prop.footprint = THINGS[id][1]
		prop.fades = true
		add_child(prop)
