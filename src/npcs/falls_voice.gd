class_name FallsVoice
extends Talkable
## The voice behind the great falls: the Vampire in her water gaol, before
## anyone has seen her (Vampire Rescue Quest doc 4.1, 4.4 and 4.6). A
## [Talkable] at the foot of the falls, speaking as "Voice".
##
## - **The call (stage 1):** the first time a player comes within
##   [constant VOICE_RADIUS] of her, she calls out in a speech bubble ("Has my
##   tailor sent you?") and the quest starts at its first stage, so the
##   Errands page shows it. Once only: after that the quest has started.
## - **The hum (after stage 4):** once she has been told it has been two
##   hundred years, a player who stays near the falls for
##   [constant HUM_DELAY] s hears her hum a slow tune (Squeak's lullaby). The
##   Miller's visit (4.5) makes her hum too ([method hum]).
## - **The reveal (stage 6):** when the falls finish drying she looks up into
##   the daylight: "...Is it Tuesday?"
##
## She can be talked to until the cell is opened (stage 7); then she is gone
## from behind the falls. The painted water hides her completely; once it
## is dry she stands at her tiny table (the plain shapes still show a silhouette).

const NPC_ID: StringName = &"vampire_falls"
const QUEST: StringName = &"quest_vampire_rescue"
const DIALOGUE: String = "res://dialogue/vampire_rescue.dialogue"
## How close a player must come for the first call, in px.
const VOICE_RADIUS: float = 300.0
## How long a player must stay near after stage 4 to hear the hum, in s.
const HUM_DELAY: float = 8.0
## The quest's stage index after which she hums (stage 5, "Tell the Miller").
const HUM_STAGE: int = 4
## The last stage index at which she is behind the falls (stage 7, the cell).
const LAST_STAGE: int = 6
const CALL_LINE: String = "You there! Yes, you. Has my tailor sent you?"
const HUM_LINE: String = "Hm-hm, hm-hmm... hm-hm-hmmm..."
const TUESDAY_LINE: String = "...Is it Tuesday?"
const LINE_TIME: float = 4.0
const SHADE := Color(0.02, 0.02, 0.04, 0.85)
## How far in front of the water the Guide stops, in px.
const GUIDE_GAP: float = 24.0

## The [FallsCurtain] she sits behind.
@export var falls_path: NodePath = NodePath("")

var bubble: SpeechBubble
var falls: FallsCurtain
## True once she has called out this session (also without a game).
var called: bool = false
## True once she has hummed this session.
var hummed: bool = false
var _near_time: float = 0.0
## She, painted, behind the bars; the shapes below where there is no art.
var body: ActorSprite
## Her things' pictures: a drawing does not keep its texture alive by itself.
var _things: Dictionary[String, Texture2D] = {}


func is_person() -> bool:
	return false


func _ready() -> void:
	if npc_id == &"":
		npc_id = NPC_ID
	if speaker_name == "":
		speaker_name = "Voice"
	if dialogue_file == "":
		dialogue_file = DIALOGUE
	start_title = "falls"
	draw_body = false
	super._ready()
	add_to_group(&"falls_voices")
	bubble = SpeechBubble.new()
	add_child(bubble)
	bubble.position = Vector2(0, -150)
	if not falls_path.is_empty():
		falls = get_node_or_null(falls_path) as FallsCurtain
	if falls != null:
		falls.dried.connect(_on_dried)
		_make_body.call_deferred()


## The quest's current stage index (-1 before it starts; the stage count once
## done).
func stage() -> int:
	var data: SaveData = _data()
	return QuestState.new(data.quests).stage(QUEST) if data != null else -1


func quest_done() -> bool:
	var data: SaveData = _data()
	return data != null and QuestState.new(data.quests).is_done(QUEST)


## True while she sits behind the falls (until the cell is opened).
func is_present() -> bool:
	return not quest_done() and stage() <= LAST_STAGE


## Where the Guide leads to for her: the bank in front of the falls, as she
## herself sits behind the water.
func guide_point() -> Vector2:
	if falls == null:
		return global_position
	return falls.global_position + Vector2(0, falls.size.y / 2.0 + GUIDE_GAP)


## Calls out to whoever came near: the bubble, and the quest starts (once).
func call_out() -> void:
	called = true
	bubble.say(CALL_LINE, LINE_TIME)
	var gs: Node = _game_state()
	if gs != null and stage() < 0 and not quest_done():
		gs.call(&"advance_quest", QUEST)


## Hums the tune once (4.4 when you stay; 4.5 when the Miller comes down).
func hum() -> void:
	hummed = true
	bubble.say(HUM_LINE, LINE_TIME + 1.0)


## One tick (every physics tick; tests call it).
func tick(delta: float) -> void:
	_show_body()
	if not is_present():
		return
	var near: bool = _player_within(VOICE_RADIUS)
	if near and not called and stage() < 0:
		call_out()
	if stage() == HUM_STAGE and not hummed and near:
		_near_time += delta
		if _near_time >= HUM_DELAY:
			hum()
	else:
		_near_time = 0.0
	queue_redraw()


