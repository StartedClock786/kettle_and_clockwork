class_name KettleSpot
extends Area2D
## The empty plinth where the Eternal Campfire Kettle used to sit (Camp Hub).
## Interact shows a placeholder line above it for [member line_time] seconds
## and sets the save flag [constant SaveData.FLAG_KETTLE_SPOT_SEEN].
## Slice 2 plan section 4.1.

const LINE: String = "Here sat the Eternal Campfire Kettle. Repossessed. Three copper."

@export var line_time: float = 3.0

var line_remaining: float = 0.0
var _label: Label


func _ready() -> void:
	collision_layer = CollisionLayers.TRIGGERS
	collision_mask = 0
	add_to_group(&"interactables")
	if get_node_or_null(^"CollisionShape2D") == null:
		var shape := CollisionShape2D.new()
		shape.name = "CollisionShape2D"
		var circle := CircleShape2D.new()
		circle.radius = 28.0
		shape.shape = circle
		add_child(shape)
	_label = Label.new()
	_label.name = "Line"
	_label.text = LINE
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.custom_minimum_size = Vector2(260, 0)
	_label.position = Vector2(-130, -84)
	_label.add_theme_font_size_override(&"font_size", 12)
	_label.hide()
	add_child(_label)


## Called by a player's interact sensor.
func interact(_player: Player) -> void:
	line_remaining = line_time
	_label.show()
	var region: Region = Region.of(self)
	if region != null and region.game_state != null:
		region.game_state.data.set_flag(SaveData.FLAG_KETTLE_SPOT_SEEN, true)


func is_showing_line() -> bool:
	return _label.visible


func line_text() -> String:
	return _label.text


## Time is injected (tests call this; _process feeds it in play).
func step(delta: float) -> void:
	if line_remaining <= 0.0:
		return
	line_remaining = maxf(line_remaining - delta, 0.0)
	if line_remaining <= 0.0:
		_label.hide()


func _process(delta: float) -> void:
	step(delta)


func _draw() -> void:
	# Placeholder: a stone plinth with a pale ring where the kettle stood.
	draw_rect(Rect2(-22, -10, 44, 20), Color(0.45, 0.43, 0.40))
	draw_rect(Rect2(-22, -10, 44, 20), Color(0.25, 0.24, 0.22), false, 2.0)
	draw_arc(Vector2(0, -2), 9.0, 0.0, TAU, 20, Color(0.75, 0.72, 0.65), 2.0)
