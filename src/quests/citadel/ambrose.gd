class_name Ambrose
extends Talkable
## Ambrose Tuttle (*Just One Small Favour*, Part 1; Slice 4 plan section
## 4.8 quest 11): a very polite gentleman in a full tailcoat and a nightcap,
## a handless grandfather clock on his back "in case I need to know the
## time". He stands in the Baker's Row market by day (a [PhaseOnly] child
## in the scene) until Part 1 is done.
##
## Talking to him is the TALK event for [constant SmallFavour.AMBROSE]. While
## the pebbles stage runs and a pebble is held that he has not seen, the
## talk shows it (title [code]ambrose_show[/code]): when it ends the pebble
## is shown through [method SmallFavour.show] **before** the TALK event, so
## the fourth show (accepted) and the keepsake are one conversation. Then
## he walks off east (to wait for the Briar) and is gone; a scene loaded
## with Part 1 done has no Ambrose.

const SHOW_TITLE: String = "ambrose_show"
const LEAVE_SPEED: float = 90.0
const LEAVE_DISTANCE: float = 260.0

## The pebble this conversation shows (-1: none).
var showing: int = -1
## The last show's result (tests).
var last_result: PebbleShow.Result = PebbleShow.Result.NONE
## The last stamp shown (tests read its text).
var last_stamp: WorldStamp = null
## True while he walks off after Part 1.
var leaving: bool = false
var _left: float = 0.0


func _ready() -> void:
	if npc_id == &"":
		npc_id = SmallFavour.AMBROSE
	if speaker_name == "":
		speaker_name = "Ambrose"
	if dialogue_file == "":
		dialogue_file = SmallFavour.DIALOGUE
	start_title = "ambrose"
	draw_body = false
	quest_mark_height = 80.0  # over his clock
	super._ready()
	if SmallFavour.is_done(_data()):
		queue_free()
		return
	queue_redraw()


func title_for(ctx: DialogueContext) -> String:
	if SmallFavour.next_pebble(_data()) >= 0:
		return SHOW_TITLE
	return super.title_for(ctx)


func interact(player: Player) -> DialogueBox:
	if leaving:
		return null
	var next: int = SmallFavour.next_pebble(_data())
	var b: DialogueBox = super.interact(player)
	showing = next if b != null else -1
	return b


func _on_finished(player: Player) -> void:
	if showing >= 0:
		var gs: Node = _game_state()
		if gs != null:
			last_result = SmallFavour.show(gs.get(&"quests") as QuestRules, showing)
			_stamp_result(last_result)
		showing = -1
	super._on_finished(player)


func _process(delta: float) -> void:
	super._process(delta)
	step(delta)


## Starts his walk off once Part 1 is done, and advances it.
func step(delta: float) -> void:
	if not leaving and SmallFavour.is_done(_data()) and not is_talking():
		leaving = true
		remove_from_group(&"interactables")
		remove_from_group(&"poi")
	if leaving:
		var d: float = LEAVE_SPEED * delta
		position.x += d
		_left += d
		queue_redraw()
		if _left >= LEAVE_DISTANCE:
			queue_free()


func _stamp_result(r: PebbleShow.Result) -> void:
	var text: String = ""
	var color: Color = WorldStamp.COLOR_RED
	match r:
		PebbleShow.Result.REFUSED:
			text = "FAR TOO AMBITIOUS"
		PebbleShow.Result.ACCEPTED:
			text = "PERFECT."
			color = WorldStamp.COLOR_GREEN
		_:
			return
	var region: Region = Region.of(self)
	if region == null:
		return
	last_stamp = WorldStamp.create(text, global_position + Vector2(0, -78), 1.6, color)
	region.add_child(last_stamp)


func _data() -> SaveData:
	var gs: Node = _game_state()
	return gs.get(&"data") as SaveData if gs != null else null


func _draw() -> void:
	var coat := Color(0.16, 0.16, 0.22)
	var skin := Color(0.92, 0.8, 0.7)
	var wood := Color(0.5, 0.32, 0.18)
	# Placeholder: a thin gentleman in a tailcoat and a nightcap, a tall
	# grandfather clock (no hands) on his back.
	draw_colored_polygon(_ellipse(Vector2(0, 2), Vector2(14, 5)), Color(0, 0, 0, 0.3))
	draw_rect(Rect2(-4, -62, 22, 60), wood)
	draw_circle(Vector2(7, -50), 8.0, Color(0.95, 0.92, 0.82))
	draw_rect(Rect2(-8, -30, 16, 30), coat)
	draw_circle(Vector2(0, -38), 8.0, skin)
	draw_colored_polygon(PackedVector2Array([Vector2(-8, -42), Vector2(8, -42),
		Vector2(14, -56)]), Color(0.9, 0.9, 0.95))
	draw_circle(Vector2(14, -56), 2.5, Color(0.9, 0.9, 0.95))
