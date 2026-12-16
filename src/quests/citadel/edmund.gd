class_name Edmund
extends Talkable
## Edmund Tallow, the old baker of Baker's Row (Slice 4 plan section 4.8
## quest 1; Side Quests doc, Side Quest 6), outside his bakery by day (a
## [PhaseOnly] child in the scene, plan section 4.1). He gives *Collateral*
## and ends it: talking to him is a TALK event for [constant Collateral.EDMUND],
## so QuestRules hands over the loaf (stage 0) and pays the Core (stage 3).
## Beside him, on a flour sack, the loaf he sets aside every morning,
## wrapped in cloth (greybox).


func _ready() -> void:
	if npc_id == &"":
		npc_id = Collateral.EDMUND
	if speaker_name == "":
		speaker_name = "Edmund"
	if dialogue_file == "":
		dialogue_file = Collateral.DIALOGUE
	start_title = "edmund"
	draw_body = false
	super._ready()
	add_to_group(&"collateral_people")
	queue_redraw()


func _draw() -> void:
	# Placeholder: a stooped old baker in a white apron and a baker's cap,
	# and the cloth-wrapped loaf on a flour sack beside him.
	draw_colored_polygon(_ellipse(Vector2(0, 2), Vector2(12, 5)), Color(0, 0, 0, 0.3))
	draw_circle(Vector2(0, -10), 10.0, Color(0.62, 0.5, 0.4))
	draw_rect(Rect2(-7, -14, 14, 14), Color(0.96, 0.95, 0.92))
	draw_rect(Rect2(-8, -30, 16, 9), Color(0.98, 0.98, 0.96))
	draw_rect(Rect2(18, -8, 16, 12), Color(0.85, 0.8, 0.68))
	draw_colored_polygon(_ellipse(Vector2(26, -11), Vector2(8, 4)), Color(0.82, 0.74, 0.6))
