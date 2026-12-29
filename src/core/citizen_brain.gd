class_name CitizenBrain
extends RefCounted
## A citizen's mind (Slice 3 plan section 4.9). Pure: positions and time are
## passed in, a motion comes out.
##
## Wander: walks from waypoint to waypoint at [member wander_speed], pausing
## at each for [member pause_min] to [member pause_max] seconds, spread by a
## fixed sequence (no RNG), or for as long as that stop says
## ([member pauses]; 0 is a corner, walked round without stopping). Scatter: an awake enemy within
## [member scatter_radius], or a landed player attack that close
## ([method alarm]), sends it running straight away from the threat at
## [member scatter_speed] until it is out of that radius; after
## [member calm_time] seconds without a threat it rejoins its round where that
## is nearest. A waypoint it cannot get to is skipped ([constant STUCK_TIME]).
## Indoors ([member shelters]) nothing scares it, and it stays in until the
## street is clear. Every motion is clamped into [member area] (its district), so it
## never leaves it. Only a round marked for it leads into a second district
## ([member beyond]) and back, by one straight way across (the Grand Stair):
## wherever such a citizen has run to, it goes on with the part of its round on
## that side, and crosses only where the way across is. Ambient lines: [method try_line] allows one line per
## [member ambient_interval] seconds, in order, never while scattering.

enum State { WALK, PAUSE, SCATTER }

## Golden-ratio step that spreads the pauses evenly over their range.
const SPREAD_STEP: float = 0.6180339887
## A waypoint counts as reached this close (the last step lands on it).
const ARRIVE_EPSILON: float = 0.01
## Seconds without getting nearer to the waypoint (a wall in the way after
## running from a fight) before it goes on to the next one.
const STUCK_TIME: float = 1.0
## This close to its [member work_stop], and to its home after it, it waits
## for whoever is in the way.
const WORK_WAIT: float = 40.0
## How far a citizen with a round through two districts steps aside, px, when it
## cannot get on: it runs farther than the others, into doorways and behind
## houses that no stop of its round can be seen from.
const STEP_ASIDE: float = 60.0
## This close to the line of the way across, it is on the stair (which is
## 256 px wide).
const WAY_ACROSS: float = 72.0

var wander_speed: float = 50.0
var pause_min: float = 1.0
var pause_max: float = 3.0
var scatter_radius: float = 200.0
var scatter_speed: float = 140.0
var calm_time: float = 3.0
var ambient_interval: float = 20.0

## The district's rect (world space). Waypoints are clamped into it.
var area: Rect2 = Rect2()
## The second district its round leads into; no area for everyone else.
var beyond: Rect2 = Rect2()
var waypoints: Array[Vector2] = []
## Seconds to stay at each waypoint; below 0, or missing: the spread pause.
var pauses: Array[float] = []
## Which waypoints are indoors (missing: none).
var shelters: Array[bool] = []
## Shifts this citizen's pause sequence, so neighbours do not move in step.
var spread_seed: int = 0

var state: State = State.WALK
var target_index: int = 0
var pause_left: float = 0.0
var calm_left: float = 0.0
## Where the threat that sent it running was last seen.
var threat: Vector2 = Vector2.ZERO
## Waypoints reached so far (picks the next pause).
var visits: int = 0
## Seconds until it may say another ambient line (0 = it may).
var line_cooldown: float = 0.0
## A stop where it has work to do ([CitizenCatch]), or -1. While it is
## [member busy] there, the pause does not run out. Until the work is
## [member work_done] a fright sends it back to the stops up to that one,
## afterwards to those after it: it never goes home early, or out again full.
var work_stop: int = -1
var work_done: bool = false
var busy: bool = false
## The stop it must not miss on this side of its work, or -1: there is still
## something to do there (the eel lady's net, on its rack or to be hung up). A
## fright sends it back to the stops up to that one.
var errand: int = -1
## The stop its round leads across for, or -1. Until it was there
## ([member visited]) a fright sends it back on the way there, afterwards on the
## way home.
var visit_stop: int = -1
var visited: bool = false
## The next ambient line, as an index into the citizen's lines.
var next_line: int = 0

var _nearest: float = INF
var _stuck: float = 0.0
## Where it steps aside to; [constant Vector2.INF] when it does not.
var _aside: Vector2 = Vector2.INF
var _tries: int = 0


func _init(p_area: Rect2 = Rect2(), p_waypoints: Array[Vector2] = [], p_seed: int = 0,
		p_beyond: Rect2 = Rect2()) -> void:
	area = p_area
	beyond = p_beyond
	spread_seed = p_seed
	waypoints = []
	for w: Vector2 in p_waypoints:
		waypoints.append(clamp_point(w))


## Copies the live values from [param t] (read every tick, so F1 edits apply
## at once).
func configure(t: CitizenTuning) -> void:
	if t == null:
		return
	wander_speed = t.wander_speed
	pause_min = t.pause_min
	pause_max = t.pause_max
	scatter_radius = t.scatter_radius
	scatter_speed = t.scatter_speed
	calm_time = t.calm_time
	ambient_interval = t.ambient_interval


