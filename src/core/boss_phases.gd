class_name BossPhases
extends RefCounted
## The Clockwork Tax Collector's phases and rhythm (Slice 3 plan section
## 4.11), pure: which phase his HP puts him in, which action comes next, the
## timers of every action, and when the next wave of adds is due.
##
## Phases: 1 above [member TaxCollectorStats.phase2_at] of max HP (66%), 2 at
## or below it, 3 at or below [member TaxCollectorStats.phase3_at] (33%). A
## phase never goes back (he never heals during a fight).
##
## Rhythm: a short walk ([constant State.GAP], [member
## TaxCollectorStats.action_gap]) before every action. Phase 1 alternates
## stamp slam and coin fan, slam first. From phase 2 on every
## [member TaxCollectorStats.suction_every]th action of the phase is a
## suction; the others keep alternating. Phase 3 runs every telegraph and gap
## [member TaxCollectorStats.phase3_speed_mult] times faster (20%); the
## filing window and the pull keep their length.
##
## Actions:
## - slam: [constant State.SLAM_TELEGRAPH] (0.8 s, the red circle), then a
##   short [constant State.SLAM] window (the hit), then
##   [constant State.FILING] (2.0 s: he stands still, ledger lowered, takes
##   x1.5 damage);
## - coin fan: [constant State.FAN_TELEGRAPH] (a flourish), then the coins
##   fly ([signal fan_fired]) and the next gap starts;
## - suction: [constant State.SUCTION_TELEGRAPH] (0.6 s, the coin vortex),
##   then [constant State.SUCTION] (2.5 s of pull).
##
## Adds: from the moment phase 2 starts, a wave is due at once and then every
## [member TaxCollectorStats.add_interval] seconds ([signal adds_due]); its
## size is [method wave_size]. Time is injected through [method tick].

enum Action { NONE, SLAM, FAN, SUCTION }
enum State { GAP, SLAM_TELEGRAPH, SLAM, FILING, FAN_TELEGRAPH, SUCTION_TELEGRAPH, SUCTION }

## The phase went up (2 or 3).
signal phase_changed(phase: int)
## An action began (its telegraph starts now).
signal action_started(action: Action)
## The slam's telegraph ended: the hit is live now.
signal slammed
## The slam's hit window ended: filing begins.
signal filing_started
## Filing ended: the ledger is up again.
signal filing_ended
## The coin fan's flourish ended: the coins fly now.
signal fan_fired
## The suction's telegraph ended: the pull runs now.
signal suction_started
## The pull ended.
signal suction_ended
## A wave of adds is due (phase 2 and 3).
signal adds_due

const EPSILON: float = 0.000001
## How long the slam's hit stays live (the melee enemies' attack_active).
const SLAM_ACTIVE: float = 0.12

var phase: int = 1
var state: State = State.GAP
## The action running (NONE during a gap).
var action: Action = Action.NONE

var action_gap: float = 1.0
var slam_telegraph: float = 0.8
var weak_time: float = 2.0
var coin_telegraph: float = 0.4
var suction_telegraph: float = 0.6
var suction_time: float = 2.5
var phase2_at: float = 0.66
var phase3_at: float = 0.33
var phase3_speed_mult: float = 1.2
var suction_every: int = 3
var add_interval: float = 15.0
var adds_per_wave: int = 3
var max_adds: int = 4

var _timer: float = 0.0
## Actions started in the current phase (resets when the phase goes up).
var _actions_in_phase: int = 0
## True when the next slam-or-fan is a slam.
var _slam_next: bool = true
## Seconds to the next wave of adds; negative while no waves are running.
var _add_timer: float = -1.0


func _init() -> void:
	_timer = action_gap


## Copies the live values from [param stats] (call every tick, so tuning
## edits apply at once; a timer already running keeps its time).
func configure(stats: TaxCollectorStats) -> void:
	action_gap = stats.action_gap
	slam_telegraph = stats.slam_telegraph
	weak_time = stats.weak_time
	coin_telegraph = stats.coin_telegraph
	suction_telegraph = stats.suction_telegraph
	suction_time = stats.suction_time
	phase2_at = stats.phase2_at
	phase3_at = stats.phase3_at
	phase3_speed_mult = stats.phase3_speed_mult
	suction_every = stats.suction_every
	add_interval = stats.add_interval
	adds_per_wave = stats.adds_per_wave
	max_adds = stats.max_adds


