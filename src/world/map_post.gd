class_name MapPost
extends Area2D
## The framed city map on a post at a carriage stop (Slice 3 plan section
## 4.10). Made by its [CarriageStop] when the region has a map. An
## interactable on the [code]triggers[/code] layer: Interact opens this
## region's map on the rig that pressed.

const RADIUS: float = 20.0
const LABEL: String = "Map"
const ART: StringName = &"map_post"


func _ready() -> void:
	collision_layer = CollisionLayers.TRIGGERS
	collision_mask = 0
	monitoring = false
	add_to_group(&"interactables")
	add_to_group(&"map_posts")
	add_to_group(&"poi")
	var shape := CollisionShape2D.new()
	shape.name = "CollisionShape2D"
	var circle := CircleShape2D.new()
	circle.radius = RADIUS
	shape.shape = circle
	add_child(shape)
	ArtProp.standing(self, ART)
	queue_redraw()


## Called by a player's interact sensor. Returns the map opened, or null.
func interact(player: Player) -> MapView:
	var region: Region = Region.of(self)
	if region == null or not region.has_map():
		return null
	return MapView.open_for(player, region)


func _draw() -> void:
	# Placeholder: a post with a framed map.
	if not ArtCatalog.shown(ART):
		draw_line(Vector2(0, 0), Vector2(0, -30), Color(0.4, 0.28, 0.16), 4.0)
		draw_rect(Rect2(-18, -54, 36, 26), Color(0.85, 0.78, 0.6))
		draw_rect(Rect2(-18, -54, 36, 26), Color(0.45, 0.3, 0.15), false, 3.0)
		draw_rect(Rect2(-12, -49, 10, 8), Color(0.6, 0.55, 0.4))
		draw_rect(Rect2(2, -45, 11, 12), Color(0.6, 0.55, 0.4))
	draw_string(ThemeDB.fallback_font, Vector2(-30, -ArtCatalog.mark_height(ART, 58.0, 0.0)), LABEL,
		HORIZONTAL_ALIGNMENT_CENTER, 60, 10, Color(0.95, 0.85, 0.6))
