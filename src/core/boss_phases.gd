class_name BossPhases
extends RefCounted
## The Clockwork Tax Collector's phases and rhythm (Slice 3 plan section
## 4.11, Tax Collector Rework Plan section 3), pure: which phase his HP puts
## him in, which action comes next and the timers of every action.
##
## Phases: 1 above [member TaxCollectorStats.phase2_at] of max HP (66%), 2 at
## or below it, 3 at or below [member TaxCollectorStats.phase3_at] (33%). A
## phase never goes back (he never heals during a fight).
##
## Rhythm: a short walk ([constant State.GAP], [member
## TaxCollectorStats.action_gap]) before every action. Each phase repeats its
## round, a fixed list of actions ([constant ROUNDS]); a new phase starts its
## round from the first action. Phase 3 runs every telegraph and gap
## [member TaxCollectorStats.phase3_speed_mult] times faster (20%); openings
## and the pull keep their length.
##
## Actions:
## - slam: [constant State.SLAM_TELEGRAPH] (0.8 s, the red circle), then a
##   short [constant State.SLAM] window (the hit), then
##   the filing [constant State.OPENING] (2.0 s);
## - In Triplicate (phases 2 and 3, in place of the slam): the same telegraph
##   and hit, [member TaxCollectorStats.stamp_count] times in a row (3, 0.6 s
##   each), then a longer filing (3.0 s);
## - coin fan: [constant State.FAN_TELEGRAPH] (a flourish), then the coins
##   fly ([signal fan_fired]) and the next gap starts;
## - suction: [constant State.SUCTION_TELEGRAPH] (0.6 s, the coin vortex),
##   then [constant State.SUCTION] (2.5 s of pull).
##
## Opening: the one state in which he can be punished: he stands still, ledger
## lowered, and takes x1.5 damage. Its causes ([enum Opening]) differ only in
## length and picture. Time is injected through [method tick].

enum Action { NONE, SLAM, FAN, SUCTION, TRIPLICATE }
enum State { GAP, SLAM_TELEGRAPH, SLAM, OPENING, FAN_TELEGRAPH, SUCTION_TELEGRAPH, SUCTION }
## Why he is open (NONE outside [constant State.OPENING]).
enum Opening { NONE, FILING }

## The phase went up (2 or 3).
signal phase_changed(phase: int)
## An action began (its telegraph starts now).
signal action_started(action: Action)
## A slam's telegraph starts now (once per stamp of In Triplicate): its circle
## locks where the target stands.
signal slam_telegraphed
## The slam's telegraph ended: the hit is live now.
signal slammed
## An opening began: the ledger goes down.
signal opening_started(opening: Opening)
## The opening ended: the ledger is up again.
signal opening_ended
## The coin fan's flourish ended: the coins fly now.
signal fan_fired
## The suction's telegraph ended: the pull runs now.
signal suction_started
## The pull ended.
signal suction_ended

const EPSILON: float = 0.000001
## How long the slam's hit stays live (the melee enemies' attack_active).
const SLAM_ACTIVE: float = 0.12
## Each phase's round: its actions in order, repeated.
const ROUNDS: Dictionary[int, Array] = {
	1: [Action.SLAM, Action.FAN],
	2: [Action.TRIPLICATE, Action.FAN, Action.SUCTION],
	3: [Action.TRIPLICATE, Action.FAN, Action.SUCTION],
}

var phase: int = 1
var state: State = State.GAP
## The action running (NONE during a gap).
var action: Action = Action.NONE
## Why he is open now (NONE when he is not).
var opening: Opening = Opening.NONE
## Stamps of In Triplicate still to come after the current one.
var stamps_left: int = 0

var action_gap: float = 1.0
var slam_telegraph: float = 0.8
var weak_time: float = 2.0
var stamp_count: int = 3
var stamp_telegraph: float = 0.6
var stamp_weak_time: float = 3.0
var coin_telegraph: float = 0.4
var suction_telegraph: float = 0.6
var suction_time: float = 2.5
var phase2_at: float = 0.66
var phase3_at: float = 0.33
var phase3_speed_mult: float = 1.2

var _timer: float = 0.0
## Place of the next action in the phase's round (0 when the phase goes up).
var _round_index: int = 0


func _init() -> void:
	_timer = action_gap


## Copies the live values from [param stats] (call every tick, so tuning
## edits apply at once; a timer already running keeps its time).
func configure(stats: TaxCollectorStats) -> void:
	action_gap = stats.action_gap
	slam_telegraph = stats.slam_telegraph
	weak_time = stats.weak_time
	stamp_count = stats.stamp_count
	stamp_telegraph = stats.stamp_telegraph
	stamp_weak_time = stats.stamp_weak_time
	coin_telegraph = stats.coin_telegraph
	suction_telegraph = stats.suction_telegraph
	suction_time = stats.suction_time
	phase2_at = stats.phase2_at
	phase3_at = stats.phase3_at
	phase3_speed_mult = stats.phase3_speed_mult