## [param p] moved inside [member area], or [member beyond] if that is nearer
## (unchanged when the area is empty).
func clamp_point(p: Vector2) -> Vector2:
	if area.size.x <= 0.0 or area.size.y <= 0.0:
		return p
	var home: Vector2 = p.clamp(area.position, area.end)
	if not beyond.has_area():
		return home
	var away: Vector2 = p.clamp(beyond.position, beyond.end)
	return home if p.distance_squared_to(home) <= p.distance_squared_to(away) else away


## The pause at the [param n]-th waypoint reached: between
## [member pause_min] and [member pause_max], spread by the golden ratio.
func pause_for(n: int) -> float:
	var f: float = fposmod(float(spread_seed + n) * SPREAD_STEP, 1.0)
	return pause_min + (pause_max - pause_min) * f


## Placed at [param pos] at the beginning: when that is its first stop and it
## is indoors, it is inside already, not on its way there.
func start_at(pos: Vector2) -> void:
	if not waypoints.is_empty() and not shelters.is_empty() and shelters[0] \
			and pos.distance_to(waypoints[0]) <= ARRIVE_EPSILON:
		target_index = 0
		_arrive()


## Goes on with its round after a while away: standing at stop [param index]
## for [param secs] more, or, with [param pausing] false, walking there.
func resume(index: int, pausing: bool, secs: float) -> void:
	_head_for(clampi(index, 0, maxi(waypoints.size() - 1, 0)))
	if pausing:
		state = State.PAUSE
		pause_left = secs


## Where it would go on with its round from [param pos] once it is calm.
func rejoin_target(pos: Vector2) -> int:
	return _rejoin_index(pos) if is_scattering() else target_index


## Standing at a stop of its round.
func is_pausing() -> bool:
	return state == State.PAUSE


## Inside the door its waypoint is at.
func is_sheltered() -> bool:
	return state == State.PAUSE and target_index < shelters.size() and shelters[target_index]


func is_scattering() -> bool:
	return state == State.SCATTER


## A threat at [param at] (a landed player attack, or an awake enemy seen):
## runs from it, and the calm countdown starts over.
func alarm(at: Vector2) -> void:
	threat = at
	state = State.SCATTER
	calm_left = calm_time


## Heard a landed player attack at [param at]: alarms only within
## [member scatter_radius] of [param pos]. Returns true when it alarmed.
func hear_hit(pos: Vector2, at: Vector2) -> bool:
	if is_sheltered() or pos.distance_to(at) > scatter_radius:
		return false
	alarm(at)
	return true


## One tick at [param pos]. [param enemies] are the positions of awake enemies
## (the caller filters out dormant, dead, leashed and sleeping ones). Returns
## the motion for this tick, already kept inside [member area].
func step(pos: Vector2, delta: float, enemies: Array[Vector2] = []) -> Vector2:
	line_cooldown = maxf(line_cooldown - delta, 0.0)
	var seen: int = _nearest_within(pos, enemies, scatter_radius)
	if seen >= 0:
		if is_sheltered():
			pause_left = maxf(pause_left, calm_time)
		else:
			alarm(enemies[seen])
	var motion := Vector2.ZERO
	match state:
		State.SCATTER:
			if seen < 0:
				calm_left -= delta
			if calm_left <= 0.0:
				_head_for(_rejoin_index(pos))
			elif pos.distance_to(threat) < scatter_radius:
				var away: Vector2 = pos - threat
				if away.is_zero_approx():
					away = Vector2.DOWN
				motion = away.normalized() * minf(scatter_speed * delta,
					scatter_radius - pos.distance_to(threat))
		State.PAUSE:
			if not busy:
				pause_left -= delta
			if pause_left <= 0.0:
				_go_on(_next_index())
		State.WALK:
			motion = _walk(pos, delta)
	return clamp_point(pos + motion) - pos


## Whether a player at [param player_distance] px hears a line now: within
## [param radius], not scattering, and the cooldown is over. Returns the line
## index to say (and starts the cooldown), or -1.
func try_line(player_distance: float, radius: float, line_count: int) -> int:
	if line_count <= 0 or line_cooldown > 0.0 or is_scattering() \
			or player_distance > radius:
		return -1
	var index: int = next_line % line_count
	next_line = (index + 1) % line_count
	line_cooldown = ambient_interval
	return index


func _walk(pos: Vector2, delta: float) -> Vector2:
	if waypoints.is_empty():
		return Vector2.ZERO
	target_index = clampi(target_index, 0, waypoints.size() - 1)
	if _aside.is_finite():
		return _step_aside(pos, delta)
	var to: Vector2 = waypoints[target_index] - pos
	var reach: float = wander_speed * delta
	if _pause_at(target_index) == 0.0 and waypoints.size() > 1 and to.length() <= reach:
		# A corner: round it in the same tick, without standing still.
		_go_on(_next_index())
		return to + (waypoints[target_index] - pos - to).limit_length(reach - to.length())
	if to.length() <= ARRIVE_EPSILON:
		_arrive()
		return Vector2.ZERO
	if to.length() < _nearest - ARRIVE_EPSILON:
		_nearest = to.length()
		_stuck = 0.0
	else:
		_stuck += delta
		var must: bool = work_stop >= 0 and (target_index in [work_stop, errand, 0])
		if _stuck >= STUCK_TIME and target_index == visit_stop and to.length() <= WORK_WAIT:
			_arrive()  # somebody stands on its spot: it waits beside them
			return Vector2.ZERO
		if _stuck >= STUCK_TIME and not (must and to.length() <= WORK_WAIT):
			if target_index == work_stop:
				work_done = true  # no way there: it gives up for this round
			_give_way(pos, to)
			return Vector2.ZERO
	return to.limit_length(reach)


