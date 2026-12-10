class_name ClusterState
extends RefCounted
## Pure state of one encounter cluster (plan section 4.4): a named group that
## aggros as a whole and is cleared once all its members are dead.
##
## Aggro happens when any living member notices a player (within the aggro
## radius, inclusive) or when any member takes damage. Once aggroed, a cluster
## stays aggroed until [method reset]. [signal cleared] fires exactly once per
## arming; [method reset] re-arms it with a fresh member count.

## Emitted once when the cluster wakes up.
signal aggroed
## Emitted once when the last living member dies.
signal cleared
## Emitted when an awake cluster goes dormant again (every living member
## leashed home).
signal slept

var member_count: int = 0
var alive_count: int = 0
var is_aggroed: bool = false
var is_cleared: bool = false


func _init(count: int) -> void:
	reset(count)


## Re-arms the cluster: every member alive again, dormant, not cleared.
func reset(count: int = member_count) -> void:
	member_count = maxi(count, 0)
	alive_count = member_count
	is_aggroed = false
	is_cleared = false


## Puts the cluster straight into the cleared state without emitting
## anything: no member alive, not aggroed. Used when a region loads a cluster
## the party already cleared since the last rest (Slice 2 plan section 4.1),
## so nothing is counted, dropped or paid twice. [method reset] re-arms it.
func set_cleared() -> void:
	alive_count = 0
	is_aggroed = false
	is_cleared = true


## Wakes the whole cluster. Does nothing if it is already awake or cleared.
func aggro() -> void:
	if is_aggroed or is_cleared:
		return
	is_aggroed = true
	aggroed.emit()


## Every living member leashed home (Slice 3 section 2): the cluster is
## dormant again and can be woken normally. Emits [signal slept] once; does
## nothing while it is not awake or once it is cleared.
func go_dormant() -> void:
	if not is_aggroed or is_cleared:
		return
	is_aggroed = false
	slept.emit()


## Checks whether any living member is within [param radius] of any player
## (inclusive), and aggros if so. Returns true when the cluster is aggroed
## after the check.
func notice(member_positions: Array[Vector2], player_positions: Array[Vector2], radius: float) -> bool:
	if not is_aggroed and any_within(member_positions, player_positions, radius):
		aggro()
	return is_aggroed


## A member took damage: the whole cluster aggros.
func on_member_damaged() -> void:
	aggro()


## A member died. Emits [signal cleared] once, when the last one goes.
func on_member_died() -> void:
	if is_cleared or alive_count <= 0:
		return
	alive_count -= 1
	if alive_count == 0:
		is_cleared = true
		cleared.emit()


## True when some point of [param a] is within [param radius] of some point of
## [param b] (inclusive).
static func any_within(a: Array[Vector2], b: Array[Vector2], radius: float) -> bool:
	var r2: float = radius * radius
	for p: Vector2 in a:
		for q: Vector2 in b:
			if p.distance_squared_to(q) <= r2:
				return true
	return false


## Distance from [param point] to the nearest of [param positions], or INF
## when there are none. The same per-member measure as [method any_within]:
## [code]any_within(positions, [point], r)[/code] is true exactly when this
## is at most [code]r[/code].
static func nearest_distance(positions: Array[Vector2], point: Vector2) -> float:
	var best: float = INF
	for p: Vector2 in positions:
		best = minf(best, p.distance_squared_to(point))
	return sqrt(best) if best < INF else INF
