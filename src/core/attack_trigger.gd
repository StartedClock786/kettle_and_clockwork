class_name AttackTrigger
extends RefCounted
## One press = one basic attack (Slice 2 plan section 4.10). Pure.
##
## Feed it the attack button level every tick with [method update]. It fires
## on the press edge only, never while the button is merely held. The gap
## between attacks is the hero's attack cooldown, which the caller owns and
## passes in as [param gap_remaining] (0 = ready). A press made while at most
## [param buffer] seconds of the gap are left is remembered and fires on the
## first tick the gap is over; a press earlier than that is ignored, so
## mashing is never faster than clean timing.

## Slack so a press exactly at the buffer edge counts as inside it.
const EPSILON: float = 0.000001

var _was_held: bool = false
var _buffered: bool = false


## Returns true when the attack should start this tick. [param can_fire] is
## false while the hero cannot attack for another reason (the Brute while
## charging or mid-punch): a press then is ignored, and a buffered press that
## comes due then is dropped.
func update(held: bool, gap_remaining: float, buffer: float, can_fire: bool = true) -> bool:
	var pressed: bool = held and not _was_held
	_was_held = held
	var ready: bool = gap_remaining <= 0.0
	if pressed:
		if ready:
			_buffered = false
			return can_fire
		if gap_remaining <= buffer + EPSILON:
			_buffered = true
		return false
	if _buffered and ready:
		_buffered = false
		return can_fire
	return false


## True while a press is waiting for the gap to end.
func is_buffered() -> bool:
	return _buffered


## Forgets a buffered press (swap, auto-tag, rest, wipe). A button still held
## afterwards does not count as a new press; it must be released first.
func clear() -> void:
	_buffered = false
	_was_held = true
