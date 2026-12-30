class_name Drawbridge
extends StaticBody2D
## A region's raised drawbridge (Slice 3 plan section 4.12): the Citadel's
## at the east edge of Floodgate Wharf, toward the Whispering Briar; the
## Lab's over the Lab moat. While raised it is a wall on the
## [code]world[/code] layer over the water it spans ([member size], centred
## on its position), so the far side cannot be reached. A foreclosure notice
## is nailed to it.
##
## It follows the saved flag [member lowered_flag] and never sets it: the
## Bridge-Keeper's quest takes the Foreclosure Seal and sets the flag (section
## 3 rule 2). When the flag turns up during play the notice is stamped VOID
## and the bridge lowers over [constant LOWER_TIME] s, still blocking; at the
## end it is walkable for good. A bridge whose flag is already set when the
## scene loads is down at once, with no animation. A point of interest
## (section 3 rule 9).

## The flag set and the bridge starting down (not on a load already down).
signal lowering_started
## The bridge is down and walkable (once per scene load, also when it loads
## already down).
signal lowered

## The Citadel bridge's saved flag (section 4.12).
const CITADEL_FLAG: StringName = &"bridge_citadel_lowered"
## How long the lowering takes, in s ("about 2 s"; not an F1 value).
const LOWER_TIME: float = 2.0
## A lowering ends this close to [constant LOWER_TIME] (ticks of 1/60 s add
## up to a little less).
const TIME_EPSILON: float = 0.0001
const NOTICE_TEXT: String = "FORECLOSED"
const VOID_TEXT: String = "VOID"
const WATER_COLOR := Color(0.2, 0.38, 0.6)
const WOOD_COLOR := Color(0.5, 0.34, 0.18)
const CHAIN_COLOR := Color(0.3, 0.3, 0.32)

@export var lowered_flag: StringName = CITADEL_FLAG
## The water it spans, in px: x across (west to east), y the bridge's width.
@export var size: Vector2 = Vector2(96, 64)
## Shows the painted bridge ([DrawbridgeArt]), which is made for the Citadel's
## width. Looks only.
@export var painted: bool = false

var shape: CollisionShape2D
var art: DrawbridgeArt
var _down: bool = false
var _lowering: bool = false
var _t: float = 0.0
## Without a GameState (a bridge on its own): set by [method lower].
var _flag_local: bool = false
## True until the first [method refresh] (in [method _ready]): a flag seen
## then was saved before, so the bridge is down at once.
var _loading: bool = true


func _enter_tree() -> void:
	add_to_group(&"drawbridges")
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
	if painted:
		art = DrawbridgeArt.new()
		art.bridge = self
		add_child(art)
	_loading = false


## True once it is down and walkable (for good).
func is_lowered() -> bool:
	return _down


## True while the lowering animation runs.
func is_lowering() -> bool:
	return _lowering


## True while it blocks the way across.
func is_blocking() -> bool:
	return not shape.disabled


## How far down it is: 0 raised, 1 down.
func progress() -> float:
	if _down:
		return 1.0
	return clampf(_t / LOWER_TIME, 0.0, 1.0) if _lowering else 0.0


## True once the notice is stamped VOID (the flag is set).
func notice_void() -> bool:
	return _down or _lowering


## True when the flag is set (in the save, or locally without a game).
func flag_set() -> bool:
	var gs: Node = _game_state()
	if gs != null:
		return (gs.get(&"data") as SaveData).flag(lowered_flag)
	return _flag_local


## True where [param at] (in the world) is on the deck of the lowered bridge.
func carries(at: Vector2) -> bool:
	return _down and Rect2(global_position - size / 2.0, size).has_point(at)


## Starts the lowering if the flag is set (or puts it down at once while the
## scene loads). Every physics tick; tests call it.
func refresh() -> void:
	if _down or _lowering or not flag_set():
		return
	if _loading:
		_finish()
		return
	_lowering = true
	_t = 0.0
	queue_redraw()
	_stamp_void()
	lowering_started.emit()


