class_name AgnesDoor
extends Talkable
## Agnes's door at camp (Slice 4.5 plan chunk 6): Interact knocks. The active
## hero has a line for it, and when the talk has run to its end her shop opens
## ([CampShop]). The talk itself gives and takes nothing.

const KNOCK: String = "Knock"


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
	draw_rect(Rect2(-17, -54, 34, 56), Color(0.4, 0.28, 0.16))
	draw_rect(Rect2(-13, -50, 26, 52), Color(0.62, 0.34, 0.2))
	draw_circle(Vector2(8, -24), 2.0, Color(0.85, 0.7, 0.3))
