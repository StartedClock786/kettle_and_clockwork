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
## The net is a thing of its own (part 5, plan section 13). [member net_at] alone
## says where it is, so there is never none and never two: on its rack beside her
## house, folded in her basket, or in her hands. On her way out she stops at the
## rack ([method begin_at_rack]): basket down on the barrel, TAKE_NET from the
## rack, PUT_NET into the basket, basket up. At the river she takes it out once,
## after PUT_DOWN, and puts it back once, before PICK_UP. Home again, the same at
## the rack the other way round.
##
## No fish comes from nothing (user, 29 Dec 2026): each is one of the [member
## river]'s. READY calls as many as she is after, they swim to [member bait], and
## she grabs, or swings the net, only when they are there. What she then has is
## what was there, and it is gone from the river.
##
## Its dice are its own: they never touch the game's random numbers.

enum Phase { NONE, PUT_DOWN, TAKE_NET, READY, REACH, GRAB, HOLD, WRIGGLE, SHOW, STOW, PUT_NET, PICK_UP }
## NOWHERE: she has none yet.
enum Net { NOWHERE, RACK, BASKET, HANDS }

## Where several fish gather over the spot where the net lands, one per fish.
const GATHER: Array[Vector2] = [Vector2(-13, -5), Vector2(11, 1), Vector2(-3, 9),
	Vector2(17, -10), Vector2(-20, 5)]
const EEL: StringName = &"fish_eel"
const ROACH: StringName = &"fish_roach"
const TROUT: StringName = &"fish_trout"
## Seconds per phase; REACH takes [member CitizenTuning.catch_wait], more or
## less [constant WAIT_SPREAD].
const TIMES: Dictionary[Phase, float] = {
	Phase.PUT_DOWN: 1.0, Phase.TAKE_NET: 1.1, Phase.READY: 0.7, Phase.GRAB: 0.35, Phase.HOLD: 0.5,
	Phase.WRIGGLE: 1.4, Phase.SHOW: 1.0, Phase.STOW: 0.8,
	Phase.PUT_NET: 1.1, Phase.PICK_UP: 1.0,
}
const WAIT_SPREAD: float = 0.4
## The share of TAKE_NET after which the net is in her hands, and of PUT_NET
## after which it is out of them.
const GRIPPED: float = 0.35
const LET_GO: float = 0.65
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
## How big each of them is for its kind ([member RiverFish.Fish.size]), in the
## same order. For the pictures only.
var basket_sizes: Array[float] = []
var hand_size: float = 1.0
var net_sizes: Array[float] = []
var net_at: Net = Net.NOWHERE
## The net is with her, so she fishes with it.
var net: bool:
	get:
		return net_at in [Net.BASKET, Net.HANDS]
## She works at the rack, not at the river.
var at_rack: bool = false
var on_ground: bool = false
## This trip's catching is over: the way leads home.
var done: bool = false
## The fish she catches from, and where her hands or her net go in. Both are told
## by [CitizenCatch]; without a river she waits.
var river: RiverFish = null
var bait: Vector2
## Where the players are: a new fish never appears before their eyes.
var heroes: Array[Vector2] = []
## The kinds she is after now, and the fish on their way to her.
var wanted: Array[StringName] = []
var called: Array[RiverFish.Fish] = []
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
	at_rack = false
	on_ground = true
	_enter(Phase.PUT_DOWN, t)


## There is something to do at the rack: the net to be taken along, or, on the
## way home, to be hung up.
func wants_rack() -> bool:
	return net_at == (Net.BASKET if done else Net.RACK)


## At the rack, basket on her head: puts it down and sees to the net.
func begin_at_rack(t: CitizenTuning) -> void:
	if is_working() or not wants_rack():
		return
	at_rack = true
	on_ground = true
	_enter(Phase.PUT_DOWN, t)


## The net goes from the rack or onto it, not from or into the basket.
func is_net_on_rack_side() -> bool:
	return at_rack and phase == (Phase.PUT_NET if done else Phase.TAKE_NET)


func step(delta: float, t: CitizenTuning) -> void:
	if not is_working():
		return
	_lure(delta, t)
	left -= delta
	_move_net()
	if left <= 0.0 and phase == _gate() and not _all_there():
		left = 0.0  # still looking into the water
		return
	while left <= 0.0 and is_working():
		var over: float = left
		_next(t)
		left += over


## Something frightened her: basket up, and off.
func startle(t: CitizenTuning) -> void:
	if not is_working():
		return
	_let_go()
	in_hand = &""
	in_net.clear()
	net_sizes.clear()
	if net_at == Net.HANDS:
		net_at = Net.BASKET
	on_ground = false
	at_rack = false
	phase = Phase.NONE
	done = done or basket.size() >= t.catch_count


