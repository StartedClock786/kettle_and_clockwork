class_name WardMatron
extends Talkable
## The Matron of the Collateral Ward (Slice 4 plan section 4.8 quest 1; Side
## Quests doc, Side Quest 6, stage 2). She reads the ledger's entry for
## E. Tallow aloud: talking to her is the TALK event for
## [constant Collateral.MATRON] (stage 1). She stays at the Ward after Ivy
## leaves.


func _ready() -> void:
	if npc_id == &"":
		npc_id = Collateral.MATRON
	if speaker_name == "":
		speaker_name = "Matron"
	if dialogue_file == "":
		dialogue_file = Collateral.DIALOGUE
	start_title = "matron"
	draw_body = false
	super._ready()
	add_to_group(&"collateral_people")
	queue_redraw()


func _draw() -> void:
	# Placeholder: a tall figure in grey with a starched white cap and a ring
	# of keys at her belt.
	draw_colored_polygon(_ellipse(Vector2(0, 2), Vector2(12, 5)), Color(0, 0, 0, 0.3))
	draw_circle(Vector2(0, -12), 11.0, Color(0.42, 0.42, 0.46))
	draw_rect(Rect2(-9, -30, 18, 6), Color(0.95, 0.95, 0.97))
	draw_arc(Vector2(8, -4), 4.0, 0.0, TAU, 10, Color(0.7, 0.62, 0.3), 1.5)
