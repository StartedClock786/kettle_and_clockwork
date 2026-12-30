class_name AgnesDoor
extends Talkable
## Agnes's door at camp (Slice 4.5 plan chunk 6): Interact knocks. The active
## hero has a line for it, and when the talk has run to its end her shop opens
## ([CampShop]). The talk itself gives and takes nothing.

const KNOCK: String = "Knock"
## The door in its frame (placeholders), a little higher than she is.
const FRAME := Rect2(-25, -100, 50, 102)
const LEAF := Rect2(-19, -93, 38, 95)


func is_person() -> bool:
	return false


func _ready() -> void:
	npc_id = &"agnes_door"
	speaker_name = "Agnes"
	dialogue_file = StructurallyUnsound.DIALOGUE
	start_title = "agnes_door"
	draw_body = false
	super._ready()


func prompt_text() -> String:
	return KNOCK


## Also the player who has her shop open.
func partner() -> Player:
	var talks_to: Player = super.partner()
	if talks_to != null or not is_inside_tree():
		return talks_to
	for node: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = node as Player
		if p != null and p.modal is CampShop:
			return p
	return null


func open_shop(player: Player) -> CampShop:
	var gs: Node = _game_state()
	return CampShop.open_for(player, gs) if gs != null else null


func _on_finished(player: Player) -> void:
	var to_the_end: bool = box != null and box.ran_out
	super._on_finished(player)
	if to_the_end and is_instance_valid(player) and player.is_inside_tree():
		open_shop(player)


func _draw() -> void:
	# Placeholder: one door in its frame, perfectly straight.
	draw_rect(FRAME, Color(0.4, 0.28, 0.16))
	draw_rect(LEAF, Color(0.62, 0.34, 0.2))
	draw_circle(Vector2(12, -44), 2.5, Color(0.85, 0.7, 0.3))
