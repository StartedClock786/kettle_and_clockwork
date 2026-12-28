class_name FishCatch
extends RefCounted
## The eel lady's work at the river (Eel Lady Plan, part 1). Pure: time is
## passed in, and it says what she is doing and what is in her basket.
##
## She puts the basket down, catches [member CitizenTuning.catch_count] fish by
## hand, one at a time, and lifts it onto her head again. There is one basket,
## and it is either on the ground ([member on_ground]) or on her head.
## A fright ([method startle]) puts it back on her head at once, with what is in
## it; only the fish still in her hands gets away. The next [method begin]
## carries on with what is missing. [method sell] empties it, at home.
##
## With the [member net] (part 2, stage 2) the round is the same, step by step,
## only each step is another thing and brings several fish: READY the net is
## gathered, REACH she swings it back, GRAB she throws it, HOLD it sinks while
## she pulls the rope, WRIGGLE she hauls it in, SHOW she holds it up full, STOW
## she empties it into the basket. Its fish are in [member in_net] from the
## moment it lands, and are lost only in a fright before they are in the basket.
##
## Its dice are its own: they never touch the game's random numbers.

enum Phase { NONE, PUT_DOWN, READY, REACH, GRAB, HOLD, WRIGGLE, SHOW, STOW, PICK_UP }

const EEL: StringName = &"fish_eel"
const ROACH: StringName = &"fish_roach"
const TROUT: StringName = &"fish_trout"
## Seconds per phase; REACH takes [member CitizenTuning.catch_wait], more or
## less [constant WAIT_SPREAD].
const TIMES: Dictionary[Phase, float] = {
	Phase.PUT_DOWN: 0.8, Phase.READY: 0.7, Phase.GRAB: 0.35, Phase.HOLD: 0.5,
	Phase.WRIGGLE: 1.4, Phase.SHOW: 1.0, Phase.STOW: 0.8, Phase.PICK_UP: 0.8,
}
const WAIT_SPREAD: float = 0.4
## The same with the net, where it takes another time; here HOLD is the wait.
const NET_TIMES: Dictionary[Phase, float] = {
	Phase.REACH: 0.7, Phase.GRAB: 0.6, Phase.WRIGGLE: 1.3, Phase.SHOW: 1.2, Phase.STOW: 1.4,
}

var phase: Phase = Phase.NONE
## Seconds left in this phase, and how long it is.
var left: float = 0.0
var length: float = 0.0
## What she caught on this trip, first to last.
var basket: Array[StringName] = []
## The fish in her hands; empty for none.
var in_hand: StringName = &""
## The fish in her net, until she empties it.
var in_net: Array[StringName] = []
## She fishes with the net. Changed only at home ([method sell]).
var net: bool = false
var on_ground: bool = false
## This trip's catching is over: the way leads home.
var done: bool = false
var dice := RandomNumberGenerator.new()


func _init() -> void:
	dice.randomize()


func is_working() -> bool:
	return phase != Phase.NONE


## How far this phase has come, 0 to 1.
func progress() -> float:
	return clampf(1.0 - left / length, 0.0, 1.0) if length > 0.0 else 1.0


## At the river, basket on her head: puts it down.
func begin(t: CitizenTuning) -> void:
	if is_working() or done:
		return
	if basket.size() >= t.catch_count:
		done = true
		return
	on_ground = true
	_enter(Phase.PUT_DOWN, t)


func step(delta: float, t: CitizenTuning) -> void:
	if not is_working():
		return
	left -= delta
	while left <= 0.0 and is_working():
		var over: float = left
		_next(t)
		left += over


## Something frightened her: basket up, and off.
func startle(t: CitizenTuning) -> void:
	if not is_working():
		return
	in_hand = &""
	in_net.clear()
	on_ground = false
	phase = Phase.NONE
	done = basket.size() >= t.catch_count


## At home: the basket is empty again, and the next trip can begin, by hand or
## [param with_net].
func sell(with_net: bool = false) -> void:
	net = with_net
	basket.clear()
	in_hand = &""
	in_net.clear()
	on_ground = false
	phase = Phase.NONE
	done = false


## The kind of fish for [param roll] (0 to 1), by the shares in [param t].
static func kind_for(roll: float, t: CitizenTuning) -> StringName:
	var shares: Dictionary[StringName, float] = {
		EEL: maxf(t.catch_eel, 0.0), ROACH: maxf(t.catch_roach, 0.0), TROUT: maxf(t.catch_trout, 0.0),
	}
	var at: float = roll * (shares[EEL] + shares[ROACH] + shares[TROUT])
	for kind: StringName in shares:
		if at < shares[kind]:
			return kind
		at -= shares[kind]
	return EEL


func _next(t: CitizenTuning) -> void:
	match phase:
		Phase.PUT_DOWN:
			_enter(Phase.READY, t)
		Phase.GRAB:
			if net:
				for i: int in dice.randi_range(t.net_min, maxi(t.net_min, t.net_max)):
					in_net.append(kind_for(dice.randf(), t))
			else:
				in_hand = kind_for(dice.randf(), t)
			_enter(Phase.HOLD, t)
		Phase.STOW:
			if net:
				basket.append_array(in_net)
				in_net.clear()
			else:
				basket.append(in_hand)
				in_hand = &""
			_enter(Phase.PICK_UP if basket.size() >= t.catch_count else Phase.READY, t)
		Phase.PICK_UP:
			on_ground = false
			done = true
			phase = Phase.NONE
		_:
			_enter((phase + 1) as Phase, t)


func _enter(to: Phase, t: CitizenTuning) -> void:
	phase = to
	if to == (Phase.HOLD if net else Phase.REACH):
		length = t.catch_wait * dice.randf_range(1.0 - WAIT_SPREAD, 1.0 + WAIT_SPREAD)
	else:
		length = NET_TIMES.get(to, TIMES.get(to, 0.0)) if net else TIMES[to]
	left = length
