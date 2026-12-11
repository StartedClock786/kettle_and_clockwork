class_name TaxOfficeGate
extends StaticBody2D
## The Tax Office door (Slice 3 plan section 4.10): the Keep gate in the
## Citadel, the Lab Keep's gate in the Lab. A wall on the [code]world[/code]
## layer, [member size] wide, centred on its position, until the flag
## [member open_flag] ([constant StampBook.KEPT_FLAG]) is set: the clerk
## outside it takes the full Appointment Slip (the Appointment quest's last
## stage sets the flag) and from then on the gate is open for good. The flag
## is saved, so it is open on every later visit too.
##
## It reads the flag every physics tick; it never sets it. A point of
## interest (section 3 rule 9).

## The gate opened (once per scene load, also when it loads already open).
signal opened

const BARS_COLOR: Color = Color(0.25, 0.22, 0.2)
const SIGN_TEXT: String = "APPOINTMENT ONLY"

@export var open_flag: StringName = StampBook.KEPT_FLAG
## The gap it closes, in px.
@export var size: Vector2 = Vector2(64, 32)

var shape: CollisionShape2D
var _open: bool = false
## Without a GameState (a gate opened on its own): opened by [method open].
var _flag_local: bool = false


func _enter_tree() -> void:
	add_to_group(&"tax_office_gates")
	add_to_group(&"poi")


func _ready() -> void:
	collision_layer = CollisionLayers.WORLD
	collision_mask = 0
	shape = get_node_or_null(^"CollisionShape2D") as CollisionShape2D
	if shape == null:
		shape = CollisionShape2D.new()
		shape.name = "CollisionShape2D"
		add_child(shape)
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	refresh()


## True once the gate is open (for good).
func is_open() -> bool:
	return _open


## True while it blocks the way.
func is_blocking() -> bool:
	return not shape.disabled


## True when the flag is set (in the save, or locally without a game).
func flag_set() -> bool:
	var gs: Node = _game_state()
	if gs != null:
		return (gs.get(&"data") as SaveData).flag(open_flag)
	return _flag_local


## Opens it if its flag is set (every physics tick; tests call it).
func refresh() -> void:
	if not _open and flag_set():
		_set_open()


## Without a game: sets the local flag and opens. With one the gate only
## follows the saved flag (the quest sets it), so this does nothing there.
func open() -> void:
	if _game_state() == null:
		_flag_local = true
	refresh()


func _physics_process(_delta: float) -> void:
	refresh()


func _set_open() -> void:
	_open = true
	shape.disabled = true
	queue_redraw()
	opened.emit()


func _game_state() -> Node:
	var region: Region = Region.of(self)
	return region.game_state if region != null else null


func _draw() -> void:
	# Placeholder: two stone posts; iron bars and a sign while closed.
	var half: Vector2 = size / 2.0
	var post := Vector2(10, size.y + 16)
	draw_rect(Rect2(Vector2(-half.x - post.x, half.y - post.y), post), Color(0.55, 0.52, 0.48))
	draw_rect(Rect2(Vector2(half.x, half.y - post.y), post), Color(0.55, 0.52, 0.48))
	if _open:
		return
	var bars: int = 7
	for i: int in bars:
		var x: float = -half.x + size.x * (float(i) + 0.5) / float(bars)
		draw_line(Vector2(x, -half.y - 12), Vector2(x, half.y), BARS_COLOR, 3.0)
	draw_line(Vector2(-half.x, -half.y), Vector2(half.x, -half.y), BARS_COLOR, 3.0)
	draw_rect(Rect2(-46, -half.y - 30, 92, 14), Color(0.85, 0.8, 0.65))
	draw_string(ThemeDB.fallback_font, Vector2(-46, -half.y - 19), SIGN_TEXT,
		HORIZONTAL_ALIGNMENT_CENTER, 92, 10, Color(0.5, 0.1, 0.08))
