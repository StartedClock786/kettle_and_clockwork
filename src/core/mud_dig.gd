class_name MudDig
extends RefCounted
## The mud kid's work (Mud Kid Plan, part 1). Pure: time is passed in, and it
## says what he is doing and what he has found.
##
## At each place he fills his sieve [member CitizenTuning.dig_scoops] times:
## SCOOP, LIFT, SHAKE, and, when something is left in it, FIND, in which he holds
## it up. Before that he takes it off his back (TAKE_OFF), afterwards he puts it
## on again (PUT_ON). A fright ([method startle]) ends it at once. What he found stays with
## him until he sells it ([method sell]). It is worth nothing to the player.
##
## There is one sieve, and [member sieve_at] alone says where: leaning against
## the boat, on his back or in his hands. He fetches it there before he digs and
## leaves it there once every place is done ([member trip_done]), so he goes to
## sell without it ([method begin_at_boat]).
##
## Its dice are its own: they never touch the game's random numbers.

enum Phase { NONE, TAKE_OFF, READY, SCOOP, LIFT, SHAKE, FIND, PUT_ON }
enum Sieve { BOAT, BACK, HANDS }

const NOTHING: StringName = &""
const NAIL: StringName = &"nail"
const BUTTON: StringName = &"button"
const BRASS: StringName = &"brass"
## Seconds per phase.
const TIMES: Dictionary[Phase, float] = {
	Phase.TAKE_OFF: 1.0, Phase.PUT_ON: 1.0, Phase.READY: 0.8, Phase.SCOOP: 1.0, Phase.LIFT: 0.8, Phase.SHAKE: 2.4, Phase.FIND: 1.8,
}

var phase: Phase = Phase.NONE
## Seconds left in this phase.
var left: float = 0.0
## Sieves filled at this place so far.
var scoops: int = 0
## This place is done: he goes on.
var done: bool = false
## All places are done: the sieve goes back to the boat. Until he is home.
var trip_done: bool = false
var sieve_at: Sieve = Sieve.BACK
## He sees to his sieve at the boat, not in the mud.
var at_boat: bool = false
## What he holds up, or what is hidden in the mud in his sieve.
var in_sieve: StringName = NOTHING
## What he found since he last sold, first to last.
var found: Array[StringName] = []
var dice := RandomNumberGenerator.new()


func _init() -> void:
	dice.randomize()


func is_working() -> bool:
	return phase != Phase.NONE


## How far this phase has come, 0 to 1.
func progress() -> float:
	return clampf(1.0 - left / TIMES[phase], 0.0, 1.0) if is_working() else 1.0


## At a place where he digs. Without his sieve he cannot.
func begin() -> void:
	if is_working() or done or sieve_at != Sieve.BACK:
		return
	at_boat = false
	scoops = 0
	sieve_at = Sieve.HANDS
	_enter(Phase.TAKE_OFF)


## There is something to do at the boat: the sieve to be fetched, or, on the way
## home, to be left there.
func wants_boat() -> bool:
	return sieve_at == (Sieve.BACK if trip_done else Sieve.BOAT)


func begin_at_boat() -> void:
	if is_working() or done or not wants_boat():
		return
	at_boat = true
	sieve_at = Sieve.HANDS
	_enter(Phase.TAKE_OFF if trip_done else Phase.PUT_ON)


func step(delta: float, t: CitizenTuning) -> void:
	if not is_working():
		return
	left -= delta
	while left <= 0.0 and is_working():
		var over: float = left
		_next(t)
		left += over


## Something frightened him: sieve on his back, and off. What was still in it is
## lost; what he already held up is not.
func startle() -> void:
	phase = Phase.NONE
	in_sieve = NOTHING
	if sieve_at == Sieve.HANDS:
		sieve_at = Sieve.BACK


## On the way to the next place.
func leave() -> void:
	startle()
	done = false


func sell() -> void:
	found.clear()


## What is in a sieve for [param roll] (0 to 1), by the shares in [param t].
static func find_for(roll: float, t: CitizenTuning) -> StringName:
	var brass: float = clampf(t.dig_brass, 0.0, 100.0)
	var nothing: float = clampf(t.dig_nothing, 0.0, 100.0 - brass)
	var at: float = roll * 100.0
	if at < brass:
		return BRASS
	if at < brass + nothing:
		return NOTHING
	return NAIL if at < (100.0 + brass + nothing) / 2.0 else BUTTON


func _next(t: CitizenTuning) -> void:
	match phase:
		Phase.TAKE_OFF when at_boat:
			_finish(Sieve.BOAT)
		Phase.TAKE_OFF:
			_enter(Phase.READY)
		Phase.PUT_ON:
			_finish(Sieve.BACK)
		Phase.READY:
			_enter(Phase.SCOOP)
		Phase.SCOOP:
			in_sieve = find_for(dice.randf(), t)
			_enter(Phase.LIFT)
		Phase.LIFT:
			_enter(Phase.SHAKE)
		Phase.SHAKE when in_sieve != NOTHING:
			found.append(in_sieve)
			_enter(Phase.FIND)
		_:
			in_sieve = NOTHING
			scoops += 1
			if scoops < t.dig_scoops:
				_enter(Phase.READY)
			else:
				_enter(Phase.PUT_ON)


func _finish(where: Sieve) -> void:
	sieve_at = where
	phase = Phase.NONE
	done = true


func _enter(to: Phase) -> void:
	phase = to
	left = TIMES[to]
