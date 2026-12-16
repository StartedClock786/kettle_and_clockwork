class_name WardIvy
extends Talkable
## Ivy at the Collateral Ward's intake window (Slice 4 plan section 4.8
## quest 1; Side Quests doc, Side Quest 6, stage 3). She works the window she
## was handed through twenty years ago. Talking to her while her stage runs is
## the TALK event for [constant Collateral.IVY]: the quest's data stamps the
## slip, takes the loaf and sets [constant Collateral.LEFT_FLAG].
##
## Once that flag is set (when the conversation ends) she takes her coat off
## the hook and walks out through the Ward's front door, [member exit_point];
## nobody can talk to her on the way. From then on her window stays empty:
## the desk, her stamp left on it and the loaf beside it. A Ward loaded with
## the flag set shows the empty window at once. The window and desk are drawn
## at this node; only her body walks. Time is injected through [method tick].

enum State { AT_WINDOW, WALKING_OUT, GONE }

## The Ward's front door (global).
@export var exit_point: Vector2 = Vector2(256, 272)
## Her walk to the door, in px/s (a placeholder, not an F1 value).
@export var walk_speed: float = 80.0

var state: State = State.AT_WINDOW
## Where her body is drawn, relative to the window.
var body_offset: Vector2 = Vector2.ZERO
var auto_step: bool = true


func _ready() -> void:
	if npc_id == &"":
		npc_id = Collateral.IVY
	if speaker_name == "":
		speaker_name = "Ivy"
	if dialogue_file == "":
		dialogue_file = Collateral.DIALOGUE
	start_title = "ivy"
	draw_body = false
	super._ready()
	add_to_group(&"collateral_people")
	if not Collateral.ivy_at_window(_data()):
		_leave_window()
		state = State.GONE
	queue_redraw()


## True while she is at her window (talkable).
func at_window() -> bool:
	return state == State.AT_WINDOW


## True once she has walked out of the door.
func is_gone() -> bool:
	return state == State.GONE


## One tick (every physics tick; tests call it).
func tick(delta: float) -> void:
	match state:
		State.AT_WINDOW:
			if not is_talking() and not Collateral.ivy_at_window(_data()):
				_leave_window()
				state = State.WALKING_OUT
		State.WALKING_OUT:
			var target: Vector2 = exit_point - global_position
			body_offset = body_offset.move_toward(target, walk_speed * delta)
			if body_offset.is_equal_approx(target):
				state = State.GONE
	queue_redraw()


func interact(player: Player) -> DialogueBox:
	if not at_window():
		return null
	return super.interact(player)


func update_prompt() -> void:
	if not at_window():
		_prompt.visible = false
		return
	super.update_prompt()


func _physics_process(delta: float) -> void:
	if auto_step:
		tick(delta)


## Out of the interactables for good: nobody talks to an empty window.
func _leave_window() -> void:
	remove_from_group(&"interactables")
	remove_from_group(&"talkables")
	monitorable = false
	if _prompt != null:
		_prompt.visible = false


func _data() -> SaveData:
	var gs: Node = _game_state()
	return gs.get(&"data") as SaveData if gs != null else null


func _draw() -> void:
	# Placeholder: the intake window (a frame with bars), the desk under it,
	# the coat hook; Ivy behind the desk while she works it.
	draw_rect(Rect2(-28, -52, 56, 30), Color(0.25, 0.25, 0.3), false, 3.0)
	for i: int in 4:
		draw_line(Vector2(-18 + i * 12, -52), Vector2(-18 + i * 12, -22), Color(0.35, 0.35, 0.4), 1.5)
	draw_rect(Rect2(-32, -6, 64, 12), Color(0.45, 0.32, 0.2))
	draw_line(Vector2(38, -40), Vector2(44, -40), Color(0.3, 0.22, 0.14), 2.0)
	if state == State.AT_WINDOW:
		# Her coat still on its hook.
		draw_rect(Rect2(38, -40, 8, 18), Color(0.3, 0.32, 0.4))
	else:
		# Her stamp left on the desk, and the loaf.
		draw_rect(Rect2(-10, -12, 8, 6), Color(0.75, 0.15, 0.12))
		draw_colored_polygon(_ellipse(Vector2(14, -9), Vector2(8, 4)), Color(0.82, 0.74, 0.6))
	if state != State.GONE:
		var b: Vector2 = body_offset + Vector2(0, -14)
		draw_circle(b, 9.0, Color(0.55, 0.42, 0.6))
		draw_rect(Rect2(b.x - 7, b.y - 14, 14, 4), Color(0.25, 0.2, 0.3))
		if state == State.WALKING_OUT:
			draw_rect(Rect2(b.x - 8, b.y - 4, 16, 14), Color(0.3, 0.32, 0.4))
