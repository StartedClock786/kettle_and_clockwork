class_name CatBrain
extends RefCounted
## A street cat's mind (Missing Art doc, "Street animals"). Pure: positions and
## time are passed in, a motion and a pose come out. For looks only.
##
## It walks its round from stop to stop, and does there what that stop is for
## ([member CatStop.does]): it rests, sleeps, plays with a cork float, stalks a
## mouse that always gets away, or waits for a fish it can steal. What it does
## is a list of [Act]s, played one after the other. An awake enemy or a landed
## blow sends it running, like a citizen; when all is calm it goes on with its
## round where that is nearest. It never sets foot in the water: whoever moves
## it says where it may go ([member can_stand]).
##
## No fish comes from nothing: it gets one only when [method take_fish] hands
## it one, which [StreetCat] takes out of the eel lady's basket.
##
## Its dice are its own: they never touch the game's random numbers.

enum State { WALK, ACT, SNATCH, FLEE }

const SPEED: float = 42.0
## With a stolen fish, and on the way to it.
const TROT: float = 72.0
const RUN: float = 165.0
const REACH: float = 1.0
## Seconds without getting nearer before it goes on to the next stop.
const STUCK_TIME: float = 1.0
## The float lies this far in front of it, is knocked so far, and it jumps over
## it to knock it back.
const TOY_AHEAD: float = 26.0
const TOY_ROLL: float = 56.0
const TOY_TIME: float = 0.7
const JUMP_OVER: float = TOY_ROLL + 2.0 * TOY_AHEAD
## The mouse sits so far from where the cat begins to stalk it.
const CREEP: float = 12.0
const CREEPS: int = 4
const POUNCE: float = 56.0
const PAWS: float = 18.0
const MOUSE_AT: float = CREEP * CREEPS + POUNCE + PAWS
const MOUSE_SPEED: float = 150.0
## It comes out while the cat is still this far off, and runs from anyone
## closer than the second number.
const MOUSE_COMES: float = 420.0
const MOUSE_SHY: float = 70.0
## How long it waits for a fish, and sits at least before it takes one.
const FISH_WAIT: float = 45.0
const FISH_SIT: float = 2.5
## Where it stands to take it: beside the basket, on the side away from her, on
## the dry bank.
const BESIDE_BASKET := Vector2(-30, -10)
const EAT_TIME: float = 7.0

## One thing it does: a pose, for so many seconds, moving so many px the way it
## looks, in an arc so high. [member cue] happens as it begins.
class Act:
	var pose: StringName
	var secs: float
	var move: float
	var hop: float
	var cue: StringName

	func _init(p_pose: StringName, p_secs: float, p_move: float = 0.0, p_hop: float = 0.0,
			p_cue: StringName = &"") -> void:
		pose = p_pose
		secs = p_secs
		move = p_move
		hop = p_hop
		cue = p_cue


class Stop:
	var at: Vector2
	var does: StringName
	## 1 or -1: the way it looks there.
	var look: float
	## Where the mouse of a hunt comes from and vanishes.
	var hole: Vector2

	func _init(p_at: Vector2, p_does: StringName = &"", p_look: float = 1.0,
			p_hole: Vector2 = Vector2.ZERO) -> void:
		at = p_at
		does = p_does
		look = p_look
		hole = p_hole


## The mouse of its hunts. It is out ([member out]) or in its hole.
class Mouse:
	var out: bool = false
	var at: Vector2
	var goal: Vector2
	var home: Vector2

	func is_running() -> bool:
		return out and at != goal

	func come(hole: Vector2, spot: Vector2) -> void:
		out = true
		at = hole
		home = hole
		goal = spot

	func flee() -> void:
		goal = home

	func step(delta: float) -> void:
		if not out:
			return
		at = at.move_toward(goal, MOUSE_SPEED * delta)
		if at == home and goal == home:
			out = false


