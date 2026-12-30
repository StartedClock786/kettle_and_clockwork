class_name MudlarkBoat
extends ArtProp
## The upturned boat the mud kid lives in with his sister Minnow (Mud Kid Plan,
## part 1). She is not seen yet: only a cough comes out of the opening while a
## hero is near. If he is standing on the doorstep, he has something to say about
## it. His sieve leans against the hull while he is without it ([CitizenDig] says
## when). For looks only: nothing here gives anything or is saved.

const GROUP: StringName = &"mudlark_boat"
const SIEVE: StringName = &"sieve"
## Where it stands, from the middle of the boat's ground line.
const SIEVE_AT := Vector2(66, 5)
## A hero this close hears her.
const HEARD: float = 260.0
## Seconds from one cough to the next, in turn, so it does not tick like a clock.
const WAITS: Array[float] = [9.0, 14.0, 6.0, 17.0]
const COUGHS: PackedStringArray = ["*cough*", "*cough, cough*"]
const COUGH_TIME: float = 1.6
## The first one comes this soon after a hero does.
const FIRST: float = 1.5
## Her brother, how far from the boat he still answers, and how long after her.
const BROTHER: StringName = &"citadel_citizen_01"
const BESIDE: float = 80.0
const ANSWER_AFTER: float = 1.7
## Draft, open to veto.
const ANSWER: String = "She's not sick. She's just loud."
## Over the opening, from the ground line.
const OPENING := Vector2(0, -58)

## His sieve is here.
var sieve_leans: bool = true:
	set(value):
		sieve_leans = value
		if sieve != null:
			sieve.visible = value
var sieve: ActorSprite = null
var bubble: SpeechBubble
var coughs: int = 0
## Seconds to the next cough, and to his answer (0: none to come).
var wait: float = FIRST
var answer_in: float = 0.0


func _ready() -> void:
	super._ready()
	add_to_group(GROUP)
	sieve = ActorSprite.new()
	sieve.name = "Sieve"
	sieve.position = SIEVE_AT
	add_child(sieve)
	sieve.set_art(SIEVE)
	sieve.visible = sieve_leans
	bubble = SpeechBubble.new()
	add_child(bubble)
	bubble.position = OPENING


func _physics_process(delta: float) -> void:
	process_tick(delta)


func process_tick(delta: float) -> void:
	if answer_in > 0.0:
		answer_in -= delta
		if answer_in <= 0.0:
			_answer()
	if not _is_heard():
		wait = maxf(wait, FIRST)
		return
	wait -= delta
	if wait > 0.0:
		return
	bubble.say(COUGHS[coughs % COUGHS.size()], COUGH_TIME)
	wait = WAITS[coughs % WAITS.size()]
	coughs += 1
	answer_in = ANSWER_AFTER


func _is_heard() -> bool:
	for node: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Node2D = node as Node2D
		if p != null and p.global_position.distance_to(global_position) <= HEARD:
			return true
	return false


func _answer() -> void:
	for node: Node in get_tree().get_nodes_in_group(&"citizens"):
		var c: Citizen = node as Citizen
		if c != null and c.citizen_id == BROTHER and not c.is_indoors() and not c.is_scattering() \
				and not c.is_talking() and not c.bubble.is_showing() \
				and c.global_position.distance_to(global_position) <= BESIDE:
			c.bubble.say(ANSWER, Tuning.citizens.ambient_line_time)
