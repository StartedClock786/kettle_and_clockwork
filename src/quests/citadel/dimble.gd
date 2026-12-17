class_name Dimble
extends Talkable
## Headsman Dimble (Slice 4 plan section 4.8 quest 3; Side Quests doc, Side
## Quest 3): a huge executioner in a black hood with a hand-knitted pompom,
## beside the scaffold on Garrison Steps by day (a [PhaseOnly] child in the
## scene, plan section 4.1). Twenty-two years, zero executions. He gives
## *Off With His Head (Allegedly)* and ends it: talking to him is the TALK
## event for [constant OffWithHisHead.DIMBLE] (stage 0, and stage 3 when he
## comes round from his faint and the certificate is filled in).
##
## Drawn standing; flat on the boards from the end of the show until he is
## talked round (stage 3: he saw the jam); afterwards beside his block.


func _ready() -> void:
	if npc_id == &"":
		npc_id = OffWithHisHead.DIMBLE
	if speaker_name == "":
		speaker_name = "Dimble"
	if dialogue_file == "":
		dialogue_file = OffWithHisHead.DIALOGUE
	start_title = "dimble"
	draw_body = false
	super._ready()
	add_to_group(&"scaffold_people")
	queue_redraw()


## True from the end of the show until he is talked round (stage 3).
func is_fainted() -> bool:
	var data: SaveData = _data()
	return data != null and not OffWithHisHead.is_done(data) \
			and OffWithHisHead.stage(data) == OffWithHisHead.CERTIFICATE_STAGE


func _process(delta: float) -> void:
	super._process(delta)
	queue_redraw()


func _data() -> SaveData:
	var gs: Node = _game_state()
	return gs.get(&"data") as SaveData if gs != null else null


func _draw() -> void:
	var black := Color(0.08, 0.08, 0.1)
	var pompom := Color(0.85, 0.3, 0.35)
	if is_fainted():
		# Placeholder: flat on his back, hood up, pompom flopped; "faint"
		# stars over him.
		draw_colored_polygon(_ellipse(Vector2(0, 2), Vector2(22, 6)), Color(0, 0, 0, 0.3))
		draw_rect(Rect2(-20, -8, 34, 12), black)
		draw_circle(Vector2(18, -2), 8.0, black)
		draw_circle(Vector2(27, -6), 3.5, pompom)
		for i: int in 3:
			draw_circle(Vector2(10 + i * 8, -18 - (i % 2) * 4), 2.0, Color(1.0, 0.9, 0.3))
		return
	# Placeholder: a huge figure in a black hood with a knitted pompom.
	draw_colored_polygon(_ellipse(Vector2(0, 2), Vector2(16, 6)), Color(0, 0, 0, 0.3))
	draw_rect(Rect2(-13, -22, 26, 24), black)
	draw_circle(Vector2(0, -28), 12.0, black)
	draw_rect(Rect2(-7, -31, 5, 3), Color(0.9, 0.85, 0.75))
	draw_rect(Rect2(2, -31, 5, 3), Color(0.9, 0.85, 0.75))
	draw_circle(Vector2(0, -42), 5.0, pompom)