var stops: Array[Stop] = []
var target: int = 0
var state: State = State.WALK
## 1 or -1: the way it looks while it does something.
var look: float = 1.0
## The fish in its mouth, or empty.
var carrying: StringName = &""
var mouse := Mouse.new()
## The cork float it plays with, if a stop is for that; [constant Vector2.INF] for none.
var toy: Vector2 = Vector2.INF
## Told before each step: whether there is a fish it could take, and the basket
## it is in.
var fish_there: bool = false
var basket: Vector2
## It is at the basket: whoever drives it calls [method take_fish] now.
var at_basket: bool = false
## Whether it may stand at a point (dry ground).
var can_stand: Callable = func(_at: Vector2) -> bool: return true
var dice := RandomNumberGenerator.new()

var _acts: Array[Act] = []
var _done: float = 0.0
var _waited: float = 0.0
var _toy_from: Vector2
var _toy_to: Vector2
var _toy_time: float = TOY_TIME
var _threat: Vector2
var _calm: float = 0.0
var _nearest: float = INF
var _stuck: float = 0.0


func _init(p_stops: Array[Stop] = []) -> void:
	dice.randomize()
	stops = p_stops
	for s: Stop in stops:
		if s.does == &"play":
			toy = s.at + Vector2(s.look * TOY_AHEAD, 0.0)


# --- what is seen ---

## The pose now; empty while it walks or just stands.
func pose() -> StringName:
	return _acts[0].pose if state == State.ACT and not _acts.is_empty() else &""


## How high it is off the ground.
func height() -> float:
	if state != State.ACT or _acts.is_empty() or _acts[0].hop == 0.0:
		return 0.0
	var t: float = clampf(_done / _acts[0].secs, 0.0, 1.0)
	return _acts[0].hop * 4.0 * t * (1.0 - t)


## How much of its fish is eaten, 0 to 1.
func eaten() -> float:
	return clampf(_done / EAT_TIME, 0.0, 1.0) if pose() == &"eat" else 0.0


func is_fleeing() -> bool:
	return state == State.FLEE


## Sitting there for a fish to steal.
func is_waiting_for_fish() -> bool:
	return state == State.ACT and not stops.is_empty() and stops[target].does == &"fish" \
		and carrying == &"" and _waited < FISH_WAIT


# --- what happens to it ---

## Something at [param at] frightens it. The mouse is off as well, and the fish
## stays where it is: between its teeth.
func frighten(at: Vector2, calm_time: float) -> void:
	_threat = at
	_calm = calm_time
	state = State.FLEE
	at_basket = false
	_acts.clear()
	mouse.flee()


## It took [param kind] out of the basket; empty when it was too late.
func take_fish(kind: StringName) -> void:
	at_basket = false
	carrying = kind
	_go_on()


## One tick at [param pos]; returns the motion. [param threats] are the awake
## enemies, [param heroes] only scare the mouse.
func step(pos: Vector2, delta: float, threats: Array[Vector2] = [], heroes: Array[Vector2] = [],
		scare: float = 200.0, calm_time: float = 3.0) -> Vector2:
	if stops.is_empty():
		return Vector2.ZERO
	_step_toy(delta)
	_step_mouse(pos, delta, heroes)
	for at: Vector2 in threats:
		if pos.distance_to(at) <= scare and (not is_fleeing() or pos.distance_to(at) < pos.distance_to(_threat)):
			frighten(at, calm_time)
	match state:
		State.FLEE:
			return _flee(pos, delta, scare)
		State.ACT:
			return _act(delta)
		State.SNATCH:
			return _snatch(pos, delta)
	return _walk(pos, delta)


# --- walking ---

## Where it goes now. To play it goes to where its float lies.
func goal() -> Vector2:
	var s: Stop = stops[target]
	if s.does == &"play" and carrying == &"":
		return Vector2(toy.x - _play_look(s) * TOY_AHEAD, s.at.y)
	return s.at


func _walk(pos: Vector2, delta: float) -> Vector2:
	var to: Vector2 = goal() - pos
	if to.length() <= REACH:
		_arrive()
		return Vector2.ZERO
	return _toward(pos, to, TROT if carrying != &"" else SPEED, delta)


