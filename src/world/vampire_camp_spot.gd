class_name VampireCampSpot
extends Node2D
## The Vampire's spot at camp (Vampire Rescue Quest doc section 5, locked
## 17a): once she is recruited, her tiny round table and the empty teacup from
## the cell stand here, and she sits at it whenever player 1 has benched her.
## The first time she is at camp she asks, in a bubble, "Charming. Who does one
## see about the rent?" and [constant INTRO_FLAG] is saved, so it is said
## once. Cosmetic otherwise (not a point of interest, nothing to talk to).

const VAMPIRE: StringName = &"vampire"
const INTRO_FLAG: StringName = &"vampire_camp_intro_seen"
const INTRO_LINE: String = "Charming. Who does one see about the rent?"
const LINE_TIME: float = 4.0
## Where she sits, from this node; solid for heroes.
const SEAT := Vector2(-2, 0)

var bubble: SpeechBubble


func _ready() -> void:
	add_to_group(&"vampire_camp_spots")
	bubble = SpeechBubble.new()
	add_child(bubble)
	PersonBody.attach(self, func() -> Vector2:
		return SEAT if is_seated() else PersonBody.NOWHERE)


## True once she has joined the roster (the table is here).
func is_shown() -> bool:
	var data: SaveData = _data()
	return data != null and data.roster.has(VAMPIRE)


## True while she sits here: recruited and in no player's party (2P: player
## 2 may field her too).
func is_seated() -> bool:
	if not is_shown():
		return false
	var region: Region = Region.of(self)
	if region == null:
		return true
	for p: Player in region.players():
		if p.party_ids().has(VAMPIRE):
			return false
	return true


## One tick (every physics tick; tests call it).
func tick() -> void:
	if not is_shown():
		return
	var data: SaveData = _data()
	if not data.flag(INTRO_FLAG):
		bubble.say(INTRO_LINE, LINE_TIME)
		var region: Region = Region.of(self)
		if region != null and region.game_state != null:
			region.game_state.call(&"set_flag", INTRO_FLAG)
	queue_redraw()


func _physics_process(_delta: float) -> void:
	tick()


func _data() -> SaveData:
	var region: Region = Region.of(self)
	if region == null or region.game_state == null:
		return null
	return region.game_state.get(&"data") as SaveData


func _draw() -> void:
	if not is_shown():
		return
	# The tiny round table and the empty teacup.
	draw_circle(Vector2(20, -2), 14.0, Color(0.45, 0.32, 0.2))
	draw_rect(Rect2(17, -2, 6, 14), Color(0.35, 0.24, 0.15))
	draw_rect(Rect2(16, -12, 8, 6), Color(0.95, 0.95, 0.95))
	if is_seated():
		draw_colored_polygon(PackedVector2Array([Vector2(-12, -24), Vector2(8, -24),
			Vector2(10, 4), Vector2(-14, 4)]), Color(0.5, 0.15, 0.35))
		draw_circle(Vector2(-2, -32), 9.0, Color(0.9, 0.88, 0.85))
