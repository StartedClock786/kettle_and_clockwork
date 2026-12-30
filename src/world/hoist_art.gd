class_name HoistArt
extends ShortcutArt
## The Goods Hoist (Slice 5 plan section 4.6): a timber tower at each end, its
## iron gate shut while that end is closed, and a rope between them. The rider
## stands in an open crate that hangs on the rope (user, 30 Dec 2026).
##
## The towers are solid (user, 30 Dec 2026), like the funicular's stations and with
## or without their pictures. An end is used from in front of its tower. The rest
## is looks only.

const TOWER: StringName = &"goods_hoist"
const CRATE: StringName = &"hoist_crate"
## A tower's ground line is this far behind its end.
const TOWER_BEHIND: float = 16.0
## Its solid ground, around that line's middle (HOIST_SOLID in make_citadel.py).
const SOLID := Rect2(-56, -44, 112, 40)
## The rope over the ground: at the towers' winches.
const ROPE_HEIGHT: float = 176.0
## The crate's ground line before its rider's feet, and its rim's corners from it.
const CRATE_FRONT: float = 14.0
const RIM: Array[Vector2] = [Vector2(-37, -62), Vector2(0, -79), Vector2(37, -62), Vector2(0, -43)]
## Where the crate's ropes come together, over the rider's feet.
const HOOK_HEIGHT: float = 140.0
const ROPE_Z: int = 4
const ROPE := Color(0.72, 0.55, 0.33)
const ROPE_EDGE := Color(0.13, 0.09, 0.07)
const LABEL_HEIGHT: float = 200.0
const LABEL_ASIDE: float = 34.0
const LABEL_COLOR := Color(0.95, 0.85, 0.6)
const CLOSED_COLOR := Color(0.95, 0.85, 0.7)

var top_tower: ArtProp
var bottom_tower: ArtProp
var rope: Node2D
## Ride -> its crate: the whole of it, with its front as the child "Front".
var crates: Dictionary[ShortcutRide, Node2D] = {}

var _seen: int = -1


func _ready() -> void:
	y_sort_enabled = true
	global_position = Vector2.ZERO
	top_tower = _tower(shortcut.top_position())
	bottom_tower = _tower(shortcut.bottom_position())
	rope = Node2D.new()
	rope.name = "Rope"
	rope.z_index = ROPE_Z
	rope.draw.connect(_draw_rope)
	add_child(rope)
	refresh()


func _process(_delta: float) -> void:
	refresh()


func is_painted() -> bool:
	return ArtCatalog.shown(TOWER) and ArtCatalog.shown(CRATE)


## Shows the gates as they are now (every frame; tests call it).
func refresh() -> void:
	top_tower.state = _gate(shortcut.top_end)
	bottom_tower.state = _gate(shortcut.bottom_end)
	if _seen != ArtCatalog.revision:
		_seen = ArtCatalog.revision
		rope.visible = is_painted()
		shortcut.queue_redraw()
		shortcut.top_end.queue_redraw()
		shortcut.bottom_end.queue_redraw()


func show_ride(ride: ShortcutRide) -> void:
	if not crates.has(ride):
		crates[ride] = _crate()
		ride.tree_exiting.connect(end_ride.bind(ride))
	var crate: Node2D = crates[ride]
	crate.visible = is_painted()
	crate.position = ride.player.global_position
	# Rope, crate, rider, the crate's front: over all they pass.
	ride.player.z_index = ROPE_Z + 1 if crate.visible else 0


func end_ride(ride: ShortcutRide) -> void:
	if not crates.has(ride):
		return
	crates[ride].queue_free()
	crates.erase(ride)
	if is_instance_valid(ride.player):
		ride.player.z_index = 0


func draw_end(end: ShortcutEnd, font: Font) -> void:
	var closed: bool = end.is_closed_gate()
	# Beside the rope, which runs off to the other tower.
	var aside: float = LABEL_ASIDE if end.is_top == (shortcut.top_position().x > shortcut.bottom_position().x) \
		else -LABEL_ASIDE
	end.draw_string(font, Vector2(aside - 80, -LABEL_HEIGHT - TOWER_BEHIND), "CLOSED" if closed else shortcut.label,
		HORIZONTAL_ALIGNMENT_CENTER, 160, 12, CLOSED_COLOR if closed else LABEL_COLOR)


static func _gate(end: ShortcutEnd) -> StringName:
	return &"idle" if end.is_closed_gate() else &"open"


func _tower(at: Vector2) -> ArtProp:
	var tower := ArtProp.new()
	tower.art_id = TOWER
	tower.position = at - Vector2(0, TOWER_BEHIND)
	tower.footprint = SOLID
	tower.draws_block = false
	tower.fades = true
	add_child(tower)
	return tower


func _crate() -> Node2D:
	var crate := Node2D.new()
	crate.name = "Crate"
	crate.z_index = ROPE_Z
	crate.draw.connect(func() -> void:
		for corner: Vector2 in RIM:
			_line(crate, corner + Vector2(0, CRATE_FRONT), Vector2(0, -HOOK_HEIGHT), 2.0)
		_line(crate, Vector2(0, -HOOK_HEIGHT), Vector2(0, -ROPE_HEIGHT - TOWER_BEHIND), 3.0))
	for part: StringName in [&"idle", &"front"]:
		var picture := ActorSprite.new()
		picture.name = "Front" if part == &"front" else "Whole"
		picture.position.y = CRATE_FRONT
		picture.show_behind_parent = part == &"idle"
		picture.z_index = 2 if part == &"front" else 0
		crate.add_child(picture)
		picture.set_art(CRATE)
		if picture.is_shown():
			picture.show_pose(part, Vector2.ZERO)
	add_child(crate)
	return crate


func _draw_rope() -> void:
	var up := Vector2(0, -ROPE_HEIGHT - TOWER_BEHIND)
	_line(rope, shortcut.top_position() + up, shortcut.bottom_position() + up, 4.0)


static func _line(on: Node2D, from: Vector2, to: Vector2, wide: float) -> void:
	on.draw_line(from, to, ROPE_EDGE, wide + 2.0, true)
	on.draw_line(from, to, ROPE, wide, true)
