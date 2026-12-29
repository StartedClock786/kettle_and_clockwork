class_name ShortcutEnd
extends Area2D
## One end of a [TravelShortcut] (Slice 3 plan section 4.9), made by the shortcut
## at its path's first (top) or last (bottom) point. An interactable on the
## [code]triggers[/code] layer, so the nearest-interactable rule picks it.
## The bottom end draws as a closed gate with a sign until the shortcut is
## unlocked.

const RADIUS: float = 20.0

var is_top: bool = false
var shortcut: TravelShortcut

var _drawn_locked: int = -1


func _ready() -> void:
	collision_layer = CollisionLayers.TRIGGERS
	collision_mask = 0
	monitoring = false
	add_to_group(&"interactables")
	add_to_group(&"poi")
	var shape := CollisionShape2D.new()
	shape.name = "CollisionShape2D"
	var circle := CircleShape2D.new()
	circle.radius = RADIUS
	shape.shape = circle
	add_child(shape)


## True when this end is the closed gate (the bottom of a locked shortcut;
## both ends of one that does not open from the top).
func is_closed_gate() -> bool:
	if shortcut == null or shortcut.is_unlocked():
		return false
	return not is_top or not shortcut.opens_from_top


## Called by a player's interact sensor.
func interact(player: Player) -> void:
	if shortcut != null:
		shortcut.use(self, player)


func _process(_delta: float) -> void:
	var locked: int = 1 if is_closed_gate() else 0
	if locked != _drawn_locked:
		_drawn_locked = locked
		queue_redraw()


func _draw() -> void:
	# Placeholder: a platform; at a locked bottom, gate bars and the sign.
	var font: Font = ThemeDB.fallback_font
	if shortcut != null and shortcut.is_painted():
		shortcut.art.draw_end(self, font)
		return
	draw_rect(Rect2(-22, -10, 44, 20), Color(0.35, 0.3, 0.25))
	draw_rect(Rect2(-22, -10, 44, 20), Color(0.75, 0.6, 0.35), false, 2.0)
	var name_text: String = shortcut.label if shortcut != null else "Lift"
	var where: String = " (top)" if is_top else " (bottom)"
	if is_closed_gate():
		for i: int in 5:
			var x: float = -20.0 + 10.0 * float(i)
			draw_line(Vector2(x, -36), Vector2(x, 10), Color(0.25, 0.25, 0.28), 3.0)
		draw_line(Vector2(-22, -36), Vector2(22, -36), Color(0.25, 0.25, 0.28), 3.0)
		draw_string(font, Vector2(-60, -44), "CLOSED", HORIZONTAL_ALIGNMENT_CENTER,
			120, 11, Color(0.95, 0.5, 0.35))
	else:
		draw_string(font, Vector2(-60, -18), name_text + where, HORIZONTAL_ALIGNMENT_CENTER,
			120, 10, Color(0.95, 0.85, 0.6))
