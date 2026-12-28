class_name CampResident
extends Node2D
## One camp resident or gag (Slice 4 plan section 4.3), spawned by
## [CampResidents] while its [CampResidentDef]'s conditions hold. Residents
## are data (section 3 rule 5): the scene only draws them and says their
## lines.
##
## The base resident stands at its spot and, the first time a player comes
## within [member line_radius] on this camp visit (this scene load), says
## [member line] in a bubble. Subclasses add the rest (Ivy's stamp, Florian's
## corrections, Horace's DING and so on).
##
## [member present] is false while the phase is one the resident does not
## keep; [CampResidents] sets it. A hidden resident draws nothing and says
## nothing. Time is injected through [method step]; [member auto_step] lets
## play feed it from [method Node._physics_process].

## A line was said (its text).
signal line_said(text: String)

const LINE_TIME: float = 3.0

@export var resident_id: StringName = &""
## Said once per visit to the first player within [member line_radius]
## ("" for none).
@export var line: String = ""
@export var line_radius: float = 120.0
@export var body_color: Color = Color(0.6, 0.55, 0.5)

## True while the resident keeps the current phase.
var present: bool = true
## True once [member line] has been said on this visit.
var line_done: bool = false
var auto_step: bool = true
var bubble: SpeechBubble


func _ready() -> void:
	add_to_group(&"camp_residents")
	bubble = SpeechBubble.new()
	add_child(bubble)
	bubble.position = Vector2(0, -40)
	PersonBody.attach(self, func() -> Vector2:
		return body_spot() if is_visible_in_tree() and present else PersonBody.NOWHERE)
	_apply_present()


## Where the person stands, from this node, solid for heroes ([PersonBody]);
## [constant PersonBody.NOWHERE] for a resident who is only a thing.
func body_spot() -> Vector2:
	return Vector2.ZERO


## Shows or hides the resident for the phase ([CampResidents] calls it).
func set_present(on: bool) -> void:
	if present == on:
		return
	present = on
	_apply_present()


func _apply_present() -> void:
	visible = present
	if not present and bubble != null:
		bubble.clear()
	queue_redraw()


## One tick of [param delta] s.
func step(delta: float) -> void:
	if not present:
		return
	if not line_done and line != "" and nearest_player_distance() <= line_radius:
		line_done = true
		say(line)
	_tick(delta)


## Subclasses: their own behaviour each tick (only while present).
func _tick(_delta: float) -> void:
	pass


func _physics_process(delta: float) -> void:
	if auto_step:
		step(delta)


func say(text: String, seconds: float = LINE_TIME) -> void:
	if bubble != null:
		bubble.say(text, seconds)
	line_said.emit(text)


## The region's players (empty outside a region).
func players() -> Array[Player]:
	var region: Region = Region.of(self)
	if region == null:
		return [] as Array[Player]
	return region.players()


## The distance to the nearest player, INF with none.
func nearest_player_distance() -> float:
	var best: float = INF
	for p: Player in players():
		best = minf(best, p.global_position.distance_to(global_position))
	return best


## The nearest player within [param radius], or null.
func nearest_player(radius: float) -> Player:
	var best: Player = null
	var best_d: float = radius
	for p: Player in players():
		var d: float = p.global_position.distance_to(global_position)
		if d <= best_d:
			best = p
			best_d = d
	return best


## The live save (null outside a game).
func save_data() -> SaveData:
	var region: Region = Region.of(self)
	if region == null or region.game_state == null:
		return null
	return region.game_state.get(&"data") as SaveData


## The live GameState (null outside a game).
func game_state() -> Node:
	var region: Region = Region.of(self)
	return region.game_state if region != null else null


## A stamp slammed onto [param at] (global), in the region.
func stamp(text: String, at: Vector2, color: Color = WorldStamp.COLOR_RED) -> WorldStamp:
	var s: WorldStamp = WorldStamp.create(text, at, 1.4, color)
	var parent: Node = get_parent()
	if parent != null:
		parent.add_child(s)
	return s


func _draw() -> void:
	if not present:
		return
	# Placeholder: a seated figure in the resident's colour.
	draw_colored_polygon(Talkable._ellipse(Vector2(0, 2), Vector2(12, 5)), Color(0, 0, 0, 0.3))
	draw_circle(Vector2(0, -10), 10.0, body_color)
	draw_rect(Rect2(-9, -26, 18, 6), body_color.darkened(0.4))
