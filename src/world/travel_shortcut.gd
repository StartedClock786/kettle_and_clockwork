class_name TravelShortcut
extends Node2D
## An in-scene shortcut, the plan's `Shortcut` (renamed: Godot has a native
## Shortcut class) (Slice 3 plan section 4.9, section 3 rule 7): the
## Citadel's grand funicular and its two secret lifts, and the Lab's test
## lift. Not a carriage stop: a ride moves the rig along the shortcut's path
## inside the same scene, with no scene change and no fade.
##
## The path is a [Line2D] child named "Path" (hidden; read once into world
## space): its first point is the **top** end, its last the **bottom** end.
## A [ShortcutEnd] is made at each.
##
## **Locked until used from the top:** Interact at the top end unlocks it
## (sets [member flag_id], saved) and rides down. Before that the bottom end
## is a closed gate with a sign, and Interact there only reads the sign.
## Once unlocked, Interact at either end rides to the other. A ride holds the
## rig modal for the ride time ([member GlobalTuning.funicular_ride_time] or
## [member GlobalTuning.lift_ride_time], read when it starts), keeps HP, does
## not rest and does not move the respawn point.

## Used to ride (from either end) by [param player].
signal ride_started(player: Player, from_top: bool)
signal ride_finished(player: Player, at_top: bool)
## A player read the closed gate's sign at the bottom.
signal sign_read(player: Player)

enum Kind { FUNICULAR, LIFT }

const SIGN_TIME: float = 2.5
const RAIL_COLOR: Color = Color(0.45, 0.35, 0.22)

## The saved flag that records it unlocked ([constant WorldMap.SHORTCUT_FLAGS]).
@export var flag_id: StringName = &""
@export var kind: Kind = Kind.LIFT
## What the closed gate's sign says, shown over the player who reads it.
@export var sign_text: String = "Closed for maintenance. Opens from above."
## A name for the end labels ("Funicular", "Lift").
@export var label: String = "Lift"
## False for a shortcut opened by something else (Slice 4 chunk 17: the
## postern and the hedge maze path, a hero spot's reward sets
## [member flag_id]): until then both ends read the sign.
@export var opens_from_top: bool = true
## The funicular's trestles: the ground line (world y) of each, from the top
## down. Looks only.
@export var trestles: PackedFloat32Array = PackedFloat32Array()

## A goods hoist: a painted tower at each end and a crate on a rope ([HoistArt]).
## Its towers are solid, with or without their pictures.
@export var hoist: bool = false

## The path in world space, top (distance 0) to bottom.
var path: PatrolPath = PatrolPath.new()
var top_end: ShortcutEnd
var bottom_end: ShortcutEnd
## The rides running now (one per rig).
var rides: Array[ShortcutRide] = []
## Its pictures; null for a plain lift.
var art: ShortcutArt

var _local_points: PackedVector2Array = PackedVector2Array()
var _unlocked_local: bool = false


func _ready() -> void:
	add_to_group(&"shortcuts")
	var line: Line2D = get_node_or_null(^"Path") as Line2D
	if line == null or line.points.size() < 2:
		push_error("Shortcut %s needs a Line2D child 'Path' with 2 or more points." % name)
		return
	var world := PackedVector2Array()
	for p: Vector2 in line.points:
		world.append(line.global_transform * p)
		_local_points.append(global_transform.affine_inverse() * (line.global_transform * p))
	line.hide()
	path = PatrolPath.new(world, false)
	top_end = _make_end(true, world[0])
	bottom_end = _make_end(false, world[world.size() - 1])
	if kind == Kind.FUNICULAR or hoist:
		art = FunicularArt.new() if kind == Kind.FUNICULAR else HoistArt.new()
		art.name = "Art"
		art.shortcut = self
		add_child(art)
	queue_redraw()


func top_position() -> Vector2:
	return path.point_at(0.0)


func bottom_position() -> Vector2:
	return path.point_at(path.length())


## The point [param t] of the way from the top (0) to the bottom (1).
func point_at(t: float) -> Vector2:
	return path.point_at(clampf(t, 0.0, 1.0) * path.length())


func ride_time() -> float:
	if kind == Kind.FUNICULAR:
		return Tuning.globals.funicular_ride_time
	return Tuning.globals.lift_ride_time


func is_unlocked() -> bool:
	var gs: Node = _game_state()
	if gs != null:
		return (gs.get(&"data") as SaveData).flag(flag_id)
	return _unlocked_local


## Unlocks it (saved through GameState, a FLAG event). True the first time.
func unlock() -> bool:
	if is_unlocked():
		return false
	var gs: Node = _game_state()
	if gs != null:
		gs.call(&"set_flag", flag_id, true)
	else:
		_unlocked_local = true
	_redraw_ends()
	return true


## Interact at [param end] by [param player]. Returns the ride started, or
## null (a locked bottom: the sign is read instead; a rig already busy).
func use(end: ShortcutEnd, player: Player) -> ShortcutRide:
	if player.has_modal():
		return null
	if end.is_top and opens_from_top:
		unlock()
	elif not is_unlocked():
		player.say(sign_text, SIGN_TIME)
		sign_read.emit(player)
		return null
	return start_ride(player, end.is_top)


## True while its pictures replace the drawn placeholder.
func is_painted() -> bool:
	return art != null and art.is_painted()


## Starts a ride for [param player] from the top (down) or the bottom (up).
func start_ride(player: Player, from_top: bool) -> ShortcutRide:
	var ride := ShortcutRide.new()
	ride.name = "Ride%d" % player.player_index
	ride.shortcut = self
	ride.player = player
	ride.from_top = from_top
	ride.duration = ride_time()
	add_child(ride)
	rides.append(ride)
	ride.begin()
	ride_started.emit(player, from_top)
	return ride


## Called by a ride when it ends.
func ride_done(ride: ShortcutRide) -> void:
	rides.erase(ride)
	ride_finished.emit(ride.player, not ride.from_top)


func _make_end(top: bool, at: Vector2) -> ShortcutEnd:
	var end := ShortcutEnd.new()
	end.name = "TopEnd" if top else "BottomEnd"
	end.is_top = top
	end.shortcut = self
	add_child(end)
	end.global_position = at
	return end


func _redraw_ends() -> void:
	for end: ShortcutEnd in [top_end, bottom_end]:
		if end != null:
			end.queue_redraw()


func _game_state() -> Node:
	var region: Region = Region.of(self)
	return region.game_state if region != null else null


func _draw() -> void:
	# Placeholder: two cables along the path.
	if _local_points.size() < 2 or is_painted():
		return
	draw_polyline(_local_points, RAIL_COLOR, 3.0)
	var offset := PackedVector2Array()
	for p: Vector2 in _local_points:
		offset.append(p + Vector2(8, 0))
	draw_polyline(offset, RAIL_COLOR.darkened(0.3), 2.0)