## At home: the basket is empty again, and the next trip can begin. [param
## has_net]: she has one, and it is on its rack, unless she could not get there
## and has it with her still.
func sell(has_net: bool = false) -> void:
	_let_go()
	if not has_net:
		net_at = Net.NOWHERE
	elif net_at != Net.BASKET:
		net_at = Net.RACK
	at_rack = false
	basket.clear()
	basket_sizes.clear()
	in_hand = &""
	in_net.clear()
	net_sizes.clear()
	on_ground = false
	phase = Phase.NONE
	done = false


## A cat helps itself: the last [param kind] in the basket on the ground is gone,
## and she catches another. Returns how big it was for its kind, or 0 when there
## was none.
func lose(kind: StringName) -> float:
	var at: int = basket.rfind(kind)
	if not on_ground or at < 0:
		return 0.0
	basket.remove_at(at)
	return basket_sizes.pop_at(at)


## The party leaves the region, and the river with it: she keeps in mind what
## she was after, and calls it again in the river she comes back to.
func leave_river() -> void:
	called.clear()
	river = null


## The last phase in which she waits for the fish.
func _gate() -> Phase:
	return Phase.READY if net else Phase.REACH


func _want(t: CitizenTuning) -> void:
	wanted.clear()
	var count: int = dice.randi_range(t.net_min, maxi(t.net_min, t.net_max)) if net else 1
	for i: int in count:
		wanted.append(kind_for(dice.randf(), t))


## The called fish come nearer. Her net's flight is part of the way.
func _lure(delta: float, t: CitizenTuning) -> void:
	if river == null or wanted.is_empty():
		return
	while called.size() < wanted.size():
		var f: RiverFish.Fish = river.call_fish(wanted[called.size()], bait)
		if f == null:
			break
		called.append(f)
		if phase > _gate():
			f.at = _place(called.size() - 1)  # back in the region, it was there already
	var time: float = left
	if not net and phase == Phase.READY:
		time += t.catch_wait * (1.0 - WAIT_SPREAD)
	for i: int in called.size():
		river.lure(called[i], _place(i), time, delta)


func _place(i: int) -> Vector2:
	return bait + GATHER[i % GATHER.size()] if net else bait


func _all_there() -> bool:
	if called.is_empty() or called.size() < wanted.size():
		return false
	for i: int in called.size():
		if called[i].at.distance_to(_place(i)) > RiverFish.THERE:
			return false
	return true


## Out of the river, into her hands or her net: exactly the fish that came, and
## as big as they are.
func _land() -> Array[StringName]:
	var out: Array[StringName] = []
	net_sizes.clear()
	for f: RiverFish.Fish in called:
		out.append(f.kind)
		net_sizes.append(f.size)
		river.take(f, heroes)
	called.clear()
	wanted.clear()
	return out


func _let_go() -> void:
	if river != null:
		for f: RiverFish.Fish in called:
			river.release(f, bait)
	called.clear()
	wanted.clear()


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


## The net changes places in the middle of a step.
func _move_net() -> void:
	if phase == Phase.TAKE_NET and progress() >= GRIPPED:
		net_at = Net.HANDS
	elif phase == Phase.PUT_NET and progress() >= LET_GO:
		net_at = Net.RACK if is_net_on_rack_side() else Net.BASKET


func _next(t: CitizenTuning) -> void:
	match phase:
		Phase.PUT_DOWN:
			_enter(Phase.TAKE_NET if at_rack or net else Phase.READY, t)
		Phase.TAKE_NET:
			net_at = Net.HANDS
			_enter(Phase.PUT_NET if at_rack else Phase.READY, t)
		Phase.GRAB:
			var fish: Array[StringName] = _land()
			if fish.is_empty():
				_enter(Phase.READY, t)
				return
			if net:
				in_net = fish
			else:
				in_hand = fish[0]
				hand_size = net_sizes[0]
				net_sizes.clear()
			_enter(Phase.HOLD, t)
		Phase.STOW:
			if net:
				basket.append_array(in_net)
				basket_sizes.append_array(net_sizes)
				in_net.clear()
				net_sizes.clear()
			else:
				basket.append(in_hand)
				basket_sizes.append(hand_size)
				in_hand = &""
			if basket.size() < t.catch_count:
				_enter(Phase.READY, t)
			else:
				_enter(Phase.PUT_NET if net else Phase.PICK_UP, t)
		Phase.PUT_NET:
			net_at = Net.RACK if is_net_on_rack_side() else Net.BASKET
			_enter(Phase.PICK_UP, t)
		Phase.PICK_UP:
			on_ground = false
			done = done or not at_rack
			at_rack = false
			phase = Phase.NONE
		_:
			_enter((phase + 1) as Phase, t)


func _enter(to: Phase, t: CitizenTuning) -> void:
	phase = to
	if to == Phase.READY:
		_want(t)
	if to == (Phase.HOLD if net else Phase.REACH):
		length = t.catch_wait * dice.randf_range(1.0 - WAIT_SPREAD, 1.0 + WAIT_SPREAD)
	else:
		length = NET_TIMES.get(to, TIMES.get(to, 0.0)) if net else TIMES[to]
	left = length
