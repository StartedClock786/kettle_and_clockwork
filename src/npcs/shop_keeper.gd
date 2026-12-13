class_name ShopKeeper
extends Talkable
## The person behind the counter of a Citadel gag shop (Slice 3 plan chunk 19,
## Citadel Area Design doc section 7.2): one per shell interior, saying the
## shop's gag in a few placeholder lines, with an answer from the active hero.
## Every keeper runs its own title (the interior id) of
## [constant DIALOGUE]. Keepers give and take nothing (section 3 rule 2); a
## talk is only a TALK event for [member npc_id], which no quest listens to
## in Slice 3. Slice 4 fills the shops in.

const DIALOGUE: String = "res://dialogue/citadel_interiors.dialogue"
## The counter in front of the keeper (placeholder), px.
const COUNTER := Rect2(-34, 4, 68, 14)


func _ready() -> void:
	if dialogue_file == "":
		dialogue_file = DIALOGUE
	draw_body = false
	super._ready()
	add_to_group(&"shop_keepers")
	queue_redraw()


func _draw() -> void:
	# Placeholder: a figure in the shop's colour behind a plain counter.
	draw_colored_polygon(_ellipse(Vector2(0, 2), Vector2(12, 5)), Color(0, 0, 0, 0.3))
	draw_circle(Vector2(0, -10), 10.0, body_color)
	draw_rect(Rect2(-9, -26, 18, 6), body_color.darkened(0.4))
	draw_rect(COUNTER, Color(0.42, 0.3, 0.18))
	draw_rect(Rect2(COUNTER.position, Vector2(COUNTER.size.x, 3)), Color(0.55, 0.4, 0.25))
