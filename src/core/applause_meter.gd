class_name ApplauseMeter
extends RefCounted
## The Tax Arena crowd's Applause Meter (Slice 4 plan section 4.8 quest 8;
## Side Quests doc, Side Quest 7, "Applause Meter"). The crowd fills it when
## the heroes fight with style and drains it when they stop dealing damage.
## Pure rules: the value, what each piece of style is worth, the no-hit
## streak, the drain and when the nobles throw something.
##
## - **Style** (the defaults are [QuestMinigameTuning]'s): a ricochet chain
##   reaching [member chain_min] hits, +[member chain_bonus] (once per chain);
##   any kill, +[member kill_bonus]; a kill by a charged Shockwave or a
##   dash-strike (a "finisher") adds +[member heavy_kill_bonus] on top.
## - **No-hit streak:** every [member no_hit_period] seconds without taking
##   damage, +[member no_hit_bonus]; taking damage starts the streak over.
## - **Drain:** after [member drain_delay] seconds without dealing damage it
##   drains [member drain_rate] per second; dealing damage stops it at once.
## - **Throws:** at or above [member rose_threshold] a rose falls every
##   [member rose_interval] seconds; below [member cabbage_threshold] a
##   cabbage falls at the same pace. The first throw comes a whole interval
##   after the crowd's mood changes.
## - **Full** at [member max_value]: the crowd route (the pardon).
##
## The value stays between 0 and [member max_value].

enum Throw { NONE, ROSE, CABBAGE }

## Times within this of a period count as reaching it (ticks of 1/60 s add
## up to a little less).
const EPSILON: float = 0.0001

var value: float = 0.0
var max_value: float = 100.0
var chain_min: int = 3
var chain_bonus: float = 8.0
var heavy_kill_bonus: float = 10.0
var no_hit_bonus: float = 5.0
var no_hit_period: float = 10.0
var kill_bonus: float = 4.0
var drain_delay: float = 3.0
var drain_rate: float = 4.0
var rose_threshold: float = 60.0
var rose_interval: float = 6.0
var cabbage_threshold: float = 25.0

## Seconds since damage was last taken (toward the next no-hit bonus).
var since_hurt: float = 0.0
## Seconds since damage was last dealt.
var since_dealt: float = 0.0
## Seconds left until the next throw while the crowd is happy or bored.
var throw_left: float = 0.0

var _mood: Throw = Throw.NONE


func _init(start: float = 0.0) -> void:
	value = start


## Copies every rule value from [param t] (a [QuestMinigameTuning]); the
## value itself is kept (clamped to the new maximum).
func configure(t: QuestMinigameTuning) -> void:
	if t == null:
		return
	max_value = maxf(t.applause_max, 1.0)
	chain_min = t.chain_min
	chain_bonus = t.chain_bonus
	heavy_kill_bonus = t.heavy_kill_bonus
	no_hit_bonus = t.no_hit_bonus
	no_hit_period = t.no_hit_period
	kill_bonus = t.kill_bonus
	drain_delay = t.drain_delay
	drain_rate = t.drain_rate
	rose_threshold = t.rose_threshold
	rose_interval = t.rose_interval
	cabbage_threshold = t.cabbage_threshold
	value = clampf(value, 0.0, max_value)


## Adds [param amount] (may be negative), kept between 0 and the maximum.
## Returns the change.
func add(amount: float) -> float:
	var before: float = value
	value = clampf(value + amount, 0.0, max_value)
	return value - before


## True once the meter is full (the crowd route).
func is_full() -> bool:
	return value >= max_value - EPSILON


## The value as a share of the maximum (0 to 1).
func fraction() -> float:
	return value / max_value if max_value > 0.0 else 0.0


## A ricochet chain has hit [param hits] enemies so far. Pays the chain
## bonus once, on the hit that reaches [member chain_min]. Returns the gain.
func chain(hits: int) -> float:
	if chain_min <= 0 or hits != chain_min:
		return 0.0
	return add(chain_bonus)


## An enemy of the bout died; [param finisher] when the killing blow was a
## charged Shockwave or a dash-strike. Returns the gain.
func kill(finisher: bool) -> float:
	return add(kill_bonus + (heavy_kill_bonus if finisher else 0.0))


## A hero dealt damage: the drain stops and its delay starts over.
func dealt() -> void:
	since_dealt = 0.0


## A hero took damage: the no-hit streak starts over.
func hurt() -> void:
	since_hurt = 0.0


## The crowd's mood now: [constant Throw.ROSE] when happy,
## [constant Throw.CABBAGE] when bored, else [constant Throw.NONE].
func mood() -> Throw:
	if value >= rose_threshold - EPSILON:
		return Throw.ROSE
	if value < cabbage_threshold - EPSILON:
		return Throw.CABBAGE
	return Throw.NONE


## One tick of [param delta] seconds: the no-hit streak, the drain, then the
## throws. Returns what the nobles throw now (at most one thing a tick).
func tick(delta: float) -> Throw:
	if delta <= 0.0:
		return Throw.NONE
	since_hurt += delta
	if no_hit_period > 0.0:
		while since_hurt >= no_hit_period - EPSILON:
			since_hurt -= no_hit_period
			add(no_hit_bonus)
	var before: float = since_dealt
	since_dealt += delta
	# Only the part of this tick past the delay drains.
	var draining: float = since_dealt - maxf(before, drain_delay)
	if draining > 0.0:
		add(-drain_rate * minf(draining, delta))
	var now: Throw = mood()
	if now != _mood:
		_mood = now
		throw_left = rose_interval
	if now == Throw.NONE or rose_interval <= 0.0:
		return Throw.NONE
	throw_left -= delta
	if throw_left > EPSILON:
		return Throw.NONE
	throw_left += rose_interval
	return now


## Back to [param start] with every timer cleared (a wipe, a new visit).
func reset(start: float = 0.0) -> void:
	value = clampf(start, 0.0, max_value)
	since_hurt = 0.0
	since_dealt = 0.0
	throw_left = 0.0
	_mood = Throw.NONE
