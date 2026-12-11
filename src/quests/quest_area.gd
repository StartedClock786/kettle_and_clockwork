class_name QuestArea
extends Area2D
## A place a quest can send you to (a REACH objective, Slice 3 plan section
## 4.8). When a player's body enters it, it emits [signal reached]; the
## region's QuestDirector turns that into a REACH event for
## [member area_id]. Invisible in play unless [member label] is set (a
## greybox marker on the floor).

signal reached(area_id: StringName, player: Player)

@export var area_id: StringName = &""
## Size of the trigger area, in pixels.
@export var size: Vector2 = Vector2(96, 96)
## Placeholder floor text; empty draws nothing.
@export var label: String = ""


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


## A player walked in (also called by tests).
func enter(player: Player) -> void:
	reached.emit(area_id, player)


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		enter(body as Player)


func _draw() -> void:
	if label == "":
		return
	var half: Vector2 = size / 2.0
	draw_rect(Rect2(-half, size), Color(0.35, 0.3, 0.2, 0.35))
	draw_rect(Rect2(-half, size), Color(0.85, 0.7, 0.35, 0.8), false, 1.0)
	draw_string(ThemeDB.fallback_font, Vector2(-half.x, 4), label,
		HORIZONTAL_ALIGNMENT_CENTER, size.x, 11, Color(0.95, 0.85, 0.6))
