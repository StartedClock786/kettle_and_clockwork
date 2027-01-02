class_name BridgeKeeper
extends Talkable
## The Bridge-Keeper (Slice 3 plan section 4.12): stands by a raised
## [Drawbridge] with a foreclosure notice nailed to it. Before the Seal he
## talks about his foreclosed bridge; holding the Foreclosure Seal, a talk
## with him ends with the bridge coming down.
##
## He gives and takes nothing himself (section 3 rule 2): the talk is a TALK
## event for [member npc_id], and the quest [constant QUEST] takes the Seal
## and sets the bridge's flag; the [Drawbridge] follows the flag. Each
## region's Seal goes to a different person whose foreclosure it voids (the
## DK64-style rule); the Citadel's goes to him.

const NPC_ID: StringName = &"bridge_keeper"
const QUEST: StringName = &"quest_bridge_seal"
const ART: StringName = &"bridge_keeper"
const DIALOGUE: String = "res://dialogue/bridge_keeper.dialogue"


func _ready() -> void:
	if npc_id == &"":
		npc_id = NPC_ID
	if speaker_name == "":
		speaker_name = "Bridge-Keeper"
	if dialogue_file == "":
		dialogue_file = DIALOGUE
	draw_body = false
	art_id = ART
	super._ready()
	add_to_group(&"bridge_keepers")
	queue_redraw()


func _draw() -> void:
	if draw_picture_shadow():
		return
	# Placeholder: a stout figure in an oilskin hat with a big iron key.
	draw_colored_polygon(_ellipse(Vector2(0, 2), Vector2(13, 5)), Color(0, 0, 0, 0.3))
	draw_circle(Vector2(0, -10), 11.0, Color(0.35, 0.45, 0.4))
	draw_rect(Rect2(-12, -26, 24, 5), Color(0.8, 0.65, 0.15))
	draw_rect(Rect2(-6, -31, 12, 6), Color(0.8, 0.65, 0.15))
	draw_line(Vector2(12, -14), Vector2(22, -24), Color(0.3, 0.3, 0.32), 3.0)
	draw_circle(Vector2(23, -26), 3.5, Color(0.3, 0.3, 0.32))
