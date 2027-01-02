class_name EelStall
extends ArtProp
## The eel lady's stall in the market on Baker's Row, where the mud kid sells her fish
## (Eel Lady Plan, part 4; Mud Kid Plan, part 3). Before her stage 4 there is nothing
## here: no picture and no solid ground. By day it is open; at night the awning is
## rolled up and a cloth lies over the counter. Once he runs it there is more on it.
##
## How far the two are is read once, when the region is loaded, like [NetRack]. He
## himself is a [Citizen] and stands behind the counter; without him nothing is sold.

const GROUP: StringName = &"eel_stall"
const OPEN: StringName = &"open"
const RICH: StringName = &"rich"
const SHUT: StringName = &"shut"

var _rich: bool = false


func _ready() -> void:
	var region: Region = Region.of(self)
	var data: SaveData = region.game_state.get(&"data") as SaveData \
		if region != null and region.game_state != null else null
	draws_block = false
	visible = data != null and data.eel_lady.has_market()
	if not visible:
		footprint = Rect2()
		super._ready()
		return
	_rich = data.mud_kid.stage >= MudKid.CHIEF
	add_to_group(GROUP)
	apply(region.phase())
	if region.game_state.has_signal(&"phase_changed"):
		region.game_state.connect(&"phase_changed", apply)
	super._ready()


func apply(phase: StringName) -> void:
	state = SHUT if DayPhase.is_night(phase) else (RICH if _rich else OPEN)


func is_open() -> bool:
	return visible and state != SHUT


## Without art: a plain counter and awning, like the day market's ([MarketStalls]).
func _draw() -> void:
	if picture == null or picture.is_shown() or not visible:
		return
	const HALF: float = 72.0
	const WOOD := Color(0.42, 0.31, 0.2)
	const BLUE := Color(0.42, 0.55, 0.68)
	const CREAM := Color(0.93, 0.89, 0.8)
	var shut: bool = state == SHUT
	for x: float in [-HALF + 2.0, HALF - 6.0]:
		draw_rect(Rect2(x, -134, 4, 134), WOOD.darkened(0.3))
	draw_rect(Rect2(-HALF, -40, HALF * 2.0, 40), Color(0.45, 0.37, 0.28) if shut else WOOD)
	draw_rect(Rect2(-HALF, -44, HALF * 2.0, 6), WOOD.lightened(0.2))
	if shut:
		draw_rect(Rect2(-HALF, -136, HALF * 2.0, 9), CREAM.darkened(0.15))
		return
	for i: int in 9:
		draw_rect(Rect2(-HALF + i * 16.0, -140, 16, 24), BLUE if i % 2 == 0 else CREAM)
	for i: int in (7 if _rich else 3):
		draw_line(Vector2(-58 + i * 17, -44), Vector2(-46 + i * 17, -48), Color(0.36, 0.42, 0.22), 4.0)
