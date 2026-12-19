class_name GalaGuest
extends Talkable
## A guest at the Pompington Gala in the manor's ballroom (Slice 4 plan
## section 4.8 quest 9; Side Quests doc, Side Quest 8, stage 3): Lord
## Pompington the Fourth, Mortimer's great-grandson, or the Duchess
## Velveteen. Both speak in the reunion (Mortimer's talk) and have a few
## lines of their own that follow the quest. Nothing here is a quest event
## any stage waits for.

enum Kind { LORD, DUCHESS }

const IDS: Array[StringName] = [SkeletonCloset.LORD, SkeletonCloset.DUCHESS]
const SPEAKERS: Array[String] = ["Lord Pompington", "Duchess Velveteen"]
const TITLES: Array[String] = ["lord_pompington", "duchess"]

@export var kind: Kind = Kind.LORD


func _ready() -> void:
	if npc_id == &"":
		npc_id = IDS[kind]
	if speaker_name == "":
		speaker_name = SPEAKERS[kind]
	if dialogue_file == "":
		dialogue_file = SkeletonCloset.DIALOGUE
	start_title = TITLES[kind]
	draw_body = false
	super._ready()


func _draw() -> void:
	draw_colored_polygon(_ellipse(Vector2(0, 2), Vector2(11, 4)), Color(0, 0, 0, 0.3))
	if kind == Kind.LORD:
		# Placeholder: a pale young lord in a powdered wig and a sash.
		draw_rect(Rect2(-8, -28, 16, 28), Color(0.2, 0.22, 0.4))
		draw_line(Vector2(-8, -26), Vector2(8, -10), Color(0.85, 0.7, 0.2), 3.0)
		draw_circle(Vector2(0, -34), 7.0, Color(0.96, 0.92, 0.88))
		draw_circle(Vector2(0, -40), 8.0, Color(0.97, 0.97, 0.99))
	else:
		# Placeholder: a duchess in a vast gown and a feathered hat.
		draw_colored_polygon(PackedVector2Array([Vector2(-16, 0), Vector2(16, 0),
			Vector2(6, -24), Vector2(-6, -24)]), Color(0.55, 0.25, 0.5))
		draw_circle(Vector2(0, -30), 7.0, Color(0.95, 0.88, 0.82))
		draw_rect(Rect2(-10, -40, 20, 4), Color(0.3, 0.1, 0.3))
		draw_line(Vector2(6, -40), Vector2(16, -54), Color(0.95, 0.95, 0.9), 2.0)