## Moves the lowering on by [param delta] s (every physics tick; tests call
## it).
func step(delta: float) -> void:
	refresh()
	if not _lowering:
		return
	_t += delta
	queue_redraw()
	if _t >= LOWER_TIME - TIME_EPSILON:
		_finish()


## Without a game: sets the local flag (the bridge then lowers on the next
## step). With one the bridge only follows the saved flag, so this does
## nothing there.
func lower() -> void:
	if _game_state() == null:
		_flag_local = true
	refresh()


func _physics_process(delta: float) -> void:
	step(delta)


func _finish() -> void:
	_lowering = false
	_down = true
	_t = LOWER_TIME
	shape.disabled = true
	queue_redraw()
	lowered.emit()


func _stamp_void() -> void:
	if not is_inside_tree():
		return
	var stamp: WorldStamp = WorldStamp.create(VOID_TEXT, global_position + _notice_pos() + Vector2(0, -30),
		2.0, WorldStamp.COLOR_RED)
	add_sibling(stamp)


func _game_state() -> Node:
	var region: Region = Region.of(self)
	return region.game_state if region != null else null


## Where the notice hangs: on the post at the near (west) end.
func _notice_pos() -> Vector2:
	return Vector2(-size.x / 2.0 - 18.0, -size.y / 2.0 - 10.0)


func _draw() -> void:
	# Placeholder: the water it spans, a post at each end, the deck turning
	# down from standing at the far end to lying across, and the notice.
	if art != null and art.visible:
		return
	var half: Vector2 = size / 2.0
	if not RiverArt.painted():
		draw_rect(Rect2(-half, size), WATER_COLOR)
	var post := Vector2(10, 26)
	for x: float in [-half.x - post.x, half.x]:
		draw_rect(Rect2(Vector2(x, -half.y - post.y + 8), post), Color(0.55, 0.52, 0.48))
		draw_rect(Rect2(Vector2(x, half.y - 8), post), Color(0.55, 0.52, 0.48))
	var p: float = progress()
	# The deck is hinged at the far (east) end; raised it stands up there.
	var length: float = size.x * p
	var deck := Rect2(Vector2(half.x - length, -half.y + 4), Vector2(length, size.y - 8))
	if p < 1.0:
		# The standing part, foreshortened above the hinge.
		var standing: float = size.x * (1.0 - p) * 0.6
		draw_rect(Rect2(Vector2(half.x - 12, -half.y - standing), Vector2(12, standing + size.y)),
			WOOD_COLOR.darkened(0.2))
		draw_line(Vector2(half.x - 6, -half.y - standing), Vector2(-half.x, -half.y), CHAIN_COLOR, 2.0)
		draw_line(Vector2(half.x - 6, half.y - standing), Vector2(-half.x, half.y), CHAIN_COLOR, 2.0)
	if length > 0.0:
		draw_rect(deck, WOOD_COLOR)
		var planks: int = int(length / 12.0)
		for i: int in planks:
			var x: float = half.x - length + 12.0 * float(i + 1)
			draw_line(Vector2(x, deck.position.y), Vector2(x, deck.end.y), WOOD_COLOR.darkened(0.3), 1.0)
	# The notice on the near post.
	var at: Vector2 = _notice_pos()
	draw_rect(Rect2(at + Vector2(-30, -12), Vector2(60, 22)), Color(0.92, 0.88, 0.75))
	var font: Font = ThemeDB.fallback_font
	draw_string(font, at + Vector2(-30, 2), NOTICE_TEXT, HORIZONTAL_ALIGNMENT_CENTER, 60, 9,
		Color(0.2, 0.15, 0.1))
	if notice_void():
		draw_string(font, at + Vector2(-30, 8), VOID_TEXT, HORIZONTAL_ALIGNMENT_CENTER, 60, 16,
			WorldStamp.COLOR_RED)
