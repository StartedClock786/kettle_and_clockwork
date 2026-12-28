class_name Pendleworth
extends Talkable
## Clerk Pendleworth (Slice 4 plan section 4.8 quest 2; Side Quests doc,
## Side Quest 1), a translucent ghost in sleeve garters and a green eyeshade,
## holding ticket #1 on the waiting bench in the Hall of Windows. He gives
## *Pending Deceased* and ends it: talking to him is the TALK event for
## [constant PendingDeceased.PENDLEWORTH] (stage 0 on his bench, stage 2 at
## Window 1).
##
## Once the sixth box is on the card (stage 2) he gets up and walks to
## Window 1, where the dusty nameplate is his own. When his talk there ends
## the quest is done and the [PendingHall] runs the montage; at its end he
## fades ([method fade_out]) and is gone for good. A hall loaded with the
## quest done has no Pendleworth. Time is injected through [method tick].

enum State { ON_BENCH, WALKING, AT_WINDOW, FADING, GONE }

## Said (in a bubble) when a window rejects the card.
const CHEERFUL: String = "Happens to everyone. Happened to me eleven thousand times."
const BUBBLE_TIME: float = 3.0
## His walk to Window 1, in px/s (a placeholder, not an F1 value).
const WALK_SPEED: float = 80.0
## How long he takes to fade, in seconds.
const FADE_TIME: float = 1.2

## His spot on the bench (global).
@export var bench_point: Vector2 = Vector2(104, 184)
## His spot at Window 1 (global).
@export var window_point: Vector2 = Vector2(104, 92)

var state: State = State.ON_BENCH
## 1 while he is there, down to 0 as he fades.
var alpha: float = 1.0
var auto_step: bool = true
var bubble: SpeechBubble


## A ghost: heroes walk through him.
func is_person() -> bool:
	return false


func _ready() -> void:
	if npc_id == &"":
		npc_id = PendingDeceased.PENDLEWORTH
	if speaker_name == "":
		speaker_name = "Pendleworth"
	if dialogue_file == "":
		dialogue_file = PendingDeceased.DIALOGUE
	start_title = "pendleworth"
	draw_body = false
	super._ready()
	add_to_group(&"pending_people")
	bubble = SpeechBubble.new()
	add_child(bubble)
	bubble.position = Vector2(0, -50)
	var data: SaveData = _data()
	if PendingDeceased.is_done(data):
		_leave()
		state = State.GONE
	elif PendingDeceased.at_window_one(data):
		global_position = window_point
		state = State.AT_WINDOW
	else:
		global_position = bench_point
	queue_redraw()


## True while he can be talked to (on the bench or at Window 1).
func is_here() -> bool:
	return state == State.ON_BENCH or state == State.AT_WINDOW


func is_gone() -> bool:
	return state == State.GONE


## A window just rejected the card: he stays cheerful.
func say_rejected() -> void:
	if is_here() or state == State.WALKING:
		bubble.say(CHEERFUL, BUBBLE_TIME)


## The montage is over: he straightens his tie, nods and fades.
func fade_out() -> void:
	if state == State.GONE or state == State.FADING:
		return
	_leave()
	state = State.FADING


## One tick (every physics tick; tests call it).
func tick(delta: float) -> void:
	match state:
		State.ON_BENCH:
			if not is_talking() and PendingDeceased.at_window_one(_data()):
				state = State.WALKING
				_set_talkable(false)
		State.WALKING:
			global_position = global_position.move_toward(window_point, WALK_SPEED * delta)
			if global_position.is_equal_approx(window_point):
				state = State.AT_WINDOW
				_set_talkable(true)
		State.FADING:
			alpha = maxf(alpha - delta / FADE_TIME, 0.0)
			if alpha <= 0.0:
				state = State.GONE
				visible = false
	queue_redraw()


func interact(player: Player) -> DialogueBox:
	if not is_here():
		return null
	return super.interact(player)


func update_prompt() -> void:
	if not is_here():
		_prompt.visible = false
		return
	super.update_prompt()


func _physics_process(delta: float) -> void:
	if auto_step:
		tick(delta)


## In or out of the interactables (Interact only picks a member). Slice 4
## chunk 8: the walk no longer switches [member monitorable] off and on: a
## player waiting beside Window 1 (where the card went in last) already
## overlapped him when it came back on, the overlap was never noticed again,
## and Interact found nobody until the player stepped away.
func _set_talkable(on: bool) -> void:
	if on:
		if not is_in_group(&"interactables"):
			add_to_group(&"interactables")
	else:
		if is_in_group(&"interactables"):
			remove_from_group(&"interactables")
		if _prompt != null:
			_prompt.visible = false


## Out of the interactables for good.
func _leave() -> void:
	_set_talkable(false)
	monitorable = false
	remove_from_group(&"talkables")
	remove_from_group(&"poi")


func _data() -> SaveData:
	var gs: Node = _game_state()
	return gs.get(&"data") as SaveData if gs != null else null


func _draw() -> void:
	if state == State.GONE:
		return
	# Placeholder: a pale, see-through clerk in a green eyeshade with sleeve
	# garters, his ticket in hand.
	var a: float = 0.55 * alpha
	draw_circle(Vector2(0, -12), 10.0, Color(0.8, 0.9, 0.95, a))
	draw_colored_polygon(_ellipse(Vector2(0, 2), Vector2(9, 4)), Color(0.8, 0.9, 0.95, a * 0.6))
	draw_rect(Rect2(-10, -24, 20, 4), Color(0.2, 0.65, 0.35, a + 0.2))
	draw_line(Vector2(-9, -6), Vector2(-5, -6), Color(0.75, 0.2, 0.2, a), 2.0)
	draw_line(Vector2(5, -6), Vector2(9, -6), Color(0.75, 0.2, 0.2, a), 2.0)
	if state == State.ON_BENCH or state == State.WALKING:
		draw_rect(Rect2(10, -10, 6, 8), Color(0.95, 0.92, 0.8, a + 0.2))
