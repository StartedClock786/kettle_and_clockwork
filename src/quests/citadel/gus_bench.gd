class_name GusBench
extends Talkable
## Gus at his travelling bench on Baker's Row (*Light Tax*, Slice 4 plan
## sections 4.1 and 4.8 quest 7): by night only (a [PhaseOnly] child in the
## scene) and only from the pieces stage through the lamps
## ([method LightTax.bench_present]); otherwise not there (hidden, not an
## interactable).
##
## Talking to him is the TALK event for [constant LightTax.BENCH] (he takes
## the three pieces and builds the prototype crate) **only with the
## Gunslinger in the talking rig's party**: without him the talk is no
## event, and Gus says "Bring the lad with my pistol." ([method
## talk_event_id]).


func _ready() -> void:
	if npc_id == &"":
		npc_id = LightTax.BENCH
	if speaker_name == "":
		speaker_name = "Gus"
	if dialogue_file == "":
		dialogue_file = LightTax.DIALOGUE
	start_title = "bench"
	draw_body = false
	super._ready()
	_sync()


## True while the bench stands on the row (by the save; the PhaseOnly
## hides it by day).
func is_present() -> bool:
	return LightTax.bench_present(_data())


func talk_event_id(player: Player) -> StringName:
	var party: Array[StringName] = player.party_ids() if player != null else []
	return LightTax.bench_event(party)


func _process(delta: float) -> void:
	_sync()
	super._process(delta)
	queue_redraw()


func _sync() -> void:
	var on: bool = is_present() or is_talking()
	if on != visible:
		visible = on
	if on and not is_in_group(&"interactables"):
		add_to_group(&"interactables")
	elif not on and is_in_group(&"interactables"):
		remove_from_group(&"interactables")


func _data() -> SaveData:
	var gs: Node = _game_state()
	return gs.get(&"data") as SaveData if gs != null else null


func _draw() -> void:
	# Placeholder: a stocky gunsmith beside a folding workbench with a crate
	# on it (the prototypes, once built).
	draw_colored_polygon(_ellipse(Vector2(0, 2), Vector2(12, 5)), Color(0, 0, 0, 0.3))
	draw_circle(Vector2(0, -10), 11.0, Color(0.55, 0.4, 0.3))
	draw_rect(Rect2(-9, -27, 18, 6), Color(0.3, 0.22, 0.15))
	draw_rect(Rect2(16, -12, 34, 6), Color(0.5, 0.35, 0.2))
	draw_line(Vector2(18, -6), Vector2(18, 4), Color(0.35, 0.25, 0.15), 2.0)
	draw_line(Vector2(48, -6), Vector2(48, 4), Color(0.35, 0.25, 0.15), 2.0)
	if LightTax.prototype_runs(_data()) and not LightTax.stage_runs(_data(), LightTax.BENCH_STAGE):
		draw_rect(Rect2(24, -24, 18, 12), Color(0.6, 0.45, 0.25))
		draw_rect(Rect2(28, -27, 4, 3), Color(1.0, 0.55, 0.15))
		draw_rect(Rect2(34, -27, 4, 3), Color(1.0, 0.55, 0.15))
