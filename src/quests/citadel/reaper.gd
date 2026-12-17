class_name Reaper
extends Talkable
## The Reaper (Slice 4 plan section 4.8 quest 5; Side Quests doc, Side
## Quest 4): a tall robed skeleton in a cardigan, sitting on the Grand Stair
## at the Gilded Heights landing by day (a [PhaseOnly] child in the scene,
## plan section 4.1) with a cardboard box of desk things. The Citadel
## impounded his scythe and replaced him with AME-1. He gives *Death and
## Taxes* and ends it: talking to him is the TALK event for
## [constant DeathAndTaxes.REAPER] (stage 0, and stage 3 when AME-1 is
## beaten).
##
## Drawn sitting with his box; once AME-1 is beaten he has his scythe back.


func _ready() -> void:
	if npc_id == &"":
		npc_id = DeathAndTaxes.REAPER
	if speaker_name == "":
		speaker_name = "Reaper"
	if dialogue_file == "":
		dialogue_file = DeathAndTaxes.DIALOGUE
	start_title = "reaper"
	draw_body = false
	super._ready()
	queue_redraw()


## True once AME-1 is beaten: the scythe is his again.
func has_scythe() -> bool:
	return DeathAndTaxes.scythe_back(_data())


func _process(delta: float) -> void:
	super._process(delta)
	queue_redraw()


func _data() -> SaveData:
	var gs: Node = _game_state()
	return gs.get(&"data") as SaveData if gs != null else null


func _draw() -> void:
	var robe := Color(0.12, 0.12, 0.14)
	var cardigan := Color(0.55, 0.42, 0.3)
	var bone := Color(0.92, 0.9, 0.82)
	# Placeholder: a tall robed figure sitting on a step, a cardigan over the
	# robe, a skull under the hood; the box of desk things beside him.
	draw_colored_polygon(_ellipse(Vector2(0, 2), Vector2(16, 6)), Color(0, 0, 0, 0.3))
	draw_rect(Rect2(-11, -30, 22, 32), robe)
	draw_rect(Rect2(-12, -26, 24, 14), cardigan)
	draw_circle(Vector2(0, -38), 9.0, robe)
	draw_circle(Vector2(0, -36), 6.0, bone)
	draw_rect(Rect2(-3, -38, 2, 2), Color.BLACK)
	draw_rect(Rect2(1, -38, 2, 2), Color.BLACK)
	draw_rect(Rect2(14, -10, 18, 12), Color(0.7, 0.58, 0.38))
	draw_line(Vector2(17, -14), Vector2(20, -8), Color(0.3, 0.5, 0.3), 2.0)
	draw_circle(Vector2(27, -12), 3.0, Color(0.85, 0.85, 0.8))
	if has_scythe():
		draw_line(Vector2(-16, 4), Vector2(-16, -58), Color(0.45, 0.32, 0.2), 3.0)
		draw_arc(Vector2(-4, -58), 14.0, PI, TAU * 0.98, 12, Color(0.8, 0.82, 0.86), 3.0)
