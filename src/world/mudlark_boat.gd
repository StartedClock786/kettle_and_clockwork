class_name MudlarkBoat
extends ArtProp
## The upturned boat the mud kid lives in with his sister Minnow (Mud Kid Plan,
## parts 1 and 2). At his stage 1 she is not seen: only a cough comes out of the
## opening while a hero is near. At stage 2 she sits beside it, the Leaky Ledger's
## tonic next to her, and coughs; at stage 3 she sits outside in a blanket, with
## real medicine, and waves ([Minnow]). If her brother is standing on the doorstep,
## he has something to say about it. His sieve leans against the hull while he is
## without it ([CitizenDig] says when, and when the tonic is drunk up).
##
## His IOU hangs on the hull until the player pays it; then it lies rolled up
## beside her.
##
## From stage 4 on a small house stands in its place, on the same ground (part 3).
## Nobody coughs there any more: Minnow walks the Wharf ([MinnowOut]).
##
## How far the two are is read once, when the region is loaded, like [EelShack]:
## he moves up only in a rest, and the IOU is paid indoors. For looks only: nothing
## here gives anything or is saved.

const GROUP: StringName = &"mudlark_boat"
const SIEVE: StringName = &"sieve"
const HOUSE: StringName = &"mud_kids_house_front"
## Its solid ground: narrower than the boat's, as deep.
const HOUSE_GROUND := Rect2(-74, -34, 148, 34)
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
## By his stage. Drafts, open to veto.
const ANSWER: String = "She's not sick. She's just loud."
const ANSWER_TONIC: String = "Landlord says it's good roof."
const ANSWER_IOU: String = "I only had to sign. It's a very long paper."
const THINGS: StringName = &"mudlark_things"
## What stands beside her, from the middle of the ground line.
const TONIC_AT := Vector2(-47, 10)
const SPOON_AT := Vector2(-58, 17)
const MEDICINE_AT := Vector2(-80, 20)
const SOUP_AT := Vector2(-25, 26)
const SOUP_SPOON_AT := Vector2(-22, 30)
const ROLLED_AT := Vector2(-84, 32)
## The paper's foot, and how high on the hull it hangs.
const IOU_AT := Vector2(94, 1)
const IOU_LIFT: float = 15.0
## Over the opening, from the ground line.
const OPENING := Vector2(0, -58)

## His sieve is here.
var sieve_leans: bool = true:
	set(value):
		sieve_leans = value
		if sieve != null:
			sieve.visible = value
var sieve: ActorSprite = null
## The tonic beside her is not drunk up yet.
var tonic_left: bool = true:
	set(value):
		tonic_left = value
		if _bottle != null and stage == MudKid.TONIC:
			_bottle.show_pose(&"tonic" if value else &"tonic_empty", Vector2.ZERO)
## How far the two were when the region was loaded ([MudKid]).
var stage: int = MudKid.FIRST
## Null while she is inside.
var minnow: Minnow = null
## His IOU: on the hull, or paid and rolled up. One of them, from stage 3 on.
var paper: ActorSprite = null
var rolled: ActorSprite = null
var bubble: SpeechBubble
var coughs: int = 0
var waves: int = 0
## Seconds to the next cough, and to his answer (0: none to come).
var wait: float = FIRST
var answer_in: float = 0.0

var _bottle: ActorSprite = null


func _ready() -> void:
	var him: MudKid = _him()
	if him != null and him.has_house():
		stage = him.stage
		art_id = HOUSE
		footprint = HOUSE_GROUND
		fades = true  # higher than the boat: a hero on the quay is behind it
	super._ready()
	add_to_group(GROUP)
	y_sort_enabled = true  # a hero can stand between the boat and her
	sieve = ActorSprite.new()
	sieve.name = "Sieve"
	sieve.position = SIEVE_AT
	add_child(sieve)
	sieve.set_art(SIEVE)
	sieve.visible = sieve_leans
	bubble = SpeechBubble.new()
	add_child(bubble)
	bubble.position = OPENING
	if him != null and him.has_tonic() and not him.has_house():
		_put_out(him)


## Everything that is there to be seen from stage 2 on.
func _put_out(him: MudKid) -> void:
	stage = him.stage
	minnow = Minnow.create(him.has_medicine())
	add_child(minnow)
	if not him.has_medicine():
		_bottle = _thing(&"tonic", TONIC_AT)
		_thing(&"spoon", SPOON_AT)
		bubble.position = Minnow.BESIDE + Vector2(0, -ArtCatalog.mark_height(Minnow.ART, 46.0, 12.0))
		return
	# Full on the day he came with it.
	_bottle = _thing(&"medicine" if him.rests == 0 else &"medicine_half", MEDICINE_AT)
	_thing(&"soup", SOUP_AT)
	_thing(&"spoon", SOUP_SPOON_AT)
	if him.owes():
		paper = _thing(&"iou", IOU_AT, IOU_LIFT)
	else:
		rolled = _thing(&"iou_rolled", ROLLED_AT)


## One of the small things, standing at [param at], or hanging [param lift] over it.
func _thing(state_shown: StringName, at: Vector2, lift: float = 0.0) -> ActorSprite:
	var spot := Node2D.new()
	spot.name = String(state_shown).to_pascal_case()
	spot.position = at
	add_child(spot)
	var out := ActorSprite.new()
	out.position.y = -lift
	spot.add_child(out)
	out.set_art(THINGS)
	if out.is_shown():
		out.show_pose(state_shown, Vector2.ZERO)
	return out


func _him() -> MudKid:
	var region: Region = Region.of(self)
	if region == null or region.game_state == null:
		return null
	return (region.game_state.get(&"data") as SaveData).mud_kid


func _physics_process(delta: float) -> void:
	process_tick(delta)


func process_tick(delta: float) -> void:
	if stage >= MudKid.JOB:
		return
	if minnow != null:
		minnow.tick(delta)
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
	wait = WAITS[(coughs + waves) % WAITS.size()]
	answer_in = ANSWER_AFTER
	if minnow != null:
		minnow.act()
	if stage >= MudKid.MEDICINE:
		waves += 1
		return
	bubble.say(COUGHS[coughs % COUGHS.size()], COUGH_TIME)
	coughs += 1


func _is_heard() -> bool:
	for node: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Node2D = node as Node2D
		if p != null and p.global_position.distance_to(global_position) <= HEARD:
			return true
	return false


## What her brother says about it now; empty for nothing.
func answer() -> String:
	match stage:
		MudKid.FIRST:
			return ANSWER
		MudKid.TONIC:
			return ANSWER_TONIC
	if stage >= MudKid.JOB:
		return ""
	var him: MudKid = _him()
	return ANSWER_IOU if him != null and him.owes() else ""


func _answer() -> void:
	if answer() == "":
		return
	for node: Node in get_tree().get_nodes_in_group(&"citizens"):
		var c: Citizen = node as Citizen
		if c != null and c.citizen_id == BROTHER and not c.is_indoors() and not c.is_scattering() \
				and not c.is_talking() and not c.bubble.is_showing() \
				and c.global_position.distance_to(global_position) <= BESIDE:
			c.bubble.say(answer(), Tuning.citizens.ambient_line_time)
