class_name PebbleShow
extends RefCounted
## Ambrose's pebble test (*Just One Small Favour*, Part 1, "An Average
## Pebble"; Slice 4 plan section 4.8 quest 11). Four pebbles, each shown to
## him once. He refuses the first three shown ("Far too ambitious."), then,
## at the fourth, accepts the **first** pebble shown, whichever one is held
## out to him.
##
## The state is two whole numbers, so the save can keep them as counters:
## [member mask] (bit n = pebble n shown) and [member first] (the index of
## the first pebble shown, -1 before any).
##
## Pure logic (src/core).

## The number of pebbles (and of shows).
const COUNT: int = 4
## Shows refused before he accepts.
const REFUSALS: int = 3

## What a show did.
enum Result {
	REFUSED,   ## one of the first three: "Far too ambitious."
	ACCEPTED,  ## the fourth: he takes the first one shown
	ALREADY,   ## that pebble was shown before; nothing changes
	NONE,      ## no such pebble, or every pebble shown; nothing changes
}

var mask: int = 0
var first: int = -1


func _init(p_mask: int = 0, p_first: int = -1) -> void:
	mask = p_mask & ((1 << COUNT) - 1)
	first = p_first if p_first >= 0 and p_first < COUNT and is_shown(p_first) else -1


func is_shown(which: int) -> bool:
	return which >= 0 and which < COUNT and mask & (1 << which) != 0


## How many pebbles have been shown.
func shown() -> int:
	var n: int = 0
	for i: int in COUNT:
		if mask & (1 << i) != 0:
			n += 1
	return n


## True once he has accepted one (every pebble shown).
func is_accepted() -> bool:
	return shown() >= COUNT


## The pebble he accepted (the first shown), or -1 before he has.
func accepted() -> int:
	return first if is_accepted() else -1


## The lowest pebble in [param held] (one bool per pebble) not shown yet,
## or -1: the one a player holds out next.
func next_to_show(held: Array[bool]) -> int:
	for i: int in mini(COUNT, held.size()):
		if held[i] and not is_shown(i):
			return i
	return -1


## Shows pebble [param which]. The first three shows are refused; the
## fourth is accepted (and [method accepted] is the first one shown).
func show(which: int) -> Result:
	if which < 0 or which >= COUNT or is_accepted():
		return Result.NONE
	if is_shown(which):
		return Result.ALREADY
	mask |= 1 << which
	if first < 0:
		first = which
	return Result.ACCEPTED if is_accepted() else Result.REFUSED
