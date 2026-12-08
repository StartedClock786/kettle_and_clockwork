class_name BleedState
extends RefCounted
## A bleed on one enemy (Slice 3 plan section 4.2). Pure.
##
## Stacks are added by the Vampire's claw and dash-strike, up to
## [member max_stacks]. Every [member tick_interval] seconds the bleed deals
## [member dps_per_stack] x stacks x [member tick_interval] (3/s per stack
## ticks 1.5 per stack every 0.5 s). A new stack refreshes the duration of
## all stacks to [member duration]; the tick rhythm carries on. The first tick
## comes one interval after the first stack. A tick due exactly when the
## duration runs out still lands, so one stack left alone deals
## dps x duration (12 over 4 s). Time is injected through [method tick].

## Float slack so N ticks of 1/N s reach a tick or the end on time.
const EPSILON: float = 0.000001
## Shortest tick interval honoured (guards against a zero tuning value).
const MIN_TICK: float = 0.01

var dps_per_stack: float = 3.0
var duration: float = 4.0
var max_stacks: int = 3
var tick_interval: float = 0.5

## Current stacks (0 = not bleeding).
var stacks: int = 0
## Seconds left before every stack runs out.
var remaining: float = 0.0

var _to_next: float = 0.0


func _init(p_dps: float = 3.0, p_duration: float = 4.0, p_max: int = 3,
		p_tick: float = 0.5) -> void:
	configure(p_dps, p_duration, p_max, p_tick)


## Sets the tuning values (call every tick with the live values).
func configure(p_dps: float, p_duration: float, p_max: int, p_tick: float) -> void:
	dps_per_stack = maxf(p_dps, 0.0)
	duration = maxf(p_duration, 0.0)
	max_stacks = maxi(p_max, 0)
	tick_interval = maxf(p_tick, MIN_TICK)
	if stacks > max_stacks:
		stacks = max_stacks
		if stacks == 0:
			clear()


func is_active() -> bool:
	return stacks > 0


## Adds [param count] stacks (capped at [member max_stacks]) and refreshes
## the duration. Returns the stacks now.
func add(count: int) -> int:
	if count <= 0 or max_stacks <= 0 or duration <= 0.0:
		return stacks
	if stacks == 0:
		_to_next = tick_interval
	stacks = mini(stacks + count, max_stacks)
	remaining = duration
	return stacks


## Damage one tick deals at the current stacks (before matchups).
func damage_per_tick() -> float:
	return float(stacks) * dps_per_stack * tick_interval


## Advances the bleed by [param delta]. Returns the bleed damage due in this
## time (0 when no tick fell inside it), before matchups.
func tick(delta: float) -> float:
	var dealt: float = 0.0
	var left: float = maxf(delta, 0.0)
	while stacks > 0:
		if _to_next <= remaining + EPSILON:
			# The next tick comes before (or exactly at) the end.
			if left + EPSILON < _to_next:
				_to_next -= left
				remaining -= left
				break
			left -= _to_next
			remaining -= _to_next
			_to_next = tick_interval
			dealt += damage_per_tick()
			if remaining <= EPSILON:
				clear()
		else:
			# The bleed runs out before the next tick.
			if left + EPSILON < remaining:
				_to_next -= left
				remaining -= left
				break
			clear()
	return dealt


## Seconds until the next tick (0 when not bleeding).
func time_to_next_tick() -> float:
	return _to_next if stacks > 0 else 0.0


## Ends the bleed at once.
func clear() -> void:
	stacks = 0
	remaining = 0.0
	_to_next = 0.0
