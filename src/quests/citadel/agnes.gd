class_name Agnes
extends Talkable
## Agnes Tenon, the carpenter, outside the Bridge-Keeper's Toll House
## (*Structurally Unsound*, Slice 4.5 plan chunk 6). She gives the quest and
## ends it (then she walks off, [AgnesLeaving]); in between she calls out from the doorstep ([method say], from
## [TollHouseSite]). Once it is done she is at camp ([AgnesResident]).

const ART: StringName = &"agnes"
const LINE_TIME: float = 3.5

var bubble: SpeechBubble
var _here: bool = false


func _ready() -> void:
	if npc_id == &"":
		npc_id = StructurallyUnsound.AGNES
	if speaker_name == "":
		speaker_name = "Agnes"
	if dialogue_file == "":
		dialogue_file = StructurallyUnsound.DIALOGUE
	start_title = "agnes"
	draw_body = false
	art_id = ART
	super._ready()
	bubble = SpeechBubble.new()
	add_child(bubble)
	place_bubble(bubble)
	_sync()


func _place_marks() -> void:
	super._place_marks()
	place_bubble(bubble)


func say(line: String) -> void:
	bubble.say(line, LINE_TIME)


func _process(delta: float) -> void:
	_sync()
	super._process(delta)


## On the Wharf until the quest is done.
func _sync() -> void:
	var gs: Node = _game_state()
	var here: bool = is_talking() \
			or gs == null or not StructurallyUnsound.is_done(gs.get(&"data") as SaveData)
	if _here and not here and body_sprite.is_shown():
		get_parent().add_child(AgnesLeaving.from(self))
	_here = here
	visible = here
	for g: StringName in [&"interactables", &"talkables", &"poi"]:
		if here and not is_in_group(g):
			add_to_group(g)
		elif not here and is_in_group(g):
			remove_from_group(g)


func _draw() -> void:
	if not draw_picture_shadow():
		draw_figure(self, Vector2.ZERO)


## Placeholder: a broad figure in a leather apron, a pencil behind each ear.
static func draw_figure(on: CanvasItem, at: Vector2) -> void:
	on.draw_colored_polygon(_ellipse(at + Vector2(0, 2), Vector2(14, 5)), Color(0, 0, 0, 0.3))
	on.draw_circle(at + Vector2(0, -11), 12.0, Color(0.55, 0.35, 0.22))
	on.draw_rect(Rect2(at + Vector2(-7, -14), Vector2(14, 14)), Color(0.4, 0.26, 0.15))
	on.draw_circle(at + Vector2(0, -26), 7.0, Color(0.85, 0.68, 0.55))
	for side: float in [-1.0, 1.0]:
		on.draw_line(at + Vector2(7 * side, -29), at + Vector2(12 * side, -34),
			Color(0.95, 0.75, 0.2), 2.0)