## The phase for [param hp_fraction] (current HP / max HP).
static func phase_for(hp_fraction: float, p2_at: float, p3_at: float) -> int:
	if hp_fraction <= p3_at:
		return 3
	if hp_fraction <= p2_at:
		return 2
	return 1


## Moves the phase up to the one [param hp_fraction] puts him in (never
## down), starting that phase's round from its first action. Emits
## [signal phase_changed] for each step up. Returns the phase.
func update_phase(hp_fraction: float) -> int:
	var wanted: int = phase_for(hp_fraction, phase2_at, phase3_at)
	while phase < wanted:
		phase += 1
		_round_index = 0
		phase_changed.emit(phase)
	return phase


## Telegraphs and gaps divide by this: [member phase3_speed_mult] in phase 3,
## 1 before.
func speed_mult() -> float:
	return phase3_speed_mult if phase >= 3 and phase3_speed_mult > EPSILON else 1.0


## One tick of [param delta] seconds.
func tick(delta: float) -> void:
	_timer -= delta
	if _timer > EPSILON:
		return
	match state:
		State.GAP:
			_start_next_action()
		State.SLAM_TELEGRAPH:
			_enter(State.SLAM, SLAM_ACTIVE)
			slammed.emit()
		State.SLAM:
			if stamps_left > 0:
				stamps_left -= 1
				_telegraph_slam()
			else:
				_open(Opening.FILING, stamp_weak_time if action == Action.TRIPLICATE else weak_time)
		State.OPENING:
			opening = Opening.NONE
			_to_gap()
			opening_ended.emit()
		State.FAN_TELEGRAPH:
			_to_gap()
			fan_fired.emit()
		State.SUCTION_TELEGRAPH:
			_enter(State.SUCTION, suction_time)
			suction_started.emit()
		State.SUCTION:
			_to_gap()
			suction_ended.emit()


## The action that comes next, without starting it.
func next_action() -> Action:
	return ROUNDS[phase][_round_index]


## True while he stands still (any action; he walks only between actions).
func is_planted() -> bool:
	return state != State.GAP


## True during an opening: no shield, x1.5 damage taken.
func is_open() -> bool:
	return state == State.OPENING


func is_pulling() -> bool:
	return state == State.SUCTION


func is_slam_live() -> bool:
	return state == State.SLAM


## 0 at the start of the current telegraph, 1 at its end; 0 outside one.
func telegraph_progress() -> float:
	var full: float = 0.0
	match state:
		State.SLAM_TELEGRAPH:
			full = _slam_telegraph_time()
		State.FAN_TELEGRAPH:
			full = coin_telegraph / speed_mult()
		State.SUCTION_TELEGRAPH:
			full = suction_telegraph / speed_mult()
	if full <= EPSILON:
		return 0.0
	return clampf(1.0 - _timer / full, 0.0, 1.0)


## Seconds left in the current state.
func time_left() -> float:
	return maxf(_timer, 0.0)


## Back to the start of a fight: phase 1, a gap before the first slam (a
## wipe or a reload).
func reset() -> void:
	phase = 1
	state = State.GAP
	action = Action.NONE
	opening = Opening.NONE
	stamps_left = 0
	_timer = action_gap
	_round_index = 0


func _start_next_action() -> void:
	action = next_action()
	_round_index = (_round_index + 1) % ROUNDS[phase].size()
	var mult: float = speed_mult()
	match action:
		Action.SLAM:
			_telegraph_slam()
		Action.TRIPLICATE:
			stamps_left = maxi(stamp_count, 1) - 1
			_telegraph_slam()
		Action.FAN:
			_enter(State.FAN_TELEGRAPH, coin_telegraph / mult)
		Action.SUCTION:
			_enter(State.SUCTION_TELEGRAPH, suction_telegraph / mult)
	action_started.emit(action)


func _telegraph_slam() -> void:
	_enter(State.SLAM_TELEGRAPH, _slam_telegraph_time())
	slam_telegraphed.emit()


func _slam_telegraph_time() -> float:
	return (stamp_telegraph if action == Action.TRIPLICATE else slam_telegraph) / speed_mult()


func _enter(p_state: State, time: float) -> void:
	state = p_state
	_timer = time


func _open(p_opening: Opening, time: float) -> void:
	opening = p_opening
	_enter(State.OPENING, time)
	opening_started.emit(opening)


func _to_gap() -> void:
	action = Action.NONE
	_enter(State.GAP, action_gap / speed_mult())
