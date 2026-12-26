class_name HousePosts
extends RefCounted
## The four posts that hold up the Toll House (Slice 4.5 plan chunk 6; Side
## Quests doc, Citadel Side Quest 11, stage 3). They fall in order. The first
## three take only their own soldier's attack; the last takes one from each of
## the three. Nothing a hero does is an input here: heroes can't break the
## house. Pure logic.

enum Result { IGNORED, CRACKED, FELL }

const COUNT: int = 4
const LAST: int = 3
## Every soldier's bit: the last post's work done.
const ALL_KINDS: int = (1 << ChaseRules.KIND_COUNT) - 1

## Posts down so far; the next to fall has this index.
var fallen: int = 0
## Hits the current post has taken (the first three).
var hits: int = 0
## Which soldiers have hit the last post (bit n = soldier kind n).
var last_mask: int = 0


func _init(p_fallen: int = 0, p_last_mask: int = 0) -> void:
	fallen = clampi(p_fallen, 0, COUNT)
	last_mask = p_last_mask & ALL_KINDS


## The post to fall next, or -1 when all are down.
func current() -> int:
	return fallen if fallen < COUNT else -1


func is_standing(post: int) -> bool:
	return post >= fallen and post < COUNT


## True while soldier [param kind] is needed at the current post.
func needs(kind: int) -> bool:
	if kind < 0 or kind >= ChaseRules.KIND_COUNT or current() < 0:
		return false
	return current() == LAST or current() == kind


## Soldier [param kind]'s attack reached post [param post], which takes
## [param hits_needed] of them (the last takes one from each soldier).
func take(post: int, kind: int, hits_needed: int = 1) -> Result:
	if post != current() or not needs(kind):
		return Result.IGNORED
	if post == LAST:
		if last_mask & (1 << kind) != 0:
			return Result.IGNORED
		last_mask |= 1 << kind
		if last_mask != ALL_KINDS:
			return Result.CRACKED
	else:
		hits += 1
		if hits < hits_needed:
			return Result.CRACKED
	fallen += 1
	hits = 0
	return Result.FELL


## True when an attack at [param point] with [param radius] reaches a post at
## [param post_at] of [param post_radius], give or take [param margin].
static func reaches(point: Vector2, radius: float, post_at: Vector2, post_radius: float,
		margin: float) -> bool:
	return point.distance_to(post_at) <= radius + post_radius + margin
