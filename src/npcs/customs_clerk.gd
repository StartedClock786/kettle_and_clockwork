class_name CustomsClerk
extends Talkable
## The Customs Clerk in the Half-Sunk Customs House on the Wharf (Vampire
## Rescue Quest doc 4.3 and section 6): up to his waist in water behind a desk
## that is also under water, keeper of the old water-rights ledger. His page
## on the Baker's Row mill contract tells the player whose debt the Miller's
## family has been paying (stage 3). When the falls stop, Form 9 (Irregular
## Water Level) makes him ring the alarm bell ([code]gaol_alarm_raised[/code],
## set by the quest's stage 6 data; [VampireRescue] shows the bell outdoors).

const NPC_ID: StringName = &"customs_clerk"
const DIALOGUE: String = "res://dialogue/vampire_rescue.dialogue"


func _ready() -> void:
	if npc_id == &"":
		npc_id = NPC_ID
	if speaker_name == "":
		speaker_name = "Customs Clerk"
	if dialogue_file == "":
		dialogue_file = DIALOGUE
	start_title = "customs_clerk"
	draw_body = false
	super._ready()
	add_to_group(&"customs_clerks")


func _draw() -> void:
	# Placeholder: a clerk in an eyeshade, waist-deep, behind a sunk desk.
	draw_circle(Vector2(0, -16), 10.0, Color(0.55, 0.5, 0.42))
	draw_rect(Rect2(-10, -30, 20, 4), Color(0.2, 0.5, 0.3))
	draw_rect(Rect2(-26, -8, 52, 14), Color(0.42, 0.3, 0.18))
	draw_rect(Rect2(-40, -4, 80, 16), Color(0.35, 0.55, 0.85, 0.75))
