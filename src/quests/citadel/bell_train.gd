class_name BellTrain
extends Node2D
## The bell train room behind the Great Tally Works' hatch (Slice 4 plan
## section 4.8 quest 10, *Overtime* stage 2), placed in its own scene with
## the three [BellRepair]s and the [QuestEnemySpawner]s of its three
## Clockwork Sentries (stage 2 quest enemies, placed with
## [code]wake_on_approach = false[/code]: they stand dormant at their
## stations, "on duty at a clock that has stopped").
##
## - **A gear touched** (any Interact at a repair, made or refused) wakes
##   every dormant Sentry in the room ([method touch_gear]); a hit wakes
##   the one hit (the Sentry's own rule).
## - **The third repair** rings the bells: a green "BONG" and "THE BELLS
##   RING" over the bells ([method on_repaired]). From then on the bells
##   are drawn swinging; the counting face stays frozen.

const BONG: String = "BONG"
const RING_TEXT: String = "THE BELLS RING"

## The three bells, over the room's north wall (local).
const BELLS: Array[Vector2] = [Vector2(-96, -150), Vector2(0, -170), Vector2(96, -150)]
## The frozen counting face (local).
const FACE: Vector2 = Vector2(0, -60)

@export var spawners_path: NodePath = ^"../SentrySpawns"

## Gear touches this scene load (tests).
var gear_touches: int = 0
## True once the bells rang in this scene (the third repair made here).
var rang: bool = false
## The last stamp shown (tests read its text).
var last_stamp: WorldStamp = null
var _t: float = 0.0


func _ready() -> void:
	add_to_group(&"bell_trains")


## Every Clockwork Sentry its spawners have placed (alive or not).
func sentries() -> Array[ClockworkSentry]:
	var out: Array[ClockworkSentry] = []
	var root: Node = get_node_or_null(spawners_path)
	if root == null:
		return out
	for sp: Node in root.get_children():
		var spawner: QuestEnemySpawner = sp as QuestEnemySpawner
		if spawner == null:
			continue
		var e: Enemy = spawner.refresh()
		if e is ClockworkSentry:
			out.append(e as ClockworkSentry)
	return out


## A hand on a gear: every dormant Sentry wakes. Returns how many woke now.
func touch_gear() -> int:
	gear_touches += 1
	var woke: int = 0
	for s: ClockworkSentry in sentries():
		if s.wake():
			woke += 1
	return woke


## A repair was made: the third rings the bells.
func on_repaired() -> void:
	if rang or not Overtime.bells_ringing(_data()):
		return
	rang = true
	var region: Region = Region.of(self)
	var parent: Node = region if region != null else get_parent()
	if parent == null:
		return
	parent.add_child(WorldStamp.create(BONG, global_position + BELLS[1] + Vector2(0, -36), 2.0,
		WorldStamp.COLOR_GREEN))
	last_stamp = WorldStamp.create(RING_TEXT, global_position + Vector2(0, -100), 2.0,
		WorldStamp.COLOR_GREEN)
	parent.add_child(last_stamp)
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	if Overtime.bells_ringing(_data()):
		queue_redraw()


func _data() -> SaveData:
	var region: Region = Region.of(self)
	var gs: Node = region.game_state if region != null else null
	return gs.get(&"data") as SaveData if gs != null else null


func _draw() -> void:
	# Placeholder: three bells on a beam, the Tally's frozen counting face
	# below them, and a few big idle gears.
	var ringing: bool = Overtime.bells_ringing(_data())
	draw_rect(Rect2(-150, -200, 300, 8), Color(0.35, 0.25, 0.15))
	for i: int in BELLS.size():
		var swing: float = sin(_t * 3.0 + float(i)) * 0.35 if ringing else 0.0
		var top: Vector2 = Vector2(BELLS[i].x, -196)
		var mouth: Vector2 = top + Vector2(sin(swing), cos(swing)) * (BELLS[i].y + 196.0 + 20.0)
		draw_line(top, mouth, Color(0.3, 0.28, 0.26), 2.0)
		draw_circle(mouth, 16.0, Color(0.8, 0.65, 0.25) if ringing else Color(0.5, 0.42, 0.25))
	draw_circle(FACE, 46.0, Color(0.85, 0.82, 0.74))
	draw_arc(FACE, 46.0, 0.0, TAU, 32, Color(0.3, 0.28, 0.26), 3.0)
	draw_string(ThemeDB.fallback_font, FACE + Vector2(-40, 4), "DEAD: 0000",
		HORIZONTAL_ALIGNMENT_CENTER, 80, 10, Color(0.4, 0.1, 0.1))
	draw_line(FACE, FACE + Vector2(0, -34), Color(0.2, 0.2, 0.2), 3.0)
	for g: Vector2 in [Vector2(-260, -40), Vector2(260, -40), Vector2(-280, 80), Vector2(280, 80)]:
		draw_arc(g, 30.0, 0.0, TAU, 24, Color(0.45, 0.4, 0.3), 6.0)
