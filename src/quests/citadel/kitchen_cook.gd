class_name KitchenCook
extends Talkable
## The Head Cook in the Castle Kitchens (Slice 4 plan section 4.10: the
## story buildings are filled by their quests; the Kitchens' is *Off With
## His Head (Allegedly)*, whose cabbage grows in the Kitchen Garden). She
## talks about the cabbage quota, points the way to the garden while the
## props stage runs and the cabbage is not held, and after the quest about
## the certificate. Her talk is a TALK event for [constant COOK], which no
## stage waits for. She gives and takes nothing.

const COOK: StringName = &"kitchen_cook"


func _ready() -> void:
	if npc_id == &"":
		npc_id = COOK
	if speaker_name == "":
		speaker_name = "Head Cook"
	if dialogue_file == "":
		dialogue_file = OffWithHisHead.DIALOGUE
	if start_title == "start":
		start_title = "kitchen_cook"
	draw_body = false
	super._ready()
	queue_redraw()


func _draw() -> void:
	# Placeholder: a stout cook in a white cap behind a stove with a pot.
	draw_colored_polygon(_ellipse(Vector2(0, 2), Vector2(12, 5)), Color(0, 0, 0, 0.3))
	draw_circle(Vector2(0, -10), 10.0, Color(0.85, 0.6, 0.5))
	draw_rect(Rect2(-8, -30, 16, 9), Color(0.97, 0.97, 0.95))
	draw_rect(Rect2(-30, -6, 22, 14), Color(0.22, 0.22, 0.25))
	draw_circle(Vector2(-19, -9), 6.0, Color(0.45, 0.45, 0.5))