## The phase for [param hp_fraction] (current HP / max HP).
static func phase_for(hp_fraction: float, p2_at: float, p3_at: float) -> int:
	if hp_fraction <= p3_at:
		return 3
	if hp_fraction <= p2_at:
		return 2
	return 1


## Moves the phase up to the one [param hp_fraction] puts him in (never
## down). Emits [signal phase_changed] for each step up; reaching phase 2
## starts the adds (a wave due at once). Returns the phase.
func update_phase(hp_fraction: float) -> int:
	var wanted: int = phase_for(hp_fraction, phase2_at, phase3_at)
	while phase < wanted:
		phase += 1
		_actions_in_phase = 0
		if phase == 2:
			_add_timer = 0.0
		phase_changed.emit(phase)
	return phase


## Telegraphs and gaps divide by this: [member phase3_speed_mult] in phase 3,
## 1 before.
func speed_mult() -> float:
	return phase3_speed_mult if phase >= 3 and phase3_speed_mult > EPSILON else 1.0


## The action the [param index]th action of a phase (0-based) is, for
## [param p_phase]: every [param every]th one from phase 2 on is a suction.
static func is_suction_turn(index: int, p_phase: int, every: int) -> bool:
	return p_phase >= 2 and every > 0 and (index + 1) % every == 0


## One tick of [param delta] seconds: the adds timer, then the current state.
func tick(delta: float) -> void:
	_tick_adds(delta)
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
			_enter(State.FILING, weak_time)
			filing_started.emit()
		State.FILING:
			_to_gap()
			filing_ended.emit()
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
	if is_suction_turn(_actions_in_phase, phase, suction_every):
		return Action.SUCTION
	return Action.SLAM if _slam_next else Action.FAN


## True while he stands still (any action; he walks only between actions).
func is_planted() -> bool:
	return state != State.GAP


## True in the filing window: no shield, x1.5 damage taken.
func is_weak() -> bool:
	return state == State.FILING


func is_pulling() -> bool:
	return state == State.SUCTION


func is_slam_live() -> bool:
	return state == State.SLAM


## 0 at the start of the current telegraph, 1 at its end; 0 outside one.
func telegraph_progress() -> float:
	var full: float = 0.0
	match state:
		State.SLAM_TELEGRAPH:
			full = slam_telegraph / speed_mult()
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


## How many adds the next wave brings with [param alive] adds still up: up
## to [member adds_per_wave], never more than [member max_adds] alive.
func wave_size(alive: int) -> int:
	return clampi(max_adds - alive, 0, maxi(adds_per_wave, 0))


## True once the adds have started (phase 2 reached).
func adds_running() -> bool:
	return _add_timer >= 0.0


## Seconds to the next wave (-1 before phase 2).
func next_wave_in() -> float:
	return _add_timer


## Back to the start of a fight: phase 1, a gap before the first slam, no
## adds (a wipe or a reload).
func reset() -> void:
	phase = 1
	state = State.GAP
	action = Action.NONE
	_timer = action_gap
	_actions_in_phase = 0
	_slam_next = true
	_add_timer = -1.0


func _tick_adds(delta: float) -> void:
	if _add_timer < 0.0:
		return
	_add_timer -= delta
	if _add_timer <= EPSILON:
		_add_timer = maxf(add_interval, EPSILON)
		adds_due.emit()


func _start_next_action() -> void:
	action = next_action()
	_actions_in_phase += 1
	var mult: float = speed_mult()
	match action:
		Action.SLAM:
			_slam_next = false
			_enter(State.SLAM_TELEGRAPH, slam_telegraph / mult)
		Action.FAN:
			_slam_next = true
			_enter(State.FAN_TELEGRAPH, coin_telegraph / mult)
		Action.SUCTION:
			_enter(State.SUCTION_TELEGRAPH, suction_telegraph / mult)
	action_started.emit(action)


func _enter(p_state: State, time: float) -> void:
	state = p_state
	_timer = time


func _to_gap() -> void:
	action = Action.NONE
	_enter(State.GAP, action_gap / speed_mult())
