class_name ChallengeRules
extends RefCounted
## One mini challenge on one cluster (Slice 2 plan section 4.5). Pure.
##
## Three templates:
## - [constant Template.TIME_LIMIT]: the timer starts at cluster aggro; it
##   fails if [member seconds] run out before the cluster is cleared (a clear
##   at exactly [member seconds] still succeeds).
## - [constant Template.HERO_ONLY]: from aggro until cleared, at least one
##   player must have [member hero_id] active at every moment. In 1P that is
##   "the active hero is [member hero_id] at aggro and never anything else
##   after"; an auto-tag counts. In 2P one player holding it is enough
##   (Design Decision Log, Thread 1, decision 5).
## - [constant Template.NO_DAMAGE]: fails when the party takes any damage
##   after aggro (the caller reports only damage actually applied, so hits
##   absorbed by invulnerability never reach here).
##
## Any template also fails on a wipe while running.
##
## States: IDLE -> ARMED (notice seen) -> RUNNING (aggro) -> SUCCEEDED or
## FAILED. Aggro also starts a challenge whose notice was never seen (IDLE ->
## RUNNING), so a cluster woken from afar is still audited. SUCCEEDED is
## final for the save (the caller saves it as completed); FAILED lasts until
## [method reset] (a Campfire rest).

enum Template { TIME_LIMIT, HERO_ONLY, NO_DAMAGE }
enum State { IDLE, ARMED, RUNNING, SUCCEEDED, FAILED }

## Emitted on every state change.
signal state_changed(state: State)
## Emitted once when the challenge is won.
signal succeeded
## Emitted once when the challenge is lost.
signal failed

var template: Template = Template.TIME_LIMIT
## TIME_LIMIT: seconds from aggro to clear.
var seconds: float = 0.0
## HERO_ONLY: the hero that must be active.
var hero_id: StringName = &""

var state: State = State.IDLE
## Seconds since aggro (counts while RUNNING).
var elapsed: float = 0.0


func _init(p_template: Template = Template.TIME_LIMIT, p_seconds: float = 0.0,
		p_hero_id: StringName = &"") -> void:
	template = p_template
	seconds = p_seconds
	hero_id = p_hero_id


static func time_limit(p_seconds: float) -> ChallengeRules:
	return ChallengeRules.new(Template.TIME_LIMIT, p_seconds)


static func hero_only(p_hero_id: StringName) -> ChallengeRules:
	return ChallengeRules.new(Template.HERO_ONLY, 0.0, p_hero_id)


static func no_damage() -> ChallengeRules:
	return ChallengeRules.new(Template.NO_DAMAGE)


func is_running() -> bool:
	return state == State.RUNNING


## True once the challenge is over (won or lost).
func is_over() -> bool:
	return state == State.SUCCEEDED or state == State.FAILED


## True while the Audit Notice may show: not started, not over.
func notice_allowed() -> bool:
	return state == State.IDLE or state == State.ARMED


## TIME_LIMIT: seconds left (never below 0). Other templates: INF.
func remaining() -> float:
	if template != Template.TIME_LIMIT:
		return INF
	return maxf(seconds - elapsed, 0.0)


## The notice was seen: IDLE -> ARMED. Returns true if it changed.
func arm() -> bool:
	if state != State.IDLE:
		return false
	_enter(State.ARMED)
	return true


## The cluster aggroed. [param active_heroes] is the active hero of every
## player at that moment. Starts the timer; HERO_ONLY fails at once if no
## player holds the hero. Returns true if the challenge started.
func start(active_heroes: Array[StringName] = []) -> bool:
	if not notice_allowed():
		return false
	elapsed = 0.0
	_enter(State.RUNNING)
	if template == Template.HERO_ONLY:
		observe_heroes(active_heroes)
	return true


## Advances the timer by [param delta]. TIME_LIMIT fails once more than
## [member seconds] have passed since aggro.
func tick(delta: float) -> void:
	if state != State.RUNNING:
		return
	elapsed += delta
	if template == Template.TIME_LIMIT and elapsed > seconds + 1e-6:
		_fail()


## The active heroes changed or are re-checked ([param active_heroes]: one
## entry per player). HERO_ONLY fails the moment none of them is
## [member hero_id].
func observe_heroes(active_heroes: Array[StringName]) -> void:
	if state != State.RUNNING or template != Template.HERO_ONLY:
		return
	if not active_heroes.has(hero_id):
		_fail()


## The party took [param amount] damage (already past invulnerability).
## NO_DAMAGE fails on any positive amount.
func on_damage(amount: float) -> void:
	if state != State.RUNNING or template != Template.NO_DAMAGE:
		return
	if amount > 0.0:
		_fail()


## A player's party wiped: any running challenge fails.
func on_wipe() -> void:
	if state == State.RUNNING:
		_fail()


## The party left the region while the challenge was running: it fails, the
## same as giving up (only a rest re-arms it).
func on_abandon() -> void:
	if state == State.RUNNING:
		_fail()


## Every member of the cluster leashed home and it went dormant again
## (Slice 3 section 2): a running challenge fails (VOID).
func on_cluster_slept() -> void:
	if state == State.RUNNING:
		_fail()


## The cluster was cleared. A running challenge succeeds (TIME_LIMIT only
## if the time has not run out). Returns true if it succeeded now.
func on_cleared() -> bool:
	if state != State.RUNNING:
		return false
	if template == Template.TIME_LIMIT and elapsed > seconds + 1e-6:
		_fail()
		return false
	_enter(State.SUCCEEDED)
	succeeded.emit()
	return true


## Marks the challenge as failed without a running attempt (a failure
## already recorded this session, restored on entering the region).
func mark_failed() -> void:
	if state != State.SUCCEEDED:
		elapsed = 0.0
		_enter(State.FAILED)


## Marks the challenge as won without a running attempt (completed in the
## save, restored on entering the region).
func mark_completed() -> void:
	elapsed = 0.0
	_enter(State.SUCCEEDED)


## A Campfire rest: a challenge that is not completed goes back to IDLE (a
## failed one becomes retryable). A completed one stays completed.
func reset() -> void:
	if state == State.SUCCEEDED:
		return
	elapsed = 0.0
	_enter(State.IDLE)


func _fail() -> void:
	_enter(State.FAILED)
	failed.emit()


func _enter(next: State) -> void:
	if state == next:
		return
	state = next
	state_changed.emit(state)
