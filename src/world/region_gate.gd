class_name RegionGate
extends Area2D
## A walk-through gate to another scene (Camp east gate, Test Field west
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
	queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		entered_by.emit(body as Player)


func _draw() -> void:
	# Placeholder: a dark doorway with an arrow toward the outside.
	var half: Vector2 = size / 2.0
	draw_rect(Rect2(-half, size), Color(0.12, 0.10, 0.08, 0.85))
	draw_rect(Rect2(-half, size), Color(0.85, 0.7, 0.35), false, 2.0)
	if label != "":
		var font: Font = ThemeDB.fallback_font
		draw_string(font, Vector2(-half.x - 20, -half.y - 6), label,
			HORIZONTAL_ALIGNMENT_CENTER, size.x + 40, 11, Color(0.95, 0.85, 0.6))
