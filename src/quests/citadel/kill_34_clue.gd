class_name Kill34Clue
extends Talkable
## One of *Kill #34*'s stops in the Garrison interiors (Slice 4 plan section
## 4.8 quest 4; Side Quests doc, Side Quest 2, "The Paper Trail"): the
## roster in the Barracks and the helmet shelf at the Lost & Found (read,
## a "Read" prompt), the orderly in the Infirmary and the Quartermaster
## (talked to). Each is a TALK event for its id: the quest's stages 1 to 4.
## The Quartermaster's stage pays the Core (the pay envelope), through the
## quest's data.

enum Kind { ROSTER, ORDERLY, HELMET, QUARTERMASTER }

const READ: String = "Read"
## Per kind: TALK id, speaker, dialogue title.
const IDS: Array[StringName] = [Kill34.ROSTER, Kill34.ORDERLY, Kill34.HELMET, Kill34.QUARTERMASTER]
const SPEAKERS: Array[String] = ["Roster", "Orderly", "Shelf", "Quartermaster"]
const TITLES: Array[String] = ["roster", "orderly", "helmet", "quartermaster"]

@export var kind: Kind = Kind.ROSTER


func is_person() -> bool:
	return kind == Kind.ORDERLY or kind == Kind.QUARTERMASTER


func _ready() -> void:
	if dialogue_file == "":
		dialogue_file = Kill34.DIALOGUE
	if npc_id == &"":
		npc_id = IDS[kind]
	if speaker_name == "":
		speaker_name = SPEAKERS[kind]
	if start_title == "start":
		start_title = TITLES[kind]
	draw_body = false
	super._ready()
	add_to_group(&"kill_34_people")
	queue_redraw()


## Read for the roster and the shelf; Talk for the people.
func prompt_text() -> String:
	return READ if kind == Kind.ROSTER or kind == Kind.HELMET else PROMPT


func _draw() -> void:
	match kind:
		Kind.ROSTER:
			# A long board of names on the wall.
			draw_rect(Rect2(-22, -44, 44, 32), Color(0.48, 0.36, 0.22))
			for i: int in 5:
				draw_line(Vector2(-18, -39 + i * 6), Vector2(16, -39 + i * 6), Color(0.9, 0.88, 0.8), 1.0)
		Kind.ORDERLY:
			# A tired man in a white smock.
			draw_colored_polygon(_ellipse(Vector2(0, 2), Vector2(12, 5)), Color(0, 0, 0, 0.3))
			draw_circle(Vector2(0, -10), 10.0, Color(0.9, 0.9, 0.88))
			draw_rect(Rect2(-8, -26, 16, 5), Color(0.55, 0.45, 0.4))
		Kind.HELMET:
			# A shelf of dented helmets with paper tags.
			draw_rect(Rect2(-30, -20, 60, 5), Color(0.42, 0.3, 0.18))
			for i: int in 4:
				var c: Vector2 = Vector2(-22 + i * 15, -24)
				draw_arc(c, 6.0, PI, TAU, 10, Color(0.55, 0.55, 0.58), 4.0)
				draw_rect(Rect2(c.x - 2, c.y + 4, 5, 4), Color(0.95, 0.93, 0.85))
		Kind.QUARTERMASTER:
			# A stout man behind a counter, a ledger and a pencil.
			draw_rect(Rect2(-24, -6, 48, 12), Color(0.45, 0.32, 0.2))
			draw_circle(Vector2(0, -18), 10.0, Color(0.5, 0.42, 0.3))
			draw_rect(Rect2(-8, -34, 16, 5), Enemy.MILITIA_SCARF)
