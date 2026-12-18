class_name BrassbottomCycle
extends RefCounted
## Sir Brassbottom's rhythm (Slice 4 plan section 4.9): chop, cleave,
## cleave, repeat. Pure rules for when he winds up, strikes, sticks and
## staggers; his scene ([SirBrassbottom]) turns the strikes into hits.
##
## - **Chase** until the next attack's target is in reach
##   ([method reach]: 80% of the chop's length or of the cleave's radius).
## - **Telegraph:** the chop's [member chop_telegraph] or the cleave's
##   [member cleave_telegraph]; on the Duel route he salutes first, which
##   adds [member salute_time] to every telegraph ([method is_saluting]
##   while the salute runs).
## - **Strike:** the attack lands as the telegraph ends ([constant
##   Event.STRUCK]). After a chop the blade is **stuck** in the sand for
##   [member stuck_time] (he stands still and takes extra damage, [method
##   damage_mult]); after a cleave a short [member recover_time].
## - **Stagger** ([method stagger], the Brute's charged Shockwave): any
##   wind-up stops and he stands dazed for [member stagger_time]; the
##   attack that was cancelled comes again afterwards.

enum State { CHASE, TELEGRAPH, STUCK, RECOVER, STAGGER }
enum Attack { CHOP, CLEAVE }
enum Event { NONE, TELEGRAPH_STARTED, STRUCK, FREED, RECOVERED }

## The rhythm, in order, round again.
const RHYTHM: Array[Attack] = [Attack.CHOP, Attack.CLEAVE, Attack.CLEAVE]
## He starts an attack once its target is within this share of its reach.
const REACH_SHARE: float = 0.8
## Times within this of a period count as reaching it.
const EPSILON: float = 0.0001

var chop_telegraph: float = 1.0
var cleave_telegraph: float = 0.8
var stuck_time: float = 1.5
var stagger_time: float = 1.5
var salute_time: float = 0.6
## A beat after a cleave before he chases again (placeholder, not in the
## plan).
var recover_time: float = 0.4
## The Duel route: he salutes before every attack.
var duel: bool = false

var state: State = State.CHASE
## The attack winding up or just struck.
var attack: Attack = Attack.CHOP
## Where he is in [constant RHYTHM] (the next attack to start).
var index: int = 0
## Seconds left of the telegraph, the stuck blade, the recovery or the
## stagger.
var left: float = 0.0
## Seconds into the current telegraph.
var elapsed: float = 0.0


## Copies the numbers from [param s] (a [BrassbottomStats]).
func configure(s: BrassbottomStats) -> void:
	if s == null:
		return
	chop_telegraph = s.chop_telegraph
	cleave_telegraph = s.cleave_telegraph
	stuck_time = s.stuck_time
	stagger_time = s.stagger_time
	salute_time = s.salute_time


## The attack he starts next.
func next_attack() -> Attack:
	return RHYTHM[index % RHYTHM.size()]


## The whole telegraph of [param a]: its own time, plus the salute on the
## Duel route.
func telegraph_time(a: Attack) -> float:
	var base: float = chop_telegraph if a == Attack.CHOP else cleave_telegraph
	return base + (salute_time if duel else 0.0)


## How close the target must be to start [param a].
static func reach(a: Attack, chop_length: float, cleave_radius: float) -> float:
	return (chop_length if a == Attack.CHOP else cleave_radius) * REACH_SHARE


## One tick of [param delta] seconds; [param in_reach] is true when the
## target is within [method reach] of the next attack. Returns what
## happened.
func tick(delta: float, in_reach: bool) -> Event:
	match state:
		State.CHASE:
			if not in_reach:
				return Event.NONE
			state = State.TELEGRAPH
			attack = next_attack()
			left = telegraph_time(attack)
			elapsed = 0.0
			return Event.TELEGRAPH_STARTED
		State.TELEGRAPH:
			left -= delta
			elapsed += delta
			if left > EPSILON:
				return Event.NONE
			index = (index + 1) % RHYTHM.size()
			if attack == Attack.CHOP:
				state = State.STUCK
				left = stuck_time
			else:
				state = State.RECOVER
				left = recover_time
			return Event.STRUCK
		State.STUCK:
			left -= delta
			if left > EPSILON:
				return Event.NONE
			state = State.CHASE
			return Event.FREED
		State.RECOVER, State.STAGGER:
			left -= delta
			if left > EPSILON:
				return Event.NONE
			state = State.CHASE
			return Event.RECOVERED
	return Event.NONE


## True while he salutes (the first [member salute_time] of a telegraph on
## the Duel route).
func is_saluting() -> bool:
	return duel and state == State.TELEGRAPH and elapsed < salute_time - EPSILON


func is_winding_up() -> bool:
	return state == State.TELEGRAPH


func is_stuck() -> bool:
	return state == State.STUCK


func is_staggered() -> bool:
	return state == State.STAGGER


## True while he stands still (anything but the chase).
func is_planted() -> bool:
	return state != State.CHASE


## The charged Shockwave: a wind-up stops, he is dazed for
## [member stagger_time]; the cancelled attack comes again afterwards.
## Returns true when it interrupted a wind-up.
func stagger() -> bool:
	var interrupted: bool = state == State.TELEGRAPH
	state = State.STAGGER
	left = stagger_time
	elapsed = 0.0
	return interrupted


## The damage multiplier he takes now: [param stuck_mult] while the blade
## is stuck, else 1.
func damage_mult(stuck_mult: float) -> float:
	return stuck_mult if state == State.STUCK else 1.0


## The telegraph's progress, 0 to 1 (0 outside one).
func progress() -> float:
	if state != State.TELEGRAPH:
		return 0.0
	var total: float = telegraph_time(attack)
	return clampf(elapsed / total, 0.0, 1.0) if total > 0.0 else 1.0


## Back to the start of the rhythm, chasing.
func reset() -> void:
	state = State.CHASE
	attack = Attack.CHOP
	index = 0
	left = 0.0
	elapsed = 0.0
