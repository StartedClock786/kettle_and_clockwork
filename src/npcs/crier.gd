class_name Crier
extends Talkable
## Crier Pettibone (Slice 4 plan sections 4.1 and 4.4). He is in the city
## once the Tax Collector is beaten ([method ResidentRules.crier_shown]) and
## walks the Grand Stair between the Garrison and Gilded landings, to and
## fro, pausing at each end (on the stair, never a patrol: citizens' rules,
## nothing can hurt him). Whenever the phase changes he calls it ("DAY!" /
## "NIGHT!") in a bubble that any player within [method call_radius] sees.
##
## After *Overtime* ([method ResidentRules.crier_asleep]) he sits on his
## bench at the Bureau Terrace landing and sleeps, and the Tally's bells call
## the phase instead: a "BONG" stamp over [member tally_path] on every
## change. Before the boss he is not there at all (hidden, nothing to talk
## to). Time is injected through [method step].
##
## *Overtime*'s giver (Slice 4 chunk 15): while that quest can start or
## runs, a talk with him runs its lines ([method override_talk]); otherwise
## he croaks the hours (his own dialogue: before the Engineer, the "not
## now"), or snores once it is done.

const NPC_ID: StringName = &"pettibone"
const DIALOGUE: String = "res://dialogue/pettibone.dialogue"
const BONG: String = "BONG"
const CALL_TIME: float = 2.5
const SNORE: String = "Zzz..."

## The two ends of his walk (global), Garrison landing and Gilded landing.
@export var walk_from: Vector2 = Vector2(5700, 4700)
@export var walk_to: Vector2 = Vector2(5700, 2500)
## His bench at the Bureau Terrace landing (global).
@export var bench: Vector2 = Vector2(5560, 3700)
@export var walk_speed: float = 45.0
@export var end_pause: float = 3.0
## The Great Tally the bells ring over.
@export var tally_path: NodePath = ^""

var bubble: SpeechBubble
## True while he is in the city (after the boss). Starts true, as a
## Talkable starts shown; the first [method refresh] hides him before the boss.
var shown: bool = true
## True while he sleeps on his bench (after *Overtime*).
var asleep: bool = false
## Calls made on this scene load (tests).
var calls: int = 0
## BONGs rung on this scene load (tests).
var bongs: int = 0
## The last call or BONG stamp's text (tests).
var last_call: String = ""
var auto_step: bool = true

var _heading_up: bool = true
var _pause: float = 0.0


func _ready() -> void:
	if npc_id == &"":
		npc_id = NPC_ID
	if speaker_name == "":
		speaker_name = "Pettibone"
	if dialogue_file == "":
		dialogue_file = DIALOGUE
	draw_body = false
	talk_override = self
	super._ready()
	add_to_group(&"criers")
	bubble = SpeechBubble.new()
	add_child(bubble)
	bubble.position = Vector2(0, -46)
	var gs: Node = _game_state()
	if gs != null and gs.has_signal(&"phase_changed"):
		gs.phase_changed.connect(on_phase_changed)
	refresh()
	if shown and not asleep:
		global_position = walk_from


## Shows or hides him for the boss and *Overtime* flags (every tick).
func refresh() -> void:
	var data: SaveData = _data()
	var now_shown: bool = ResidentRules.crier_shown(data)
	var now_asleep: bool = ResidentRules.crier_asleep(data)
	if now_shown != shown:
		shown = now_shown
		visible = shown
		monitorable = shown
		if shown:
			add_to_group(&"interactables")
			add_to_group(&"poi")
		else:
			remove_from_group(&"interactables")
			remove_from_group(&"poi")
	if now_asleep and not asleep:
		global_position = bench
	asleep = now_asleep
	queue_redraw()


## One tick: walks the stair (not while talking or asleep).
func step(delta: float) -> void:
	refresh()
	if not shown or asleep or is_talking():
		return
	if _pause > 0.0:
		_pause = maxf(_pause - delta, 0.0)
		return
	var target: Vector2 = walk_to if _heading_up else walk_from
	global_position = global_position.move_toward(target, walk_speed * delta)
	if global_position.is_equal_approx(target):
		_heading_up = not _heading_up
		_pause = end_pause


func _physics_process(delta: float) -> void:
	if auto_step:
		step(delta)


## The phase changed: he calls it, or (after *Overtime*) the bells ring.
func on_phase_changed(phase: StringName) -> void:
	match ResidentRules.phase_caller(_data()):
		ResidentRules.Caller.CRIER:
			if _player_within(call_radius()):
				calls += 1
				last_call = ResidentRules.call_text(phase)
				bubble.say(last_call, CALL_TIME)
		ResidentRules.Caller.BELLS:
			bongs += 1
			last_call = BONG
			var tally: Node2D = get_node_or_null(tally_path) as Node2D
			var at: Vector2 = tally.global_position + Vector2(0, -80) if tally != null \
					else global_position + Vector2(0, -80)
			var s: WorldStamp = WorldStamp.create(BONG, at, 1.6, WorldStamp.COLOR_GREEN)
			add_sibling(s)


## [member Talkable.talk_override]: *Overtime*'s lines while the quest can
## start or runs ([method Overtime.pettibone_runs_quest]), else his own.
func override_talk(ctx: DialogueContext) -> Array:
	var data: SaveData = ctx.data if ctx != null else null
	var can_start: bool = ctx != null and ctx.can_start(String(Overtime.QUEST))
	if Overtime.pettibone_runs_quest(data, can_start):
		return [Overtime.DIALOGUE, "pettibone"]
	return []


## Players within this see his call (px): [member DayNightTuning.crier_call_radius].
func call_radius() -> float:
	return Tuning.day_night.crier_call_radius


func _player_within(radius: float) -> bool:
	var region: Region = Region.of(self)
	if region == null:
		return false
	for p: Player in region.players():
		if p.global_position.distance_to(global_position) <= radius:
			return true
	return false


func _data() -> SaveData:
	var gs: Node = _game_state()
	return gs.get(&"data") as SaveData if gs != null else null


func _draw() -> void:
	if not shown:
		return
	if asleep:
		draw_rect(Rect2(-30, -4, 60, 10), Color(0.45, 0.32, 0.2))
		draw_circle(Vector2(0, -14), 10.0, Color(0.55, 0.2, 0.2))
		draw_string(ThemeDB.fallback_font, Vector2(8, -30), SNORE,
			HORIZONTAL_ALIGNMENT_LEFT, 60, 11, Color(1, 1, 1))
		return
	# Placeholder: a crier in a red coat with a tricorn and a bell.
	draw_colored_polygon(_ellipse(Vector2(0, 2), Vector2(12, 5)), Color(0, 0, 0, 0.3))
	draw_circle(Vector2(0, -10), 10.0, Color(0.7, 0.15, 0.15))
	draw_colored_polygon(PackedVector2Array([Vector2(-12, -22), Vector2(12, -22),
		Vector2(0, -32)]), Color(0.15, 0.12, 0.1))
	draw_circle(Vector2(14, -6), 4.0, Color(0.8, 0.65, 0.2))
