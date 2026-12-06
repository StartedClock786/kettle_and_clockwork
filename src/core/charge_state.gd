class_name ChargeState
extends RefCounted
## Hold-to-charge for a skill button (the Brute's Shockwave). Plan section 4.2.
##
## A charge starts on the tick the button goes down (a fresh press, and only
## when allowed). Every held tick, the press tick included, adds its delta.
## Letting go releases: held for at least [member charge_time] is CHARGED,
## anything shorter is a TAP. Holding longer than [member charge_time] keeps
## the full charge until release. Time is injected through [method update].

enum Release { NONE, TAP, CHARGED }

## Float slack so N ticks of 1/N s reach a full charge on the Nth tick.
const EPSILON: float = 0.000001

var charge_time: float = 0.8
## Seconds the current charge has been held. 0 while not charging.
var held_time: float = 0.0

var _charging: bool = false
var _was_held: bool = false


func _init(p_charge_time: float = 0.8) -> void:
	charge_time = p_charge_time


func is_charging() -> bool:
	return _charging


## True once the charge has been held for the full [member charge_time].
func is_full() -> bool:
	return _charging and held_time >= charge_time - EPSILON


## 0 when the charge starts, 1 at full charge. 0 while not charging.
func progress() -> float:
	if not _charging:
		return 0.0
	if charge_time <= 0.0:
		return 1.0
	return clampf(held_time / charge_time, 0.0, 1.0)


## Call once per tick with whether the button is held this tick.
## [param can_start] gates a new charge (for example, the skill is off
## cooldown). Returns what was released this tick, if anything.
func update(held: bool, delta: float, can_start: bool = true) -> Release:
	var pressed: bool = held and not _was_held
	_was_held = held
	if _charging:
		if held:
			held_time += delta
			return Release.NONE
		return release()
	if pressed and can_start:
		_charging = true
		held_time = delta
	return Release.NONE


## Ends the charge and reports what it was. NONE if not charging.
func release() -> Release:
	if not _charging:
		return Release.NONE
	var result: Release = Release.CHARGED if is_full() else Release.TAP
	cancel()
	return result


## Drops any charge without releasing it. A button still held afterwards needs
## to be let go and pressed again to start a new charge.
func cancel() -> void:
	_charging = false
	held_time = 0.0
