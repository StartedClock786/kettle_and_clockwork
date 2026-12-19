class_name WaltzBeat
extends RefCounted
## The Dance route of *The Skeleton in the Closet*, built as a stand-in
## until the Necromancer's slice (Slice 4 plan section 4.5): "an Interact
## rhythm prompt: 8 Interact presses on a beat, misses pop a bone and are
## applauded". Pure (no scene tree); time is injected.
##
## Beats fall every [member beat] seconds, the first one a whole beat after
## the start. A press within [member window] of the next beat is a **hit**
## and uses that beat up. Any other press is a **miss** (it uses nothing up).
## A beat whose window closes without a hit is a **miss** too. The dance is
## done at [member target] hits: there is no limit on misses (no fail state,
## the guests think a lost bone is part of the act).

## What a press did.
enum Press {
	## On the beat.
	HIT,
	## Off the beat: a bone pops off.
	MISS,
	## On the beat, and the last hit needed.
	DONE,
	## The dance is already over: nothing happens.
	OVER,
}

## Tick drift allowed on the window's edges (45 ticks of 1/60 s are 0.75 s).
const EPSILON: float = 0.0001

var beat: float = 0.75
var window: float = 0.15
var target: int = 8
## Seconds since the start.
var time: float = 0.0
## The index of the next beat not yet hit or missed (beat k falls at
## [code](k + 1) * beat[/code]).
var next_beat: int = 0
var hits: int = 0
var misses: int = 0


## A dance of [param p_target] hits, a beat every [param p_beat] seconds, a
## window of [param p_window] seconds either side (kept under half a beat so
## two beats' windows never touch).
func _init(p_beat: float = 0.75, p_window: float = 0.15, p_target: int = 8) -> void:
	beat = maxf(p_beat, 0.05)
	window = clampf(p_window, 0.0, beat * 0.49)
	target = maxi(p_target, 1)


## When beat [param k] falls, in seconds from the start.
func beat_time(k: int) -> float:
	return beat * float(k + 1)


func is_done() -> bool:
	return hits >= target


## How far the walk to the next beat is, 0 just after a beat to 1 on it (for
## drawing the prompt).
func progress() -> float:
	var from: float = beat_time(next_beat - 1) if next_beat > 0 else 0.0
	return clampf((time - from) / beat, 0.0, 1.0)


## True while a press now would be on the beat.
func in_window() -> bool:
	return not is_done() and absf(time - beat_time(next_beat)) <= window + EPSILON


## [param delta] seconds pass. Returns the beats missed in them (their
## windows closed with no hit): one bone each.
func tick(delta: float) -> int:
	if is_done():
		return 0
	time += maxf(delta, 0.0)
	var missed: int = 0
	while time > beat_time(next_beat) + window + EPSILON:
		next_beat += 1
		misses += 1
		missed += 1
	return missed


## An Interact press now.
func press() -> Press:
	if is_done():
		return Press.OVER
	if in_window():
		hits += 1
		next_beat += 1
		return Press.DONE if is_done() else Press.HIT
	misses += 1
	return Press.MISS
