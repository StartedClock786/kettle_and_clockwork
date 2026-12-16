class_name FlareRules
extends RefCounted
## The Flare Round (Slice 4 plan sections 2 and 4.6), the Gunslinger's Fan
## Volley master. Pure rules: the hold-E split, who the burst reaches and
## scares, and which way a scared enemy runs.
##
## **The hold-E split.** Before the Flare Round is owned, E fires Fan Volley
## on the press, as in Slice 2. Once owned, a press starts a hold: releasing
## it before [member FlareTuning.flare_hold] (0.5 s) fires Fan Volley, at or
## past it fires the flare, both on the release. Both share the 7.0 s
## signature cooldown; the kit checks readiness when this says to fire.
##
## An instance keeps one rig's hold; [method update] runs once per tick with
## the E button's state and the tick's length. The hold counts the time
## after the press tick, so a press and a release [param flare_hold] seconds
## of ticks later fire the flare.

enum Fire { NONE, VOLLEY, FLARE }

## Hold times within this of [member FlareTuning.flare_hold] count as
## reaching it (ticks of 1/60 s add up to a little less).
const HOLD_EPSILON: float = 0.0001

## True while E is held after a press that started a hold.
var holding: bool = false
## Seconds E has been held since the press.
var held_time: float = 0.0
var _was_held: bool = false


## One tick: [param held] is E now, [param delta] the tick's length. Returns
## what to fire now (NONE most ticks).
func update(held: bool, delta: float, owns_flare: bool, flare_hold: float) -> Fire:
	var pressed: bool = held and not _was_held
	var released: bool = not held and _was_held
	_was_held = held
	if not owns_flare:
		holding = false
		held_time = 0.0
		return Fire.VOLLEY if pressed else Fire.NONE
	if pressed:
		holding = true
		held_time = 0.0
		return Fire.NONE
	if holding and held:
		held_time += delta
		return Fire.NONE
	if holding and released:
		holding = false
		return release_fire(held_time, flare_hold)
	return Fire.NONE


## Forgets the hold (a hero swap): a held E fires nothing on release, and
## the next press starts afresh.
func cancel() -> void:
	holding = false
	held_time = 0.0
	_was_held = true


## What a release after [param hold] seconds fires (owned Flare Round).
static func release_fire(hold: float, flare_hold: float) -> Fire:
	return Fire.FLARE if hold >= flare_hold - HOLD_EPSILON else Fire.VOLLEY


## True when [param pos] is inside a burst of [param radius] at [param center].
static func in_burst(center: Vector2, pos: Vector2, radius: float) -> bool:
	return center.distance_to(pos) <= radius


## True when a burst scares an enemy: alive, and not a boss or mini-boss.
static func scares(alive: bool, immune: bool) -> bool:
	return alive and not immune


## The way a scared enemy at [param pos] runs: straight away from the burst
## at [param center] (to the right when it stands on the burst point).
static func flee_dir(center: Vector2, pos: Vector2) -> Vector2:
	var away: Vector2 = pos - center
	return Vector2.RIGHT if away.is_zero_approx() else away.normalized()


## Where a flare fired from [param origin] along [param dir] bursts when it
## meets nothing: at full range.
static func range_end(origin: Vector2, dir: Vector2, max_range: float) -> Vector2:
	return origin + dir.normalized() * max_range