func interact(player: Player) -> DialogueBox:
	if not is_present():
		return null
	return super.interact(player)


func update_prompt() -> void:
	if not is_present():
		_prompt.visible = false
		return
	super.update_prompt()


func _physics_process(delta: float) -> void:
	tick(delta)


func _on_dried() -> void:
	if is_present():
		bubble.say(TUESDAY_LINE, LINE_TIME)
		queue_redraw()


func _player_within(radius: float) -> bool:
	if not is_inside_tree():
		return false
	for node: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Node2D = node as Node2D
		if p != null and p.global_position.distance_to(global_position) <= radius:
			return true
	return false


func _data() -> SaveData:
	var gs: Node = _game_state()
	return gs.get(&"data") as SaveData if gs != null else null


## True while her picture stands behind the painted bars.
func is_painted() -> bool:
	return body != null and falls.art.is_painted() and body.is_shown()


func _make_body() -> void:
	if falls == null or falls.art == null or falls.art.figure == null:
		return
	body = ActorSprite.new()
	body.name = "Vampire"
	falls.art.figure.add_child(body)
	body.set_art(&"vampire")
	falls.art.figure.draw.connect(_draw_tea)


func _show_body() -> void:
	if body == null:
		return
	# A dark shape through the water, herself once it is dry.
	body.self_modulate = Color.WHITE if falls.is_dry() else SHADE
	falls.art.figure.queue_redraw()
	falls.art.set_occupant(body if is_present() else null)


## Her tiny round table, her chair and the candle, on the figure's node: around
## her, once it is dry.
func _draw_tea() -> void:
	if not is_painted() or not falls.is_dry():
		return
	var to: Node2D = falls.art.figure
	_put(to, "chair", Vector2(-40, 0))
	if not _put(to, "table", Vector2(38, 0)):
		_draw_table(to)
	var glow: float = 0.9 + 0.1 * sin(Time.get_ticks_msec() / 130.0)
	for i: int in 5:
		to.draw_circle(Vector2(52, -57), (8.0 + 9.0 * i) * glow, Color(1.0, 0.68, 0.3, 0.055))
	_put(to, "candle", Vector2(52, -35))
	_put(to, "cup", Vector2(43, -29))


func _draw_table(to: Node2D) -> void:
	var edge := Color(0.13, 0.09, 0.07)
	var wood := Color(0.42, 0.27, 0.17)
	to.draw_line(Vector2(38, -30), Vector2(38, -2), edge, 7.0)
	to.draw_line(Vector2(38, -30), Vector2(38, -3), wood.darkened(0.3), 4.0)
	to.draw_set_transform(Vector2(38, -31), 0.0, Vector2(1.0, 0.42))
	to.draw_circle(Vector2(0, 4), 17.0, edge)
	to.draw_circle(Vector2.ZERO, 17.0, edge)
	to.draw_circle(Vector2.ZERO, 15.0, wood)
	to.draw_set_transform(Vector2.ZERO)


## Draws one of her things; false when its picture is not there.
func _put(to: Node2D, part: String, foot: Vector2) -> bool:
	if not _things.has(part):
		var path: String = FallsArt.TILES % part
		_things[part] = load(path) as Texture2D if ResourceLoader.exists(path, "Texture2D") else null
	var tex: Texture2D = _things[part]
	if tex == null:
		return false
	var size: Vector2 = tex.get_size() / FallsArt.DETAIL
	to.draw_texture_rect(tex, Rect2(foot - Vector2(size.x / 2.0, size.y), size), false)
	return true


func _draw() -> void:
	if not is_present() or is_painted():
		return
	var dry: bool = falls != null and falls.is_dry()
	if not dry:
		# A silhouette through the water: an elegant shape, a raised teacup.
		var shade := Color(0.12, 0.1, 0.16, 0.55)
		draw_circle(Vector2(0, -92), 9.0, shade)
		draw_colored_polygon(PackedVector2Array([Vector2(-12, -82), Vector2(12, -82),
			Vector2(16, -50), Vector2(-16, -50)]), shade)
		draw_rect(Rect2(14, -84, 8, 6), shade)
		return
	# Dry: the lady at her tiny round table, teacup in hand.
	draw_circle(Vector2(22, -60), 14.0, Color(0.45, 0.32, 0.2))
	draw_rect(Rect2(19, -60, 6, 22), Color(0.35, 0.24, 0.15))
	draw_colored_polygon(PackedVector2Array([Vector2(-14, -82), Vector2(10, -82),
		Vector2(14, -48), Vector2(-18, -48)]), Color(0.5, 0.15, 0.35))
	draw_circle(Vector2(-2, -92), 9.0, Color(0.9, 0.88, 0.85))
	draw_rect(Rect2(18, -80, 8, 6), Color(0.95, 0.95, 0.95))
