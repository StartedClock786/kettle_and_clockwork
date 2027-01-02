class_name Miller
extends Talkable
## The Miller at his wheel on Baker's Row (Vampire Rescue Quest doc 4.2,
## 4.5 and 4.6; area doc section 6). Fourth generation at the wheel. A
## [Talkable] outdoors, so the errand needs no interior.
##
## **The walk (4.5 to 4.6):** once he has been told whose debt his family
## has been paying (stage 5 done, stage 6 "Watch the falls" current) he
## leaves the wheel and walks down the Mill-race Steps to the foot of the
## falls ([member walk_path], home first), where the man behind the water
## hums ([method FallsVoice.hum]). He stands a while, says "...Granddad
## wasn't daft.", walks back up and pulls the brake: [code]mill_wheel_stopped[/code]
## (a FLAG event through GameState, so the quest's stage 6 completes and
## raises the alarm). A scene loaded at that stage walks him again, so a
## quit halfway never leaves the quest stuck. Nobody can talk to him while he
## walks; the player is free to follow.

const NPC_ID: StringName = &"miller"
const QUEST: StringName = &"quest_vampire_rescue"
const ART: StringName = &"miller"
const DIALOGUE: String = "res://dialogue/vampire_rescue.dialogue"
const STOPPED_FLAG: StringName = &"mill_wheel_stopped"
## The quest stage index at which he walks (stage 6, "Watch the falls").
const WALK_STAGE: int = 5
## Walking speed, in px/s (a placeholder, not an F1 value).
const WALK_SPEED: float = 90.0
## How long he listens, then how long he stands after his line, in s.
const LISTEN_TIME: float = 3.0
const LINE_TIME: float = 3.0
## How long he looks at the brake's lever, left of him, when he pulls it, in s.
const PULL_TIME: float = 1.5
const LINE: String = "...Granddad wasn't daft."

enum Walk { NONE, DOWN, LISTEN, SPEAK, UP }

## The way down to the foot of the falls, in world px, home first.
@export var walk_path: PackedVector2Array = PackedVector2Array()
## The [FallsVoice] who hums when he arrives.
@export var falls_voice_path: NodePath = NodePath("")

var walk: Walk = Walk.NONE
var home: Vector2
var bubble: SpeechBubble
## The point of [member walk_path] he is heading for.
var _leg: int = 0
var _timer: float = 0.0
var _motion: Vector2 = Vector2.ZERO
var _pulling: float = 0.0


func _ready() -> void:
	if npc_id == &"":
		npc_id = NPC_ID
	if speaker_name == "":
		speaker_name = "Miller"
	if dialogue_file == "":
		dialogue_file = DIALOGUE
	start_title = "miller"
	draw_body = false
	art_id = ART
	super._ready()
	add_to_group(&"millers")
	add_to_group(RiverArt.WALKERS)
	home = global_position
	bubble = SpeechBubble.new()
	add_child(bubble)
	place_bubble(bubble)


func _place_marks() -> void:
	super._place_marks()
	place_bubble(bubble)


func is_walking() -> bool:
	return walk != Walk.NONE


## True when he should go down to the falls now.
func should_walk() -> bool:
	var data: SaveData = _data()
	return data != null and not data.flag(STOPPED_FLAG) \
			and QuestState.new(data.quests).stage(QUEST) == WALK_STAGE


## One tick (every physics tick; tests call it).
func tick(delta: float) -> void:
	var from: Vector2 = global_position
	_pulling = maxf(_pulling - delta, 0.0)
	_step(delta)
	_motion = (global_position - from) / delta if delta > 0.0 else Vector2.ZERO


func motion() -> Vector2:
	return _motion


## Down at the falls he looks at them; when he pulls the brake, at its lever.
## Otherwise he faces us.
func resting_look() -> Vector2:
	if walk == Walk.LISTEN or walk == Walk.SPEAK:
		var voice: FallsVoice = _voice()
		return voice.global_position - global_position if voice != null else Vector2.UP
	return Vector2.LEFT if _pulling > 0.0 else Vector2.DOWN


func _step(delta: float) -> void:
	match walk:
		Walk.NONE:
			if should_walk() and walk_path.size() >= 2:
				_leg = 1
				walk = Walk.DOWN
				_prompt.visible = false
		Walk.DOWN:
			if _move(delta, 1):
				walk = Walk.LISTEN
				_timer = LISTEN_TIME
				var voice: FallsVoice = _voice()
				if voice != null:
					voice.hum()
		Walk.LISTEN:
			_timer -= delta
			if _timer <= 0.0:
				walk = Walk.SPEAK
				_timer = LINE_TIME
				bubble.say(LINE, LINE_TIME)
		Walk.SPEAK:
			_timer -= delta
			if _timer <= 0.0:
				walk = Walk.UP
				_leg = walk_path.size() - 2
		Walk.UP:
			if _move(delta, -1):
				walk = Walk.NONE
				global_position = home
				_pull_brake()


func interact(player: Player) -> DialogueBox:
	if is_walking():
		return null
	return super.interact(player)


func update_prompt() -> void:
	if is_walking():
		_prompt.visible = false
		return
	super.update_prompt()


func _physics_process(delta: float) -> void:
	tick(delta)


## Walks toward point [member _leg] of the path; moves on in [param dir]
## when there. True when he has passed the path's last point that way.
func _move(delta: float, dir: int) -> bool:
	var left: float = WALK_SPEED * delta
	while left > 0.0:
		var target: Vector2 = walk_path[_leg]
		var to: Vector2 = target - global_position
		if to.length() > left:
			global_position += to.normalized() * left
			return false
		global_position = target
		left -= to.length()
		_leg += dir
		if _leg < 0 or _leg >= walk_path.size():
			return true
	return false


func _pull_brake() -> void:
	_pulling = PULL_TIME
	var gs: Node = _game_state()
	if gs != null:
		gs.call(&"set_flag", STOPPED_FLAG)


func _voice() -> FallsVoice:
	if not falls_voice_path.is_empty():
		return get_node_or_null(falls_voice_path) as FallsVoice
	return null


func _data() -> SaveData:
	var gs: Node = _game_state()
	return gs.get(&"data") as SaveData if gs != null else null


func _draw() -> void:
	if draw_picture_shadow():
		return
	# Placeholder: a stooped figure in a flour-white apron and a flat cap.
	draw_colored_polygon(_ellipse(Vector2(0, 2), Vector2(12, 5)), Color(0, 0, 0, 0.3))
	draw_circle(Vector2(0, -10), 11.0, Color(0.5, 0.42, 0.32))
	draw_rect(Rect2(-7, -14, 14, 14), Color(0.95, 0.94, 0.9))
	draw_rect(Rect2(-11, -27, 22, 5), Color(0.35, 0.3, 0.25))
