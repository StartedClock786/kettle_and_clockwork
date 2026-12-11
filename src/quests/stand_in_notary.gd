class_name StandInNotary
extends Talkable
## A stand-in notary (Slice 3 plan section 4.10), **Slice 3 only**: one of
## three placeholder NPCs, each in a different district at the spot the area
## doc keeps for a future stamp-giving side quest. One short dialogue, then a
## stamp on the Appointment Slip.
##
## The stamp is not his to give (section 3 rule 2): talking to him is a TALK
## event for his [member npc_id], and the quest [code]quest_notary_<spot>[/code]
## pays [member stamp_source]'s stamp through QuestRules and StampBook (so
## never a fourth, never twice from him).
##
## Tagged [constant TAG] (a group, also written in the scene) so a search test
## lists every one; Slice 4 removes them with their dialogue and quests.

const TAG: StringName = &"temporary_stand_in"
## His lines, one title per notary.
const DIALOGUE: String = "res://dialogue/stand_in_notaries.dialogue"

## The stamp source his quest stamps (also his npc id unless one is set).
@export var stamp_source: StringName = &""


func _enter_tree() -> void:
	add_to_group(TAG)


func _ready() -> void:
	if npc_id == &"":
		npc_id = stamp_source
	if dialogue_file == "":
		dialogue_file = DIALOGUE
	draw_body = false
	super._ready()
	add_to_group(&"notaries")
	queue_redraw()


func _draw() -> void:
	# Placeholder: a grey figure in a black cap holding a big red stamp, and
	# "(stand-in)" over his head so nobody mistakes him for content.
	draw_colored_polygon(_ellipse(Vector2(0, 2), Vector2(12, 5)), Color(0, 0, 0, 0.3))
	draw_circle(Vector2(0, -10), 10.0, Color(0.6, 0.6, 0.62))
	draw_rect(Rect2(-8, -26, 16, 6), Color(0.1, 0.1, 0.12))
	draw_rect(Rect2(10, -16, 10, 8), Color(0.75, 0.15, 0.12))
	draw_line(Vector2(15, -16), Vector2(15, -24), Color(0.35, 0.22, 0.1), 3.0)
	draw_string(ThemeDB.fallback_font, Vector2(-40, -52), "(stand-in)",
		HORIZONTAL_ALIGNMENT_CENTER, 80, 10, Color(0.9, 0.9, 0.9, 0.8))
