class_name Nell
extends Talkable
## Nell Ashe at the barracks gate on Garrison Steps (Slice 4 plan section
## 4.8 quest 4; Side Quests doc, Side Quest 2): a girl of about ten in a
## militia scarf far too big for her, with a dented lunch pail. She gives
## *Kill #34* and ends it: talking to her is a TALK event for
## [constant Kill34.NELL].
##
## She waits every evening (a [PhaseOnly] child, night). Before Tobin is
## tagged her quest cannot start and she plays "nell_waiting" (the gated
## giver's "not now"). After the return:
## - **the truth:** when the conversation ends she walks home (south, off
##   the gate) and is gone for good; a gate loaded after it is empty;
## - **a lie:** she waits at the gate day and night from then on, her pail
##   rusty once the bridge is down ([method Kill34.pail_rusty]).
## Time is injected through [method tick].

enum State { WAITING, WALKING_HOME, GONE }

## How far she walks home before she is gone, and how fast (placeholders,
## not F1 values).
@export var walk_home: Vector2 = Vector2(0, 260)
@export var walk_speed: float = 70.0

var state: State = State.WAITING
## Where her body is drawn, relative to this node.
var body_offset: Vector2 = Vector2.ZERO
var auto_step: bool = true


func _ready() -> void:
	if npc_id == &"":
		npc_id = Kill34.NELL
	if speaker_name == "":
		speaker_name = "Nell"
	if dialogue_file == "":
		dialogue_file = Kill34.DIALOGUE
	start_title = "nell"
	gated_quest = Kill34.QUEST
	not_now_title = "nell_waiting"
	draw_body = false
	super._ready()
	add_to_group(&"kill_34_people")
	if Kill34.mara_enlisted(_data()):
		_leave()
		state = State.GONE
	else:
		_sync_phase()
	queue_redraw()


## True while she waits at the gate (talkable when shown).
func is_waiting() -> bool:
	return state == State.WAITING


func is_gone() -> bool:
	return state == State.GONE


## One tick (every physics tick; tests call it).
func tick(delta: float) -> void:
	match state:
		State.WAITING:
			if is_talking():
				return
			if Kill34.mara_enlisted(_data()):
				_stop_talking_to()
				state = State.WALKING_HOME
			else:
				_sync_phase()
		State.WALKING_HOME:
			body_offset = body_offset.move_toward(walk_home, walk_speed * delta)
			if body_offset.is_equal_approx(walk_home):
				_leave()
				state = State.GONE
	queue_redraw()


func interact(player: Player) -> DialogueBox:
	if not is_waiting():
		return null
	return super.interact(player)


func update_prompt() -> void:
	if not is_waiting():
		_prompt.visible = false
		return
	super.update_prompt()


func _physics_process(delta: float) -> void:
	if auto_step:
		tick(delta)


## After a lie she waits in both phases: her [PhaseOnly] follows the save.
func _sync_phase() -> void:
	var po: PhaseOnly = PhaseOnly.of(self)
	if po == null:
		return
	var want: DayPhase.Show = Kill34.nell_show(_data())
	if po.when != want:
		po.when = want
		var data: SaveData = _data()
		po.apply(data.time_phase if data != null else DayPhase.NIGHT)


## Nobody talks to her on her way home.
func _stop_talking_to() -> void:
	remove_from_group(&"interactables")
	remove_from_group(&"talkables")
	monitorable = false
	if _prompt != null:
		_prompt.visible = false


## Gone for good: hidden in every phase (her [PhaseOnly] goes with her).
func _leave() -> void:
	_stop_talking_to()
	remove_from_group(&"poi")
	var po: PhaseOnly = PhaseOnly.of(self)
	if po != null:
		po.remove_from_group(&"phase_only")
		remove_child(po)
		po.queue_free()
	visible = false


func _data() -> SaveData:
	var gs: Node = _game_state()
	return gs.get(&"data") as SaveData if gs != null else null


func _draw() -> void:
	if state == State.GONE:
		return
	# Placeholder: a small girl in a militia scarf far too big for her,
	# holding a lunch pail (dented; rust-brown once it has rusted).
	var b: Vector2 = body_offset
	draw_colored_polygon(_ellipse(b + Vector2(0, 2), Vector2(9, 4)), Color(0, 0, 0, 0.3))
	draw_circle(b + Vector2(0, -9), 7.5, Color(0.6, 0.48, 0.4))
	draw_rect(Rect2(b.x - 9, b.y - 6, 18, 4), Enemy.MILITIA_SCARF)
	draw_line(b + Vector2(7, -4), b + Vector2(10, 8), Enemy.MILITIA_SCARF, 3.0)
	var rusty: bool = Kill34.pail_rusty(_data())
	var pail: Color = Color(0.55, 0.32, 0.18) if rusty else Color(0.62, 0.64, 0.68)
	draw_rect(Rect2(b.x - 14, b.y - 4, 8, 7), pail)
	draw_arc(b + Vector2(-10, -4), 4.0, PI, TAU, 8, pail.darkened(0.3), 1.0)
