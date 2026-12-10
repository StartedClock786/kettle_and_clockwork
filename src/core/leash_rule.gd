class_name LeashRule
extends RefCounted
## The leash (Slice 3 sections 2 and 4.6): an awake enemy farther than the
## leash radius ([member GlobalTuning.leash_radius], 900 px) from its home
## gives up and walks home. Pure: the enemy asks [method is_beyond], then
## [method start]s the walk and feeds [method step] each tick until
## [member returning] goes false.

## True from [method start] until the walker reaches [member home].
var returning: bool = false
## Where the walk ends (world space).
var home: Vector2 = Vector2.ZERO
## How long the walk has been blocked (a wall in the straight line home).
var stuck_time: float = 0.0

## Blocked this long, the walker is put home (there is no pathfinding).
const STUCK_LIMIT: float = 1.0
## A new closest distance must beat the old one by this much (px).
const PROGRESS_STEP: float = 0.5

var _closest: float = INF


## True when [param pos] is farther than [param radius] from [param home_point]
## (exactly at the radius does not leash).
static func is_beyond(pos: Vector2, home_point: Vector2, radius: float) -> bool:
	return pos.distance_squared_to(home_point) > radius * radius


## Starts the walk home to [param home_point].
func start(home_point: Vector2) -> void:
	home = home_point
	returning = true
	stuck_time = 0.0
	_closest = INF


## After a tick that ended at [param pos]: a walk that has not come at
## least [constant PROGRESS_STEP] px closer to home than ever before for
## [constant STUCK_LIMIT] seconds (blocked by a wall, or sliding back and
## forth round another body) ends at home. Returns true when it did (the
## caller puts the walker home).
func report(pos: Vector2, delta: float) -> bool:
	if not returning:
		return false
	var d: float = pos.distance_to(home)
	if d < _closest - PROGRESS_STEP:
		_closest = d
		stuck_time = 0.0
	else:
		stuck_time += delta
	if stuck_time >= STUCK_LIMIT:
		returning = false
		return true
	return false


## Stops a walk without arriving (a reset or death).
func cancel() -> void:
	returning = false


## The motion for one tick from [param pos] at [param speed] px/s: straight
## at home, never past it. Reaching home ends the walk.
func step(pos: Vector2, speed: float, delta: float) -> Vector2:
	if not returning:
		return Vector2.ZERO
	var to_home: Vector2 = home - pos
	var reach: float = maxf(speed, 0.0) * delta
	if to_home.length() <= reach:
		returning = false
		return to_home
	return to_home.normalized() * reach
