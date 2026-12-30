class_name RegionGate
extends Area2D
## A walk-through gate to another scene (the Citadel's camp gate, Test Field west
## gate). When any player's body enters it, the whole party goes to
## [member target_spawn] in [member target_scene]. Slice 2 plan section 4.1.
##
## The gate only reports to its [Region]; the region asks SceneRouter to
## change scenes (deferred, because this fires inside a physics callback).

@export var target_scene: StringName = &""
@export var target_spawn: StringName = &""
## Size of the trigger area, in pixels.
@export var size: Vector2 = Vector2(32, 96)
@export var label: String = ""
## The [ArtCatalog] id of the building front this door is painted on. While it
## shows, the doorway is not drawn and the name stands above the roof.
@export var front_art: StringName = &""

## The front shows the name itself (a sign on it).
@export var front_names: bool = false

var _seen: int = 0

## Emitted when a player walks in.
signal entered_by(player: Player)


func _enter_tree() -> void:
	# A door or gate is a point of interest (Slice 3 section 3 rule 9).
	add_to_group(&"poi")


func _ready() -> void:
	collision_layer = CollisionLayers.TRIGGERS
	collision_mask = CollisionLayers.PLAYERS
	monitorable = false
	if get_node_or_null(^"CollisionShape2D") == null:
		var shape := CollisionShape2D.new()
		shape.name = "CollisionShape2D"
		var rect := RectangleShape2D.new()
		rect.size = size
		shape.shape = rect
		add_child(shape)
	body_entered.connect(_on_body_entered)
	set_process(front_art != &"")
	queue_redraw()


func _process(_delta: float) -> void:
	if _seen != ArtCatalog.revision:
		_seen = ArtCatalog.revision
		queue_redraw()


## Where the name's baseline is, over this gate's centre: just above the
## doorway, or above the roof of a painted front (which stands on the top edge
## of the trigger).
func label_height() -> float:
	var up: float = size.y / 2.0 + 6.0
	if ArtCatalog.shown(front_art):
		up += ArtCatalog.feet(front_art) * ArtCatalog.ART_SCALE
	return up


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		entered_by.emit(body as Player)


func _draw() -> void:
	# Placeholder: a dark doorway with an arrow toward the outside.
	var half: Vector2 = size / 2.0
	if not ArtCatalog.shown(front_art):
		draw_rect(Rect2(-half, size), Color(0.12, 0.10, 0.08, 0.85))
		draw_rect(Rect2(-half, size), Color(0.85, 0.7, 0.35), false, 2.0)
	if label != "" and not (front_names and ArtCatalog.shown(front_art)):
		var font: Font = ThemeDB.fallback_font
		var width: float = size.x + 40.0
		if front_art != &"":
			# The whole name fits over a front.
			width = maxf(width, ceilf(font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT,
				-1, 11).x) + 2.0)
		draw_string(font, Vector2(-width / 2.0, -label_height()), label,
			HORIZONTAL_ALIGNMENT_CENTER, width, 11, Color(0.95, 0.85, 0.6))
