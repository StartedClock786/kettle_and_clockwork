class_name WardLedger
extends Talkable
## The Collateral Ward's ledger on its lectern (Slice 4 plan section 4.8
## quest 1). Anyone can read it ("Read" prompt): rows of names with nobody
## released, and, once the Matron has shown you the page, the entry for
## E. Tallow; after Ivy's scene the entry carries her PAID. Reading it is a
## TALK event for [constant Collateral.LEDGER], which no stage waits for: the
## Matron reads it to you for the quest (stage 1).

const READ: String = "Read"


func is_person() -> bool:
	return false


func _ready() -> void:
	if npc_id == &"":
		npc_id = Collateral.LEDGER
	if speaker_name == "":
		speaker_name = "Ledger"
	if dialogue_file == "":
		dialogue_file = Collateral.DIALOGUE
	start_title = "ledger"
	draw_body = false
	super._ready()
	queue_redraw()


func prompt_text() -> String:
	return READ


func _draw() -> void:
	# Placeholder: a lectern with a fat open ledger.
	draw_rect(Rect2(-3, -14, 6, 16), Color(0.35, 0.24, 0.14))
	draw_rect(Rect2(-14, -24, 28, 10), Color(0.42, 0.28, 0.16))
	draw_rect(Rect2(-13, -30, 12, 8), Color(0.93, 0.9, 0.8))
	draw_rect(Rect2(1, -30, 12, 8), Color(0.93, 0.9, 0.8))
	for i: int in 3:
		draw_line(Vector2(-11, -28 + i * 2.5), Vector2(-3, -28 + i * 2.5), Color(0.3, 0.3, 0.35), 1.0)
		draw_line(Vector2(3, -28 + i * 2.5), Vector2(11, -28 + i * 2.5), Color(0.3, 0.3, 0.35), 1.0)