func _toward(pos: Vector2, to: Vector2, speed: float, delta: float) -> Vector2:
	if to.length() < _nearest - 0.01:
		_nearest = to.length()
		_stuck = 0.0
	else:
		_stuck += delta
		if _stuck >= STUCK_TIME:
			_go_on()
			return Vector2.ZERO
	return _dry(pos, to.limit_length(speed * delta))


func _go_on() -> void:
	_head_for((target + 1) % stops.size())


func _head_for(index: int) -> void:
	state = State.WALK
	target = index
	_acts.clear()
	_nearest = INF
	_stuck = 0.0


## [param motion], or as much of it as keeps its feet dry.
func _dry(pos: Vector2, motion: Vector2) -> Vector2:
	# Already in the water (put there): out by any way.
	if can_stand.call(pos + motion) or not can_stand.call(pos):
		return motion
	for part: Vector2 in [Vector2(motion.x, 0.0), Vector2(0.0, motion.y)]:
		if not part.is_zero_approx() and can_stand.call(pos + part):
			return part
	return Vector2.ZERO


# --- running away ---

func _flee(pos: Vector2, delta: float, scare: float) -> Vector2:
	if pos.distance_to(_threat) > scare:
		_calm -= delta
		if _calm <= 0.0:
			_head_for(_nearest_leg(pos))
		return Vector2.ZERO
	var away: Vector2 = (pos - _threat).normalized() if pos != _threat else Vector2.UP
	var motion: Vector2 = _dry(pos, away * RUN * delta)
	if motion.length() < RUN * delta * 0.2:
		# Water or nothing ahead: along the bank.
		motion = _dry(pos, Vector2(RUN * delta * (1.0 if away.x >= 0.0 else -1.0), 0.0))
	return motion


## The stop at the end of the leg of its round that is nearest.
func _nearest_leg(pos: Vector2) -> int:
	var best: int = target
	var best_d: float = INF
	for i: int in stops.size():
		var from: Vector2 = stops[posmod(i - 1, stops.size())].at
		var d: float = pos.distance_to(Geometry2D.get_closest_point_to_segment(pos, from, stops[i].at))
		if d < best_d:
			best_d = d
			best = i
	return best


# --- doing things ---

func _arrive() -> void:
	var s: Stop = stops[target]
	look = s.look
	_waited = 0.0
	if carrying != &"" and s.does != &"eat":
		_go_on()
		return
	match s.does:
		&"":
			_go_on()
			return
		&"sleep":
			_do([Act.new(&"sit", dice.randf_range(1.0, 2.0)), Act.new(&"sleep", dice.randf_range(16.0, 26.0)),
				Act.new(&"sit", 1.5), Act.new(&"wash", dice.randf_range(3.0, 5.0))])
		&"play":
			look = _play_look(s)
			_do(_play())
		&"hunt":
			_do(_hunt() if mouse.out and not mouse.is_running() else _rest())
		&"fish":
			_do([Act.new(&"sit", FISH_WAIT)])
		&"eat" when carrying != &"":
			_do([Act.new(&"eat", EAT_TIME), Act.new(&"sit", 1.2, 0.0, 0.0, &"eaten"),
				Act.new(&"wash", dice.randf_range(4.0, 6.0))])
		_:
			_do(_rest())


func _do(acts: Array[Act]) -> void:
	state = State.ACT
	_acts = acts
	_done = 0.0
	_cue(_acts[0].cue)


func _rest() -> Array[Act]:
	var out: Array[Act] = [Act.new(&"sit", dice.randf_range(2.0, 5.0))]
	for i: int in dice.randi_range(1, 2):
		out.append(Act.new(&"wash", dice.randf_range(2.5, 4.5)))
		out.append(Act.new(&"sit", dice.randf_range(2.0, 4.0)))
	return out


