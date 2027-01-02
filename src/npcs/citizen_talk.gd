class_name CitizenTalk
extends Talkable
## The talk with a [Citizen]: the usual prompt and dialogue box, on an area the
## citizen carries along. It draws nothing itself. The lines are in
## [constant DIALOGUE], one title per citizen id, with another line for each
## hero. A talk gives and takes nothing, but for the glint a player carries for the
## mud kid ([MudKid]): he gets it as the talk begins.
##
## Behind the eel lady's market stall he sells: her shop's eels, when his own talk
## has run to its end, as with a [ShopKeeper].
##
## Interact picks a citizen only when nothing else is in reach
## ([method Player.try_interact]), so a passer-by never gets between a player
## and a quest.

const DIALOGUE: String = "res://dialogue/citadel/citizens.dialogue"
## Reaches a player's sensor (24 px) as far out as the prompt shows (56 px):
## with somebody who walks, a prompt that does nothing yet is a nuisance.
const REACH: float = 32.0
## Its title beside the eel lady's door ends in this.
const VISIT: String = "_visit"
## The mud kid's title when he is given a glint ends in this; and what the prompt
## says then.
const GLINT: String = "_glint"
const GIVE_PROMPT: String = "Give"

var citizen: Citizen


static func create(p_citizen: Citizen) -> CitizenTalk:
	var talk := CitizenTalk.new()
	talk.name = "Talk"
	talk.citizen = p_citizen
	talk.npc_id = p_citizen.citizen_id
	talk.speaker_name = p_citizen.speaker_name
	talk.start_title = String(p_citizen.citizen_id)
	talk.dialogue_file = DIALOGUE
	talk.draw_body = false
	return talk


## The citizen is solid itself.
func is_person() -> bool:
	return false


## A player carries a glint for this one.
func gets_glint() -> bool:
	if citizen.citizen_id != MudlarkBoat.BROTHER:
		return false
	var gs: Node = _game_state()
	return gs != null and (gs.get(&"data") as SaveData).mud_kid.glint == MudKid.Glint.CARRIED


func prompt_text() -> String:
	return GIVE_PROMPT if gets_glint() else super.prompt_text()


func title_for(ctx: DialogueContext) -> String:
	if gets_glint():
		return start_title + GLINT
	if citizen.visit_line != "" and citizen.is_visiting():
		return start_title + VISIT
	return super.title_for(ctx)


## The mud kid behind the counter, on Baker's Row.
func sells() -> bool:
	return citizen.place() == MudKid.STALL and citizen.is_visiting()


## Opens the stall's shop on [param player]; null where there is none.
func open_shop(player: Player) -> BrassShop:
	var gs: Node = _game_state()
	if gs == null or not sells():
		return null
	return BrassShop.open_for(player, BrassGoods.STALL_NAME, BrassGoods.STALL_GOODS, WorldMap.CITADEL, gs)


func _on_finished(player: Player) -> void:
	var to_the_end: bool = box != null and box.ran_out
	super._on_finished(player)
	if to_the_end and is_instance_valid(player) and player.is_inside_tree():
		open_shop(player)


func _ready() -> void:
	super._ready()
	((get_node(^"CollisionShape2D") as CollisionShape2D).shape as CircleShape2D).radius = REACH
	remove_from_group(&"poi")


func mark_height(today: float, gap: float) -> float:
	return ArtCatalog.mark_height(citizen.art(), today, gap)


## The citizen's art changed: the prompt and the "…" go over its head again.
func place_marks() -> void:
	_place_marks()


## Whether it can be talked to now (not while it runs or is indoors).
func set_available(on: bool) -> void:
	if on == is_in_group(&"interactables"):
		return
	if on:
		add_to_group(&"interactables")
	else:
		remove_from_group(&"interactables")
		_prompt.hide()


func update_prompt() -> void:
	if is_in_group(&"interactables"):
		super.update_prompt()


func interact(player: Player) -> DialogueBox:
	if not is_in_group(&"interactables"):
		return null
	var given: bool = gets_glint()
	var opened: DialogueBox = super.interact(player)
	if given and opened != null:
		_game_state().call(&"give_glint")
	return opened
