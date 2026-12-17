class_name BrassShieldGuard
extends Shielded
## The Brass Shield-Guard (Slice 4 plan section 4.9): a quest enemy on the
## Shielded base (Shielded stats and matchups), sent to stop *The Glorious
## Heritage Tour*'s "vandalism". Three come from the next street after each
## chalked plaque ([TourProp]). Its twist:
##
## - it **walks only toward the last chalked plaque** ([member goal]), never
##   after a player, and stops within [constant GOAL_RADIUS] of it (to scrub
##   at it; the chalk never comes off: no fail states);
## - it **always faces the nearest player**: its shield snaps round to them
##   every tick instead of turning at the Shielded's rate, so the way past
##   it is a partner or a broken shield, not a quick step round.
##
## It still strikes any player in its attack range, like any Shielded.
## Dossie is never its target (it only ever picks players).

## It stops this close to its plaque.
const GOAL_RADIUS: float = 40.0

## The plaque it walks to (world space); [constant Vector2.INF] for none
## (it stands).
var goal: Vector2 = Vector2.INF


func step(delta: float) -> void:
	super.step(delta)
	if not alive:
		return
	var to: Vector2 = target.global_position - global_position if target != null else Vector2.ZERO
	if not to.is_zero_approx():
		shield.facing = to.normalized()
		if cycle.state == MeleeCycle.State.CHASE:
			facing = to.normalized()


## True once it stands at its plaque.
func at_goal() -> bool:
	return goal != Vector2.INF and global_position.distance_to(goal) <= GOAL_RADIUS


func _walk_motion(delta: float, _can_attack: bool) -> Vector2:
	if goal == Vector2.INF or at_goal():
		return Vector2.ZERO
	var to: Vector2 = goal - global_position
	var d: float = to.length()
	var stepped: float = minf(stats.move_speed * delta, d - GOAL_RADIUS * 0.5)
	return to / d * maxf(stepped, 0.0)


func _body_color() -> Color:
	return Color(0.8, 0.64, 0.28)


func _draw() -> void:
	super._draw()
	if not alive:
		return
	# Placeholder: a brass helmet crest and a scrubbing brush on its belt.
	var b: Vector2 = _body_offset()
	draw_line(b + Vector2(-5, -15), b + Vector2(5, -15), Color(0.95, 0.8, 0.35), 3.0)
	draw_rect(Rect2(b.x - 12, b.y + 2, 7, 4), Color(0.45, 0.3, 0.15))
