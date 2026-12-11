class_name CarriageStop
extends Node2D
## A carriage stop (Slice 3 plan section 4.9): an id, a coachman ([Coachman],
## a child), a spawn marker (a child [SpawnMarker] whose id is the one
## [constant WorldMap.CARRIAGE_STOPS] gives) and a [CarriageStyle]. Its
## region and display name come from [WorldMap] (a test checks that every
## listed stop is placed in its scene with its marker).
##
## Talking to the coachman the first time unlocks the stop (saved); after that
## Interact opens the travel menu. The style is cosmetic: travel never reads
## it. Where the region has a map, the stop gets a [MapPost] (a framed map on
## a post, section 4.10) beside the carriage.

const DEFAULT_STYLE: String = "res://src/data/carriage_style_camp.tres"
## Where the map post stands, from the stop (east of the name post).
const MAP_POST_OFFSET: Vector2 = Vector2(104, 24)

## The id in the save and in [WorldMap].
@export var stop_id: StringName = &""
## How the carriage looks (per region). Null = the camp cart.
@export var style: CarriageStyle = null

## Unlocked state without a GameState (a stop opened on its own).
var _unlocked_local: bool = false


func _enter_tree() -> void:
	add_to_group(&"carriage_stops")
	add_to_group(&"poi")


func _ready() -> void:
	if style == null:
		style = load(DEFAULT_STYLE) as CarriageStyle
	var region: Region = Region.of(self)
	if region != null and region.has_map() and map_post() == null:
		var post := MapPost.new()
		post.name = "MapPost"
		post.position = MAP_POST_OFFSET
		add_child(post)
	queue_redraw()


## The stop's region: its scene id from [WorldMap] (&"" if unlisted).
func region_id() -> StringName:
	if not WorldMap.has_carriage_stop(stop_id):
		return &""
	return (WorldMap.CARRIAGE_STOPS[stop_id] as Array)[0] as StringName


func display_name() -> String:
	if not WorldMap.has_carriage_stop(stop_id):
		return String(stop_id)
	return String((WorldMap.CARRIAGE_STOPS[stop_id] as Array)[2])


## The spawn marker id a trip here lands on.
func spawn_id() -> StringName:
	if not WorldMap.has_carriage_stop(stop_id):
		return &""
	return (WorldMap.CARRIAGE_STOPS[stop_id] as Array)[1] as StringName


func coachman() -> Coachman:
	for child: Node in get_children():
		if child is Coachman:
			return child as Coachman
	return null


## The stop's map post (only where the region has a map), or null.
func map_post() -> MapPost:
	for child: Node in get_children():
		if child is MapPost:
			return child as MapPost
	return null


func spawn_marker() -> SpawnMarker:
	for child: Node in get_children():
		if child is SpawnMarker:
			return child as SpawnMarker
	return null


func is_unlocked() -> bool:
	var gs: Node = _game_state()
	if gs != null:
		return bool(gs.call(&"is_stop_unlocked", stop_id))
	return _unlocked_local


## Unlocks this stop (saved). True the first time.
func unlock() -> bool:
	var gs: Node = _game_state()
	if gs != null:
		return bool(gs.call(&"unlock_carriage_stop", stop_id))
	if _unlocked_local:
		return false
	_unlocked_local = true
	return true


## The carriage network this stop's menu reads (the live save's, or an
## empty-save network without a GameState).
func network() -> CarriageNet:
	var gs: Node = _game_state()
	if gs != null:
		return gs.call(&"carriages") as CarriageNet
	var unlocked: Array[StringName] = [WorldMap.CAMP_STOP]
	if _unlocked_local:
		unlocked.append(stop_id)
	return WorldMap.carriage_net(unlocked)


## The colours the carriage is drawn with: body, trim, wheels, horse (all
## from [member style]; tests check the look is all it changes).
func drawn_colors() -> Array[Color]:
	var s: CarriageStyle = style if style != null else load(DEFAULT_STYLE) as CarriageStyle
	return [s.body_color, s.trim_color, s.wheel_color, s.horse_color]


func _game_state() -> Node:
	var region: Region = Region.of(self)
	return region.game_state if region != null else null


func _draw() -> void:
	# Placeholder: a box carriage on two wheels, a horse in front (west), and a
	# post with the stop's name.
	var c: Array[Color] = drawn_colors()
	draw_colored_polygon(Talkable._ellipse(Vector2(10, 4), Vector2(64, 10)), Color(0, 0, 0, 0.25))
	draw_rect(Rect2(-10, -44, 56, 36), c[0])
	draw_rect(Rect2(-10, -44, 56, 36), c[1], false, 2.0)
	draw_rect(Rect2(-4, -38, 14, 12), c[1].darkened(0.3))
	draw_rect(Rect2(26, -38, 14, 12), c[1].darkened(0.3))
	draw_circle(Vector2(0, -6), 9.0, c[2])
	draw_circle(Vector2(36, -6), 9.0, c[2])
	draw_rect(Rect2(-52, -30, 34, 16), c[3])
	draw_rect(Rect2(-58, -40, 10, 16), c[3])
	draw_line(Vector2(-48, -14), Vector2(-48, 0), c[3].darkened(0.3), 3.0)
	draw_line(Vector2(-24, -14), Vector2(-24, 0), c[3].darkened(0.3), 3.0)
	draw_line(Vector2(64, 0), Vector2(64, -52), Color(0.35, 0.25, 0.15), 3.0)
	draw_string(ThemeDB.fallback_font, Vector2(30, -58), display_name(),
		HORIZONTAL_ALIGNMENT_CENTER, 70, 10, Color(0.95, 0.85, 0.6))
