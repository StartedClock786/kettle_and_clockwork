class_name LightTaxNotice
extends Talkable
## The Light Tax notice pinned to the last lamp-post of Baker's Row (*Light
## Tax*, Slice 4 plan section 4.8 quest 7): once the row is lit it can be
## read, and its dialogue holds the quest's flavour choice, **pay it** or
## **burn it** (one choice flag, [constant LightTax.PAY] /
## [constant LightTax.BURN]; it changes no reward). Before the row is lit it
## is part of the seal and nobody can read it (not an interactable). A
## burnt notice is drawn as ash; a paid one stamped PAID.


func is_person() -> bool:
	return false


func _ready() -> void:
	if npc_id == &"":
		npc_id = LightTax.NOTICE
	if speaker_name == "":
		speaker_name = "Notice"
	if dialogue_file == "":
		dialogue_file = LightTax.DIALOGUE
	start_title = "notice"
	draw_body = false
	prompt_radius = 48.0
	super._ready()
	remove_from_group(&"poi")
	_sync()


## True while it can be read: the row is lit.
func is_readable() -> bool:
	return LightTax.row_lit(_data())


func prompt_text() -> String:
	return "Read"


func _process(delta: float) -> void:
	_sync()
	super._process(delta)
	queue_redraw()


func _sync() -> void:
	var on: bool = is_readable()
	if on and not is_in_group(&"interactables"):
		add_to_group(&"interactables")
	elif not on and is_in_group(&"interactables"):
		remove_from_group(&"interactables")


func update_prompt() -> void:
	super.update_prompt()
	if not is_readable():
		_prompt.visible = false


func _data() -> SaveData:
	var gs: Node = _game_state()
	return gs.get(&"data") as SaveData if gs != null else null


func _draw() -> void:
	var c: StringName = LightTax.choice(_data())
	if c == LightTax.BURN:
		draw_rect(Rect2(-7, -30, 14, 4), Color(0.2, 0.18, 0.16))
		return
	draw_rect(Rect2(-7, -38, 14, 18), Color(0.92, 0.88, 0.75))
	draw_rect(Rect2(-7, -38, 14, 18), Color(0.6, 0.1, 0.1), false, 1.0)
	if c == LightTax.PAY:
		draw_string(ThemeDB.fallback_font, Vector2(-12, -26), "PAID", HORIZONTAL_ALIGNMENT_CENTER,
			24, 7, Color(0.75, 0.1, 0.1))
