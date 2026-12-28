class_name HeraldTrumpington
extends Talkable
## Herald Trumpington (Slice 4 plan section 4.8 quest 8; Side Quests doc,
## Side Quest 7) at the rail of the nobles' box in the Tax Arena. He
## explains the buy-out rule (in Florian's offer) and **calls the bouts**:
## while *En Garde, En Gaol*'s bouts stage runs, a talk with him announces
## the next bout and, when it ends, the [EnGardeArena] starts it. Nobody can
## talk to him while a bout runs. Talking to him is also a TALK event for
## [constant EnGarde.HERALD], which no stage waits for.

const CALL: String = "Call the bout"

@export var arena_path: NodePath = ^"../EnGardeArena"


## Also during a bout, when nobody can talk to him.
func is_solid() -> bool:
	return is_visible_in_tree()


func _ready() -> void:
	if npc_id == &"":
		npc_id = EnGarde.HERALD
	if speaker_name == "":
		speaker_name = "Herald"
	if dialogue_file == "":
		dialogue_file = EnGarde.DIALOGUE
	start_title = "herald"
	draw_body = false
	super._ready()
	add_to_group(&"en_garde_people")


func arena() -> EnGardeArena:
	return get_node_or_null(arena_path) as EnGardeArena


func prompt_text() -> String:
	var a: EnGardeArena = arena()
	return CALL if a != null and a.can_call() else PROMPT


func interact(player: Player) -> DialogueBox:
	var a: EnGardeArena = arena()
	if a != null and a.is_fighting():
		return null
	return super.interact(player)


func update_prompt() -> void:
	var a: EnGardeArena = arena()
	if a != null and a.is_fighting():
		_prompt.visible = false
		return
	super.update_prompt()


func _on_finished(player: Player) -> void:
	var a: EnGardeArena = arena()
	if a != null:
		a.call_bout()
	super._on_finished(player)


func _process(delta: float) -> void:
	super._process(delta)
	queue_redraw()


func _draw() -> void:
	# Placeholder: a herald in a coin-gold tabard with a long trumpet, behind
	# the rail of the box.
	draw_colored_polygon(_ellipse(Vector2(0, 2), Vector2(12, 5)), Color(0, 0, 0, 0.3))
	draw_rect(Rect2(-8, -30, 16, 30), Color(0.85, 0.7, 0.25))
	draw_circle(Vector2(0, -36), 7.0, Color(0.92, 0.8, 0.68))
	draw_rect(Rect2(-9, -46, 18, 5), Color(0.4, 0.15, 0.2))
	draw_line(Vector2(6, -34), Vector2(26, -40), Color(0.95, 0.85, 0.4), 2.0)
	draw_circle(Vector2(27, -40), 4.0, Color(0.95, 0.85, 0.4))
	draw_rect(Rect2(-24, -6, 48, 6), Color(0.4, 0.25, 0.15))
