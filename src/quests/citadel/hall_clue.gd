class_name HallClue
extends Talkable
## One of *Pending Deceased*'s clues in the Hall of Windows (Slice 4 plan
## section 4.8 quest 2; Side Quests doc, Side Quest 1, "The Clues"): the
## poster above the ticket machine, the leaflet at Window 4, the brass plaque
## at Window 6, the note taped to Window 5 (all read, a "Read" prompt) and
## Mrs. Higgle, a ghost in the queue (talked to). The sixth clue is
## Pendleworth's own memory, in his dialogue. Reading one is a TALK event for
## its id, which no stage waits for. Mrs. Higgle takes her papers in the
## montage and is gone after it ([method leave]).

enum Kind { POSTER, LEAFLET, PLAQUE, NOTE, GHOST }

const READ: String = "Read"

@export var kind: Kind = Kind.POSTER


## Mrs. Higgle is a ghost: heroes walk through her too.
func is_person() -> bool:
	return false


func _ready() -> void:
	if dialogue_file == "":
		dialogue_file = PendingDeceased.DIALOGUE
	if npc_id == &"":
		npc_id = StringName("hall_" + String(Kind.keys()[kind]).to_lower())
	if start_title == "start":
		start_title = String(npc_id)
	draw_body = false
	super._ready()
	add_to_group(&"pending_clues")
	if kind == Kind.GHOST and PendingDeceased.is_done(_data()):
		leave()
	queue_redraw()


## Mrs. Higgle has her papers at last (the montage's end): she is gone for
## good. Props never leave.
func leave() -> void:
	if kind != Kind.GHOST:
		return
	visible = false
	monitorable = false
	remove_from_group(&"interactables")
	remove_from_group(&"talkables")
	remove_from_group(&"poi")
	if _prompt != null:
		_prompt.visible = false


func is_gone() -> bool:
	return kind == Kind.GHOST and not visible


func update_prompt() -> void:
	if is_gone():
		_prompt.visible = false
		return
	super.update_prompt()


func _data() -> SaveData:
	var gs: Node = _game_state()
	return gs.get(&"data") as SaveData if gs != null else null


func prompt_text() -> String:
	return PROMPT if kind == Kind.GHOST else READ


func _draw() -> void:
	match kind:
		Kind.POSTER:
			draw_rect(Rect2(-14, -36, 28, 22), Color(0.85, 0.78, 0.55))
			draw_rect(Rect2(-14, -36, 28, 22), Color(0.4, 0.3, 0.15), false, 1.5)
			draw_rect(Rect2(-9, -30, 18, 3), Color(0.6, 0.12, 0.1))
		Kind.LEAFLET:
			draw_rect(Rect2(-6, -10, 12, 9), Color(0.92, 0.92, 0.85))
			draw_line(Vector2(-4, -7), Vector2(4, -7), Color(0.3, 0.3, 0.35), 1.0)
			draw_line(Vector2(-4, -4), Vector2(3, -4), Color(0.3, 0.3, 0.35), 1.0)
		Kind.PLAQUE:
			draw_rect(Rect2(-10, -18, 20, 10), Color(0.75, 0.6, 0.25))
			draw_rect(Rect2(-10, -18, 20, 10), Color(0.4, 0.3, 0.1), false, 1.0)
		Kind.NOTE:
			draw_rect(Rect2(-6, -16, 12, 10), Color(0.98, 0.95, 0.6))
			draw_line(Vector2(-6, -16), Vector2(-2, -18), Color(0.8, 0.8, 0.75), 2.0)
		Kind.GHOST:
			# Mrs. Higgle: a translucent old lady with a hat and a fat bundle
			# of rejected forms.
			draw_circle(Vector2(0, -12), 10.0, Color(0.82, 0.85, 0.95, 0.55))
			draw_rect(Rect2(-11, -26, 22, 5), Color(0.55, 0.4, 0.6, 0.7))
			draw_rect(Rect2(8, -8, 9, 8), Color(0.95, 0.92, 0.85, 0.7))
