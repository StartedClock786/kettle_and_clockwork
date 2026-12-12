class_name GreatTally
extends MapLandmark
## The Great Tally (Slice 3 plan sections 4.11 and 4.13, area doc sections 1
## and 4): the brass counting engine on the Keep, visible from everywhere.
## Its face shows the region's kill count ([member RegionState.kill_count]
## of [member counted_region]), read every frame.
##
## **The Tally stops** when the Tax Collector dies
## ([constant DEFEATED_FLAG]): from then on the face no longer moves. It
## keeps the count it showed when it stopped in this visit, or the count when
## the scene loads if the flag was already set. Slice 3 only freezes the face;
## the city-wide consequences are Slice 4.

const DEFEATED_FLAG: StringName = &"boss_tax_collector_defeated"
const BRASS := Color(0.78, 0.6, 0.25)

## The region whose kills the face counts.
@export var counted_region: StringName = &"citadel"

## The number on the face now.
var shown_count: int = 0
## True once the Tally has stopped.
var stopped: bool = false
## Kills without a GameState (a Tally on its own; tests).
var local_count: int = 0

var _hand: float = 0.0


func _ready() -> void:
	super._ready()
	refresh()


## Reads the kill count and the flag (every frame; tests call it).
func refresh() -> void:
	if stopped:
		return
	shown_count = _read_count()
	if _flag_set():
		stopped = true
	queue_redraw()


func _process(delta: float) -> void:
	if not stopped:
		_hand = fmod(_hand + delta * 0.5, TAU)
	refresh()


func _read_count() -> int:
	var gs: Node = _game_state()
	if gs == null:
		return local_count
	var data: SaveData = gs.get(&"data") as SaveData
	if data == null or not data.has_region(counted_region):
		return 0
	return (gs.call(&"region", counted_region) as RegionState).kill_count


func _flag_set() -> bool:
	var gs: Node = _game_state()
	if gs == null:
		return false
	return (gs.get(&"data") as SaveData).flag(DEFEATED_FLAG)


func _game_state() -> Node:
	var region: Region = Region.of(self)
	return region.game_state if region != null else null


func _draw() -> void:
	# Placeholder: a brass tower with a round face, the count in big digits
	# and one hand that turns until the Tally stops.
	var font: Font = ThemeDB.fallback_font
	draw_rect(Rect2(-120, -40, 240, 200), BRASS.darkened(0.3))
	draw_circle(Vector2(0, -40), 110.0, BRASS)
	draw_circle(Vector2(0, -40), 92.0, Color(0.95, 0.9, 0.78))
	draw_line(Vector2(0, -40), Vector2(0, -40) + Vector2.from_angle(_hand - PI / 2.0) * 80.0,
		Color(0.2, 0.15, 0.1), 4.0)
	draw_string(font, Vector2(-90, -20), str(shown_count), HORIZONTAL_ALIGNMENT_CENTER,
		180, 48, Color(0.25, 0.12, 0.08))
	draw_string(font, Vector2(-120, -160), label, HORIZONTAL_ALIGNMENT_CENTER, 240, 16,
		Color(0.98, 0.9, 0.65))
	if stopped:
		draw_string(font, Vector2(-90, 30), "STOPPED", HORIZONTAL_ALIGNMENT_CENTER, 180, 16,
			Color(0.6, 0.1, 0.08))
