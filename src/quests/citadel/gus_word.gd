class_name GusWord
extends Talkable
## Gus Flintwhistle with a word for the party (*Light Tax*, Slice 4 plan
## section 4.8 quest 7), beside his stall at camp: a [Talkable] the
## [GunsmithStall] makes as its child, so the stall itself stays the shop.
## It is there (shown, an interactable) only while Gus has words
## ([method LightTax.gus_has_word]):
##
## - the offer, once all four Gunsmith upgrades are owned and the quest has
##   not started: the talk is the TALK event for [constant LightTax.GUS]
##   (the quest starts);
## - the shelf line once Baker's Row is lit ("The real thing's on the
##   shelf"): when the talk ends his shop opens for that player.

## Beside the stall's counter (stall-local).
const OFFSET: Vector2 = Vector2(60, 6)


func _ready() -> void:
	if npc_id == &"":
		npc_id = LightTax.GUS
	if speaker_name == "":
		speaker_name = "Gus"
	if dialogue_file == "":
		dialogue_file = LightTax.DIALOGUE
	start_title = "gus"
	position = OFFSET
	prompt_radius = 48.0
	body_color = Color(0.55, 0.4, 0.3)
	super._ready()
	remove_from_group(&"poi")
	talked.connect(_on_talked)
	_sync()


## True while Gus has words.
func is_present() -> bool:
	var gs: Node = _game_state()
	return gs != null and LightTax.gus_has_word(gs.get(&"quests") as QuestRules)


func _process(delta: float) -> void:
	_sync()
	super._process(delta)


func _sync() -> void:
	var on: bool = is_present() or is_talking()
	if on != visible:
		visible = on
	if on and not is_in_group(&"interactables"):
		add_to_group(&"interactables")
	elif not on and is_in_group(&"interactables"):
		remove_from_group(&"interactables")


func _on_talked(_id: StringName, player: Player) -> void:
	var gs: Node = _game_state()
	if gs == null or player == null:
		return
	if LightTax.stage_runs(gs.get(&"data") as SaveData, LightTax.SHELF_STAGE) \
			and get_parent() is GunsmithStall:
		(get_parent() as GunsmithStall).interact(player)


func _game_state() -> Node:
	var stall: GunsmithStall = get_parent() as GunsmithStall
	if stall != null:
		return stall.call(&"_game_state")
	return super._game_state()
