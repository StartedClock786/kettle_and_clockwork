class_name BossLedger
extends Area2D
## The Tax Collector's ledger lying on the arena floor once he is beaten
## (Slice 3 plan section 4.11: "Re-entry: the arena is empty except his
## ledger lying on the floor; Interact reads a gag line"). Hidden and not
## interactable until its [BossArena] calls [method show_ledger]. An
## interactable on the [code]triggers[/code] layer; the line is said in the
## reader's speech bubble.

const RADIUS: float = 24.0
const LINE_TIME: float = 4.0
const LINE: String = "Last entry, in his own hand: \"Self. Paid in full.\""

## The line was read (by [param player]).
signal read_by(player: Player)

var shown: bool = false


func _ready() -> void:
	collision_layer = CollisionLayers.TRIGGERS
	collision_mask = 0
	monitoring = false
	add_to_group(&"poi")
	if get_node_or_null(^"CollisionShape2D") == null:
		var shape := CollisionShape2D.new()
		shape.name = "CollisionShape2D"
		var circle := CircleShape2D.new()
		circle.radius = RADIUS
		shape.shape = circle
		add_child(shape)
	visible = shown


## Puts it on the floor: visible and interactable.
func show_ledger() -> void:
	shown = true
	visible = true
	if not is_in_group(&"interactables"):
		add_to_group(&"interactables")
	queue_redraw()


## Called by a player's interact sensor: the gag line. Nothing while hidden.
func interact(player: Player) -> bool:
	if not shown:
		return false
	player.say(LINE, LINE_TIME)
	read_by.emit(player)
	return true


func _draw() -> void:
	# Placeholder: an open ledger lying on the floor, "PAID" across it.
	draw_rect(Rect2(-20, -10, 40, 22), Color(0.45, 0.25, 0.15))
	draw_rect(Rect2(-18, -8, 17, 18), Color(0.92, 0.88, 0.75))
	draw_rect(Rect2(1, -8, 17, 18), Color(0.92, 0.88, 0.75))
	draw_string(ThemeDB.fallback_font, Vector2(-20, 6), "PAID", HORIZONTAL_ALIGNMENT_CENTER,
		40, 11, Color(0.8, 0.1, 0.1))
	draw_string(ThemeDB.fallback_font, Vector2(-30, -16), "Ledger",
		HORIZONTAL_ALIGNMENT_CENTER, 60, 10, Color(0.95, 0.85, 0.6))
