class_name Florian
extends Talkable
## Maestro Florian Pointe (Slice 4 plan section 4.8 quest 8; Side Quests
## doc, Side Quest 7): an elderly fencing master with a mustache waxed into
## perfect spirals and a faded purple doublet, held in the Tax Arena for
## saluting a tax collector with his rapier. He gives *En Garde, En Gaol*
## and ends it: talking to him is the TALK event for
## [constant EnGarde.FLORIAN] (stage 0, and stage 2 once pardoned).
##
## - **Before the quest** he is in the pit fending off three militiamen
##   with a licensed soup ladle. Until the Duelist is recruited (or an F1
##   stand-in) he plays his "not now" title ([member Talkable.gated_quest]):
##   "Come back with someone who knows a proper stance."
## - **During the bouts** he stands at the side of the pit, commentating.
## - **Pardoned,** he is back in the pit with his rapier.
## - **Done:** when the last talk ends he walks out of the arena's door
##   (to camp, chunk 4's resident) at [member walk_speed]; nobody can talk to
##   him on the way. An arena loaded with the quest done is empty of him.
##
## Time is injected through [method tick].

enum State { HERE, WALKING_OUT, GONE }

## In the pit (before the bouts, and pardoned), world.
@export var pit_at: Vector2 = Vector2(384, 240)
## At the side of the pit during the bouts, world.
@export var side_at: Vector2 = Vector2(110, 220)
## The arena's door (world): where he walks out.
@export var exit_at: Vector2 = Vector2(384, 464)
## His walk to the door, in px/s (a placeholder, not an F1 value).
@export var walk_speed: float = 80.0

var state: State = State.HERE
var auto_step: bool = true


func _ready() -> void:
	if npc_id == &"":
		npc_id = EnGarde.FLORIAN
	if speaker_name == "":
		speaker_name = "Florian"
	if dialogue_file == "":
		dialogue_file = EnGarde.DIALOGUE
	start_title = "florian"
	gated_quest = EnGarde.QUEST
	not_now_title = "florian_waiting"
	draw_body = false
	super._ready()
	add_to_group(&"en_garde_people")
	if not EnGarde.florian_in_arena(_data()):
		_leave()
		state = State.GONE
		visible = false
	else:
		global_position = spot()
	queue_redraw()


## Where he stands now: at the side during the bouts, else in the pit.
func spot() -> Vector2:
	return side_at if EnGarde.bouts_run(_data()) else pit_at


func is_gone() -> bool:
	return state == State.GONE


## True while he still has his ladle (before the pardon).
func has_ladle() -> bool:
	return not EnGarde.pardoned(_data())


## One tick (every physics tick; tests call it).
func tick(delta: float) -> void:
	match state:
		State.HERE:
			if is_talking():
				return
			if not EnGarde.florian_in_arena(_data()):
				_leave()
				state = State.WALKING_OUT
			else:
				global_position = spot()
		State.WALKING_OUT:
			global_position = global_position.move_toward(exit_at, walk_speed * delta)
			if global_position.is_equal_approx(exit_at):
				state = State.GONE
				visible = false
	queue_redraw()


func interact(player: Player) -> DialogueBox:
	if state != State.HERE:
		return null
	return super.interact(player)


func update_prompt() -> void:
	if state != State.HERE:
		_prompt.visible = false
		return
	super.update_prompt()


func _physics_process(delta: float) -> void:
	if auto_step:
		tick(delta)


## Out of the interactables for good.
func _leave() -> void:
	remove_from_group(&"interactables")
	remove_from_group(&"talkables")
	monitorable = false
	if _prompt != null:
		_prompt.visible = false


func _data() -> SaveData:
	var gs: Node = _game_state()
	return gs.get(&"data") as SaveData if gs != null else null


func _draw() -> void:
	var data: SaveData = _data()
	# Before the bouts: three militiamen around him (drawn, not enemies).
	if state == State.HERE and (not EnGarde.has_started(data) \
			or EnGarde.stage_runs(data, EnGarde.OFFER_STAGE)):
		for i: int in 3:
			var at: Vector2 = Vector2.from_angle(-PI / 2.0 + TAU * float(i) / 3.0) * 34.0
			draw_circle(at + Vector2(0, -8), 8.0, Color(0.55, 0.72, 0.35))
			draw_line(at + Vector2(-6, -12), at + Vector2(6, -12), Enemy.MILITIA_SCARF, 3.0)
	# Placeholder: a thin old man in a faded purple doublet, a spiral
	# mustache; a ladle, or the rapier once pardoned.
	draw_colored_polygon(_ellipse(Vector2(0, 2), Vector2(11, 5)), Color(0, 0, 0, 0.3))
	draw_rect(Rect2(-7, -28, 14, 28), Color(0.45, 0.28, 0.5))
	draw_circle(Vector2(0, -34), 7.0, Color(0.92, 0.82, 0.7))
	draw_arc(Vector2(-4, -30), 3.0, 0.0, PI * 1.5, 6, Color(0.9, 0.9, 0.92), 1.5)
	draw_arc(Vector2(4, -30), 3.0, -PI * 0.5, PI, 6, Color(0.9, 0.9, 0.92), 1.5)
	if has_ladle():
		draw_line(Vector2(8, -16), Vector2(20, -30), Color(0.7, 0.7, 0.72), 2.0)
		draw_circle(Vector2(21, -32), 4.0, Color(0.7, 0.7, 0.72))
	else:
		draw_line(Vector2(8, -16), Vector2(30, -40), Color(0.88, 0.9, 0.95), 2.0)
		draw_line(Vector2(6, -18), Vector2(12, -12), Color(0.85, 0.7, 0.3), 3.0)
