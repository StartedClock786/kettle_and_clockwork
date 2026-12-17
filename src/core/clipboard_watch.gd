class_name ClipboardWatch
extends RefCounted
## *Off With His Head (Allegedly)*'s show (Slice 4 plan section 4.8 quest 3;
## Side Quests doc, Side Quest 3, stage 3). Quota Inspector Crackwell
## watches the scaffold from her balcony on a fixed cycle (no RNG): she
## looks down at her clipboard for [member downs] in turn (3.0, 2.5, 3.5,
## 2.8 s), and up between them for [member up_time] (1.6 s):
##
##     down 3.0, up 1.6, down 2.5, up 1.6, down 3.5, up 1.6, down 2.8, up 1.6, ...
##
## Four things must happen in order, one Interact each at its scaffold
## spot: open the trapdoor, drop Fennick, swap in the cabbage, splash the
## jam ([constant ACTIONS]). An action while she is looking down is done.
## An action while she is looking up is caught: "Again, from the top."
## The show starts over: no action done, the cycle from its first look
## down, the gag back. The next action at the wrong spot is "not yet"
## (nothing changes). No fail state, no limit.
##
## **The stage gag** (once per show): the active hero plays to the crowd,
## and Crackwell's next look-up is skipped (she keeps her eyes on the
## clipboard through it). Used while she is looking up, that look-up ends
## at once instead.
##
## Times are injected through [method tick]; a period ends when the clock
## reaches its length (with [constant EPSILON] of tick drift, so 180 ticks
## of 1/60 s are a 3.0 s look down). Pure logic (src/core).

enum Result { DONE, CAUGHT, NOT_YET, FINISHED, UNKNOWN }

const TRAPDOOR: StringName = &"trapdoor"
const FENNICK: StringName = &"fennick"
const CABBAGE: StringName = &"cabbage"
const JAM: StringName = &"jam"
## The four actions, in the order they must happen.
const ACTIONS: Array[StringName] = [TRAPDOOR, FENNICK, CABBAGE, JAM]
const EPSILON: float = 0.0001
## The shortest period allowed (a zero from the tuning panel would spin).
const MIN_PERIOD: float = 0.05

## Her looks down, in turn.
var downs: PackedFloat32Array = PackedFloat32Array([3.0, 2.5, 3.5, 2.8])
## Her look up between them.
var up_time: float = 1.6
## Actions done in this show (0 to 4).
var done: int = 0
## The period running: even = a look down (downs[(period / 2) % size]),
## odd = a look up.
var period: int = 0
## Seconds into the period running.
var clock: float = 0.0
## The gag was used in this show.
var gag_used: bool = false
## The next look-up will be skipped (the gag).
var skip_next: bool = false
## Times the show was caught and started over.
var catches: int = 0


func _init(p_downs: PackedFloat32Array = PackedFloat32Array([3.0, 2.5, 3.5, 2.8]),
		p_up: float = 1.6, p_done: int = 0) -> void:
	downs = p_downs.duplicate()
	up_time = p_up
	done = clampi(p_done, 0, ACTIONS.size())


## True while she looks up from her clipboard (an action now is caught).
func looking_up() -> bool:
	return period % 2 == 1


## The length of the period running, in seconds.
func period_length() -> float:
	if looking_up():
		return maxf(up_time, MIN_PERIOD)
	if downs.is_empty():
		return MIN_PERIOD
	return maxf(float(downs[(period / 2) % downs.size()]), MIN_PERIOD)


## Seconds until she looks up or down again.
func time_left() -> float:
	return maxf(period_length() - clock, 0.0)


## The action to do next, or empty once all four are done.
func next_action() -> StringName:
	return ACTIONS[done] if done < ACTIONS.size() else &""


func is_finished() -> bool:
	return done >= ACTIONS.size()


## Runs the clock [param delta] seconds on.
func tick(delta: float) -> void:
	if delta <= 0.0:
		return
	clock += delta
	while clock >= period_length() - EPSILON:
		clock = maxf(clock - period_length(), 0.0)
		_next_period()


## An Interact at the spot of [param action]: DONE (one more done), CAUGHT
## (she was looking up: the show starts over), NOT_YET (not the next
## action), FINISHED (all four are done already) or UNKNOWN.
func act(action: StringName) -> Result:
	if not ACTIONS.has(action):
		return Result.UNKNOWN
	if is_finished():
		return Result.FINISHED
	if action != next_action():
		return Result.NOT_YET
	if looking_up():
		restart()
		catches += 1
		return Result.CAUGHT
	done += 1
	return Result.DONE


## The stage gag: once per show, before the show is over. Returns false
## when it was used already (or the show is over).
func use_gag() -> bool:
	if gag_used or is_finished():
		return false
	gag_used = true
	if looking_up():
		clock = 0.0
		period += 1
	else:
		skip_next = true
	return true


## "Again, from the top.": no action done, the cycle from its first look
## down, the gag back.
func restart() -> void:
	done = 0
	period = 0
	clock = 0.0
	gag_used = false
	skip_next = false


func _next_period() -> void:
	period += 1
	if looking_up() and skip_next:
		skip_next = false
		period += 1
	# Keep the index small: a full cycle is 2 periods per look down.
	var cycle: int = 2 * maxi(downs.size(), 1)
	if period >= cycle:
		period -= cycle
