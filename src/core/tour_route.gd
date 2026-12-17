class_name TourRoute
extends RefCounted
## *The Glorious Heritage Tour*'s rules (Slice 4 plan section 4.8 quest 6;
## Side Quests doc, Side Quest 5). Two parts, both pure (no scene tree):
##
## - **The stops.** The tour has [constant STOP_COUNT] stops in a fixed
##   order. Two saved counters say how far it is: the plaques chalked (the
##   stage's COUNT) and the exhibits inspected. The current stop is the
##   number of plaques chalked. At the current stop the exhibit is
##   inspected first (the truth shows), then its plaque can be chalked;
##   a plaque before its exhibit is refused, and every other stop is shut.
## - **The walk.** Dossie follows a path of waypoints at a speed, and waits
##   (does not move) while the nearest player is farther than the wait
##   distance; she resumes as soon as one is back within it. One instance
##   is one leg of her walk; [method step] is one tick.

## The tour's stops: Founders' Fountain, the Hall of Smiles, the Guest Wing,
## the Tax Lord's First Coin.
const STOP_COUNT: int = 4

## What Interact on a plaque does.
enum Plaque {
	## The tour is not at this stop (or not running): the plaque reads as
	## it always has, or as chalked.
	SHUT,
	## This stop is current but its exhibit has not been inspected.
	NEED_EXHIBIT,
	## This stop is current and its exhibit inspected: chalk it.
	CHALK,
}

## The waypoints of this leg, in order.
var path: PackedVector2Array = PackedVector2Array()
## The waypoint walked toward next ([code]path.size()[/code] once arrived).
var next_index: int = 0
## Where the walker stands now.
var position: Vector2 = Vector2.ZERO
## True during the last [method step] if the walker waited for a player.
var waiting: bool = false


## A leg along [param p_path], standing at its first point.
func _init(p_path: PackedVector2Array = PackedVector2Array()) -> void:
	path = p_path
	next_index = 1 if path.size() > 1 else path.size()
	position = path[0] if not path.is_empty() else Vector2.ZERO


## True once the walker stands at the leg's last point.
func arrived() -> bool:
	return next_index >= path.size()


## The leg's last point (where it ends).
func end() -> Vector2:
	return path[path.size() - 1] if not path.is_empty() else position


## One tick of [param delta] seconds at [param speed] px/s. While
## [param nearest_distance] (from the walker to the nearest player) is
## beyond [param wait_distance] the walker waits: it does not move. Returns
## the new position.
func step(delta: float, nearest_distance: float, speed: float, wait_distance: float) -> Vector2:
	waiting = false
	if arrived():
		return position
	if nearest_distance > wait_distance:
		waiting = true
		return position
	var budget: float = maxf(speed, 0.0) * maxf(delta, 0.0)
	while budget > 0.0 and not arrived():
		var to: Vector2 = path[next_index]
		var d: float = position.distance_to(to)
		if d <= budget:
			position = to
			budget -= d
			next_index += 1
		else:
			position = position.move_toward(to, budget)
			budget = 0.0
	return position


# --- the stops ---

## The current stop for [param plaques] chalked: 0 to [constant STOP_COUNT]
## - 1, or -1 once every plaque is chalked.
static func current_stop(plaques: int) -> int:
	if plaques < 0:
		return 0
	return plaques if plaques < STOP_COUNT else -1


## True when the exhibit of [param stop] can be inspected now: the tour
## runs ([param running]), [param stop] is the current stop and its
## exhibit has not been inspected yet.
static func can_inspect(stop: int, exhibits: int, plaques: int, running: bool) -> bool:
	return running and stop >= 0 and stop == current_stop(plaques) and exhibits <= plaques


## What Interact on the plaque of [param stop] does now.
static func plaque(stop: int, exhibits: int, plaques: int, running: bool) -> Plaque:
	if not running or stop < 0 or stop != current_stop(plaques):
		return Plaque.SHUT
	return Plaque.CHALK if exhibits > plaques else Plaque.NEED_EXHIBIT


## True once the plaque of [param stop] carries the chalk.
static func is_chalked(stop: int, plaques: int) -> bool:
	return stop >= 0 and stop < plaques
