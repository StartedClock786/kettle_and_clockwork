class_name Coachman
extends Talkable
## A coachman (Slice 3 plan section 4.9), a child of his [CarriageStop].
## Each region has one family of identical siblings, one per stop (the
## Citadel's septuplets Primus to Septimus Whipple): every member of a family
## shares one look ([method sprite_key]); they differ only by
## [member first_name], which is also the name they speak as.
##
## The first talk runs his greeting and, when it ends, unlocks his stop
## (saved). After that Interact opens the travel menu instead (the prompt
## reads "Travel"). His lines are built from a template with his first name
## and family, so one family needs no file per sibling; they call nothing
## (section 3 rule 2).

const TRAVEL_PROMPT: String = "Travel"
## The greeting; {first} and {family} are filled in per coachman.
const GREETING: String = """~ start
{first}: {first} {family}, coachman. Wherever you need to be, I am already there.
{first}: Your ticket is good for my stop now. Speak to me when you want a ride.
=> END
"""
## Added to the greeting once the bridge is down (the Whipple reveal).
const SEVEN_LINE: String = "{first}: Yes, there are seven of us. Mother liked a matching set.\n"
## Said in a bubble when the travel menu opens, once the bridge is down.
const SEVEN_BUBBLE: String = "{first}, one of seven. At your service."

## The family's surname. One look per family.
@export var family: String = ""
@export var first_name: String = ""


func _ready() -> void:
	if speaker_name == "":
		speaker_name = first_name
	if npc_id == &"":
		npc_id = StringName("coachman_" + first_name.to_snake_case())
	draw_body = false
	if art_id == &"":
		art_id = sprite_key()
	super._ready()
	add_to_group(&"coachmen")
	talked.connect(_on_talked)
	queue_redraw()


## The stop he drives for (his parent), or null.
func stop() -> CarriageStop:
	return get_parent() as CarriageStop


## Siblings share one sprite: this is the same for every member of a family.
## It is also their [ArtCatalog] id; a family that is not painted yet draws the
## placeholder.
func sprite_key() -> StringName:
	return StringName(family.to_snake_case())


## The family's placeholder colour (the same for every sibling).
static func family_color(p_family: String) -> Color:
	var h: int = absi(hash(p_family.to_snake_case()))
	return Color.from_hsv(float(h % 360) / 360.0, 0.35, 0.55)


## The greeting dialogue text for this coachman.
func greeting_text() -> String:
	var text: String = GREETING
	if admits_seven():
		text = text.replace("=> END", SEVEN_LINE + "=> END")
	return text.replace("{first}", first_name).replace("{family}", family)


## True once the bridge is down (Slice 4 section 4.4): from then on he admits
## there are seven of them.
func admits_seven() -> bool:
	var gs: Node = _game_state()
	return gs != null and ResidentRules.coachmen_admit_seven(gs.get(&"data") as SaveData)


## The bubble over him (made on first use).
func seven_bubble() -> SpeechBubble:
	var b: SpeechBubble = get_node_or_null(^"SpeechBubble") as SpeechBubble
	if b == null:
		b = SpeechBubble.new()
		b.name = "SpeechBubble"
		add_child(b)
		_place_marks()
	return b


func _place_marks() -> void:
	super._place_marks()
	var b: SpeechBubble = get_node_or_null(^"SpeechBubble") as SpeechBubble
	if b != null:
		b.position = Vector2(0, -mark_height(50.0, 16.0))


## Also the player who has his travel menu open.
func partner() -> Player:
	var talks_to: Player = super.partner()
	if talks_to != null or stop() == null or not is_inside_tree():
		return talks_to
	for node: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = node as Player
		if p != null and p.modal is CarriageMenu and (p.modal as CarriageMenu).stop == stop():
			return p
	return null


func prompt_text() -> String:
	var s: CarriageStop = stop()
	return TRAVEL_PROMPT if s != null and s.is_unlocked() else PROMPT


## Before his stop is unlocked: the greeting. After: the travel menu on the
## rig that pressed (returns null then).
func interact(player: Player) -> DialogueBox:
	var s: CarriageStop = stop()
	if s != null and s.is_unlocked():
		if is_talking():
			return null
		CarriageMenu.open_for(player, s)
		if admits_seven():
			seven_bubble().say(SEVEN_BUBBLE.replace("{first}", first_name), 3.0)
		return null
	if dialogue_resource == null and dialogue_file == "":
		dialogue_resource = DialogueBox.manager().create_resource_from_text(
			greeting_text()) as DialogueResource
	return super.interact(player)


func _on_talked(_npc_id: StringName, _player: Player) -> void:
	var s: CarriageStop = stop()
	if s != null:
		s.unlock()


func _draw() -> void:
	if body_sprite.is_shown():
		draw_colored_polygon(_ellipse(Vector2.ZERO, ArtCatalog.shadow(art_id)), Color(0, 0, 0, 0.3))
		return
	# Placeholder, one per family: a figure in the family colour with a tall
	# hat and a whip.
	var c: Color = family_color(family)
	draw_colored_polygon(_ellipse(Vector2(0, 2), Vector2(12, 5)), Color(0, 0, 0, 0.3))
	draw_circle(Vector2(0, -10), 10.0, c)
	draw_rect(Rect2(-7, -34, 14, 14), c.darkened(0.55))
	draw_rect(Rect2(-10, -22, 20, 3), c.darkened(0.55))
	draw_line(Vector2(10, -8), Vector2(20, -30), Color(0.3, 0.2, 0.1), 2.0)