## It cannot get on: the next waypoint, then. With a round through two
## districts it steps aside first and tries again, another way each time.
func _give_way(pos: Vector2, to: Vector2) -> void:
	if not beyond.has_area():
		_go_on(_next_index())
		return
	_tries += 1
	if _tries % 2 == 0:
		_go_on(_next_index_here(pos))
		return
	var ahead: Vector2 = Vector2(signf(to.x), 0.0) if absf(to.x) > absf(to.y) else Vector2(0.0, signf(to.y))
	var turns: Array[float] = [PI / 2.0, -PI / 2.0, PI, 0.0]
	_head_for(target_index)
	_aside = clamp_point(pos + ahead.rotated(turns[(_tries / 2) % 4]) * STEP_ASIDE)


func _step_aside(pos: Vector2, delta: float) -> Vector2:
	var to: Vector2 = _aside - pos
	if to.length() < _nearest - ARRIVE_EPSILON:
		_nearest = to.length()
		_stuck = 0.0
	else:
		_stuck += delta
	if to.length() <= ARRIVE_EPSILON or _stuck >= STUCK_TIME:
		_head_for(target_index)
		return Vector2.ZERO
	return to.limit_length(wander_speed * delta)


func _arrive() -> void:
	state = State.PAUSE
	pause_left = _pause_at(target_index)
	if pause_left < 0.0:
		pause_left = pause_for(visits)
	visits += 1


func _pause_at(index: int) -> float:
	return pauses[index] if index < pauses.size() else -1.0


## On to stop [param index] from the one it was at or gave up.
func _go_on(index: int) -> void:
	if target_index == visit_stop:
		visited = true
	elif target_index == 0:
		visited = false
	_head_for(index)


func _head_for(index: int) -> void:
	state = State.WALK
	target_index = index
	_nearest = INF
	_stuck = 0.0
	_aside = Vector2.INF


## The waypoint at the end of the leg of its round that is nearest to
## [param pos], on this side of its work or its visit. With a round through two
## districts, only a leg it can get to from where it is ([method _end_from]).
func _rejoin_index(pos: Vector2) -> int:
	var best: int = target_index
	var best_d: float = INF
	for i: int in waypoints.size():
		if work_stop >= 0 and work_done == (i >= 1 and i <= work_stop):
			continue
		if errand >= 0 and (i == 0 or i > errand):
			continue
		if visit_stop >= 0 and visited == (i >= 1 and i <= visit_stop):
			continue
		var end: int = _end_from(pos, i)
		if end < 0:
			continue
		var from: Vector2 = waypoints[posmod(i - 1, waypoints.size())]
		var d: float = pos.distance_to(Geometry2D.get_closest_point_to_segment(pos, from, waypoints[i]))
		if d < best_d:
			best_d = d
			best = end
	return best


## Where to walk from [param pos] to go on with the leg to waypoint
## [param i]: to its end, or, when that is across and it is not on the way
## there, to where the way across begins. -1 when the leg is all on the other
## side.
func _end_from(pos: Vector2, i: int) -> int:
	if not beyond.has_area() or _is_beyond(waypoints[i]) == _is_beyond(pos):
		return i
	var before: int = posmod(i - 1, waypoints.size())
	if _is_beyond(waypoints[before]) != _is_beyond(pos):
		return -1
	var on_it: Vector2 = Geometry2D.get_closest_point_to_segment(pos, waypoints[before], waypoints[i])
	return i if pos.distance_to(on_it) <= WAY_ACROSS else before


func _is_beyond(p: Vector2) -> bool:
	return beyond.has_point(p)


func _next_index() -> int:
	if waypoints.is_empty():
		return 0
	return (target_index + 1) % waypoints.size()


## The next waypoint on the same side as [param pos]: when it cannot get on, it
## tries that side's others in turn and never walks into the wall between.
func _next_index_here(pos: Vector2) -> int:
	for k: int in range(1, waypoints.size()):
		var i: int = (target_index + k) % waypoints.size()
		if _is_beyond(waypoints[i]) == _is_beyond(pos):
			return i
	return _next_index()


static func _nearest_within(pos: Vector2, points: Array[Vector2], radius: float) -> int:
	var best: int = -1
	var best_d: float = radius
	for i: int in points.size():
		var d: float = pos.distance_to(points[i])
		if d <= best_d:
			best_d = d
			best = i
	return best