## Knocks the float away, jumps over it, turns and knocks it back; then a roll.
func _play() -> Array[Act]:
	var out: Array[Act] = [Act.new(&"sit", 1.0)]
	for i: int in 2 * dice.randi_range(1, 2):
		out.append_array([Act.new(&"bat", 0.3), Act.new(&"sit", 0.35),
			Act.new(&"bat", 0.35, 0.0, 0.0, &"knock"), Act.new(&"stalk", 0.9),
			Act.new(&"leap", 0.55, JUMP_OVER, 20.0), Act.new(&"land", 0.4),
			Act.new(&"sit", 0.7, 0.0, 0.0, &"turn")] as Array[Act])
	out.append_array([Act.new(&"roll", dice.randf_range(3.0, 5.0)), Act.new(&"sit", 1.5),
		Act.new(&"wash", 3.0)] as Array[Act])
	return out


## It creeps nearer, freezes, creeps, and jumps; the mouse is quicker. The cat
## looks under its paws, and then washes as if nothing had happened.
func _hunt() -> Array[Act]:
	var out: Array[Act] = []
	for i: int in CREEPS:
		out.append(Act.new(&"stalk", 0.5, CREEP))
		out.append(Act.new(&"stalk", 0.45))
	out.append_array([Act.new(&"leap", 0.5, POUNCE, 16.0, &"spook"), Act.new(&"land", 2.0),
		Act.new(&"sit", 1.5), Act.new(&"wash", 4.0)] as Array[Act])
	return out


## The way it plays: so that the float rolls back to where it belongs.
func _play_look(s: Stop) -> float:
	return -s.look if (toy.x - s.at.x) * s.look > TOY_AHEAD + TOY_ROLL / 2.0 else s.look


func _act(delta: float) -> Vector2:
	if is_waiting_for_fish():
		_waited += delta
		if fish_there and _waited >= FISH_SIT:
			_head_for(target)
			state = State.SNATCH
			return Vector2.ZERO
	var moved: float = 0.0
	while not _acts.is_empty():
		var a: Act = _acts[0]
		var part: float = minf(delta, a.secs - _done)
		moved += a.move * part / a.secs
		_done += part
		delta -= part
		if _done < a.secs - 0.0001:
			break
		_acts.pop_front()
		_done = 0.0
		if not _acts.is_empty():
			_cue(_acts[0].cue)
	var motion := Vector2(moved * look, 0.0)
	if _acts.is_empty():
		_go_on()
	return motion


func _cue(cue: StringName) -> void:
	match cue:
		&"turn":
			look = -look
		&"knock":
			_toy_from = toy
			_toy_to = toy + Vector2(look * TOY_ROLL, 0.0)
			_toy_time = 0.0
		&"spook":
			mouse.flee()
		&"eaten":
			carrying = &""


func _snatch(pos: Vector2, delta: float) -> Vector2:
	if not fish_there:
		_go_on()  # she has it on her head again
		return Vector2.ZERO
	var to: Vector2 = basket + BESIDE_BASKET - pos
	if to.length() <= REACH:
		at_basket = true
		return Vector2.ZERO
	return _toward(pos, to, TROT, delta)


# --- the float and the mouse ---

func _step_toy(delta: float) -> void:
	if _toy_time >= TOY_TIME:
		return
	_toy_time = minf(_toy_time + delta, TOY_TIME)
	toy = _toy_from.lerp(_toy_to, ease(_toy_time / TOY_TIME, 0.4))


func mouse_spot(s: Stop) -> Vector2:
	return s.at + Vector2(s.look * MOUSE_AT, 0.0)


func _step_mouse(pos: Vector2, delta: float, heroes: Array[Vector2]) -> void:
	var s: Stop = stops[target]
	if state == State.WALK and s.does == &"hunt" and carrying == &"" and not mouse.out:
		var far: float = pos.distance_to(s.at)
		var spot: Vector2 = mouse_spot(s)
		if far < MOUSE_COMES and far > MOUSE_COMES * 0.3 and not _near(spot, heroes, MOUSE_SHY * 1.5):
			mouse.come(s.hole, spot)
	if mouse.out and _near(mouse.at, heroes, MOUSE_SHY):
		mouse.flee()
	mouse.step(delta)


static func _near(at: Vector2, points: Array[Vector2], radius: float) -> bool:
	return points.any(func(p: Vector2) -> bool: return at.distance_to(p) < radius)
