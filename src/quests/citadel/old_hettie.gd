class_name OldHettie
extends Talkable
## Old Hettie, the last Lamplighter (*Light Tax*, Slice 4 plan sections 4.1
## and 4.8 quest 7): she sits on her doorstep on Baker's Row in the dark, by
## night only (a [PhaseOnly] child in the scene). While the quest's pieces
## stage runs, a talk with her ends with her flint in your hands
## ([method LightTax.handover_item]: a COLLECT event, saved). Once the row
## is lit she stands in the light (and cries quietly, the first time).


func _ready() -> void:
	if npc_id == &"":
		npc_id = LightTax.HETTIE
	if speaker_name == "":
		speaker_name = "Old Hettie"
	if dialogue_file == "":
		dialogue_file = LightTax.DIALOGUE
	start_title = "hettie"
	draw_body = false
	super._ready()
	talked.connect(_on_talked)
	queue_redraw()


func _on_talked(_id: StringName, _player: Player) -> void:
	LightTaxHandover.hand_over(self, LightTax.HETTIE)


func _process(delta: float) -> void:
	super._process(delta)
	queue_redraw()


func _data() -> SaveData:
	var gs: Node = _game_state()
	return gs.get(&"data") as SaveData if gs != null else null


func _draw() -> void:
	var lit: bool = LightTax.row_lit(_data())
	var shawl := Color(0.45, 0.35, 0.5)
	if lit:
		draw_circle(Vector2(0, -12), 34.0, Color(1.0, 0.65, 0.25, 0.18))
	draw_colored_polygon(_ellipse(Vector2(0, 2), Vector2(12, 5)), Color(0, 0, 0, 0.3))
	# Placeholder: a small hunched figure in a shawl on a doorstep, a long
	# lamplighter's pole beside her.
	draw_rect(Rect2(-18, 0, 36, 6), Color(0.4, 0.36, 0.32))
	draw_circle(Vector2(0, -8), 9.0, shawl)
	draw_circle(Vector2(0, -20), 6.0, Color(0.85, 0.75, 0.65))
	draw_line(Vector2(14, 4), Vector2(14, -40), Color(0.35, 0.28, 0.2), 2.0)
	draw_rect(Rect2(10, -46, 8, 6), Color(0.6, 0.5, 0.3))
