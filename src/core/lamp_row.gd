class_name LampRow
extends RefCounted
## The lamp row of *Light Tax* (Slice 4 plan section 4.8 quest 7): the 8
## lamp-posts along Baker's Row, lit by (prototype) flares while the quest's
## lamps stage runs, snuffed again by Lamp Wardens. Pure rules: which lamps
## are lit (a bit mask, saved as a counter), lighting and snuffing, which
## lamp a Warden makes for, and when a snuff is done.
##
## - A lamp lights once (lighting a lit lamp changes nothing).
## - Only a Warden snuffs a lamp, so a snuff needs a Warden standing: once
##   every Warden is down the lamps stay lit ([method stays_lit]).
## - The row is lit when all [constant COUNT] lamps burn at once.
## - A Warden walks to the **nearest lit lamp** (ties go to the lower
##   index) and snuffs it after [member QuestMinigameTuning.warden_snuff_time]
##   seconds beside it.

## Lamp-posts in the row.
const COUNT: int = 8
## Every lamp lit.
const FULL: int = (1 << COUNT) - 1
## Snuff times within this of the snuff time count as reaching it (ticks of
## 1/60 s add up to a little less).
const TIME_EPSILON: float = 0.0001


## True when lamp [param i] is lit in [param mask].
static func is_lit(mask: int, i: int) -> bool:
	return i >= 0 and i < COUNT and (mask >> i) & 1 == 1


## [param mask] with lamp [param i] lit.
static func light(mask: int, i: int) -> int:
	if i < 0 or i >= COUNT:
		return mask
	return mask | (1 << i)


## [param mask] with lamp [param i] snuffed, if a Warden is standing
## ([param wardens_left] above 0); otherwise unchanged.
static func snuff(mask: int, i: int, wardens_left: int) -> int:
	if i < 0 or i >= COUNT or stays_lit(wardens_left):
		return mask
	return mask & ~(1 << i)


## Lamps lit in [param mask].
static func lit_count(mask: int) -> int:
	var n: int = 0
	for i: int in COUNT:
		if is_lit(mask, i):
			n += 1
	return n


## True when every lamp is lit.
static func all_lit(mask: int) -> bool:
	return mask & FULL == FULL


## True once no Warden is standing: nothing can snuff a lamp.
static func stays_lit(wardens_left: int) -> bool:
	return wardens_left <= 0


## The lit lamp nearest [param from] among [param positions] (index =
## lamp), or -1 when none is lit. Ties go to the lower index.
static func nearest_lit(from: Vector2, positions: Array[Vector2], mask: int) -> int:
	var best: int = -1
	var best_d: float = INF
	for i: int in mini(positions.size(), COUNT):
		if not is_lit(mask, i):
			continue
		var d: float = from.distance_squared_to(positions[i])
		if d < best_d:
			best_d = d
			best = i
	return best


## True when a Warden that has stood [param progress] seconds by a lit lamp
## has snuffed it ([param snuff_time] is the tuning's).
static func snuff_done(progress: float, snuff_time: float) -> bool:
	return progress >= snuff_time - TIME_EPSILON
