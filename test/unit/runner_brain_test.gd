extends GdUnitTestSuite
## Slice 2 chunk 8 (plan section 4.7): the Loot Runner's pure brain. Spotting
## at 220 px (inclusive), fleeing straight away from the nearest player at
## 175 px/s, the 2.2 s run / 0.9 s stumble rhythm, escaping 14 s after first
## being spotted, catching, idle wander around home, and the RunnerStats
## bridge.

const DT: float = 1.0 / 60.0
const S := RunnerBrain.State
const HOME := Vector2(1000, 500)


func _brain() -> RunnerBrain:
	return RunnerBrain.new(HOME)


func _pos(points: Array) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for p: Variant in points:
		out.append(p as Vector2)
	return out


## Ticks [param brain] at [param at] with one player at [param player] for
## [param seconds] in steps of [param dt]. Returns the last velocity.
func _run(brain: RunnerBrain, seconds: float, player: Vector2 = HOME + Vector2(100, 0),
		at: Vector2 = HOME, dt: float = DT) -> Vector2:
	var v := Vector2.ZERO
	var t: float = 0.0
	while t < seconds - 1e-9:
		v = brain.tick(dt, at, _pos([player]))
		t += dt
	return v


func _count(sig: Signal) -> Array:
	var got: Array = []
	sig.connect(func(a: Variant = null) -> void: got.append(a))
	return got


# --- defaults and the RunnerStats bridge ---

func test_defaults_match_section_4_7() -> void:
	var b := RunnerBrain.new()
	assert_float(b.spot_radius).is_equal(220.0)
	assert_float(b.flee_speed).is_equal(175.0)
	assert_float(b.run_time).is_equal(2.2)
	assert_float(b.stumble_time).is_equal(0.9)
	assert_float(b.escape_time).is_equal(14.0)
	assert_float(b.wander_radius).is_equal(60.0)
	assert_int(b.state).is_equal(S.IDLE)


func test_runner_stats_apply_to_copies_every_brain_value() -> void:
	var stats := RunnerStats.new()
	stats.spot_radius = 111.0
	stats.flee_speed = 222.0
	stats.run_time = 3.3
	stats.stumble_time = 4.4
	stats.escape_time = 5.5
	stats.wander_radius = 66.0
	var b: RunnerBrain = stats.apply_to(RunnerBrain.new())
	assert_float(b.spot_radius).is_equal(111.0)
	assert_float(b.flee_speed).is_equal(222.0)
	assert_float(b.run_time).is_equal(3.3)
	assert_float(b.stumble_time).is_equal(4.4)
	assert_float(b.escape_time).is_equal(5.5)
	assert_float(b.wander_radius).is_equal(66.0)


func test_runner_stats_apply_to_without_a_brain_makes_one() -> void:
	assert_object(RunnerStats.new().apply_to()).is_not_null()


func test_shipped_runner_stats_match_the_brain_defaults() -> void:
	var stats: RunnerStats = load("res://src/data/runner_stats.tres") as RunnerStats
	var b: RunnerBrain = stats.apply_to()
	var d := RunnerBrain.new()
	assert_float(b.spot_radius).is_equal(d.spot_radius)
	assert_float(b.flee_speed).is_equal(d.flee_speed)
	assert_float(b.run_time).is_equal(d.run_time)
	assert_float(b.stumble_time).is_equal(d.stumble_time)
	assert_float(b.escape_time).is_equal(d.escape_time)
	assert_float(stats.max_hp).is_equal(30.0)


# --- spotting ---

func test_spotted_at_exactly_220_px() -> void:
	var b := _brain()
	var spotted: Array = _count(b.spotted)
	b.tick(DT, HOME, _pos([HOME + Vector2(220, 0)]))
	assert_int(b.state).is_equal(S.FLEEING)
	assert_int(spotted.size()).is_equal(1)


func test_not_spotted_at_221_px() -> void:
	var b := _brain()
	var spotted: Array = _count(b.spotted)
	for i: int in 300:
		b.tick(DT, HOME, _pos([HOME + Vector2(0, 221)]))
	assert_int(b.state).is_equal(S.IDLE)
	assert_array(spotted).is_empty()


func test_spotted_by_the_nearer_of_two_players() -> void:
	var b := _brain()
	b.tick(DT, HOME, _pos([HOME + Vector2(900, 0), HOME + Vector2(-219, 0)]))
	assert_int(b.state).is_equal(S.FLEEING)


func test_no_players_means_no_spotting_and_no_flight() -> void:
	var b := _brain()
	b.tick(DT, HOME, _pos([]))
	assert_int(b.state).is_equal(S.IDLE)


func test_spotted_only_once_and_never_idle_again() -> void:
	var b := _brain()
	var spotted: Array = _count(b.spotted)
	b.tick(DT, HOME, _pos([HOME + Vector2(100, 0)]))
	# The player walks far away: he keeps fleeing, no second spot.
	for i: int in 120:
		b.tick(DT, HOME, _pos([HOME + Vector2(5000, 0)]))
	assert_int(spotted.size()).is_equal(1)
	assert_bool(b.is_idle()).is_false()
	assert_bool(b.is_active()).is_true()


# --- fleeing ---

func test_flees_straight_away_from_the_player_at_175() -> void:
	var b := _brain()
	var v: Vector2 = b.tick(DT, HOME, _pos([HOME + Vector2(100, 0)]))
	assert_vector(v).is_equal_approx(Vector2(-175, 0), Vector2(0.001, 0.001))


func test_flees_away_from_the_nearest_of_two_players() -> void:
	var b := _brain()
	var near := HOME + Vector2(0, 150)  # below him
	var far := HOME + Vector2(0, -210)  # above him, also inside 220
	var v: Vector2 = b.tick(DT, HOME, _pos([far, near]))
	assert_vector(v.normalized()).is_equal_approx(Vector2.UP, Vector2(0.001, 0.001))
	# The other one comes nearer: he turns.
	v = b.tick(DT, HOME, _pos([HOME + Vector2(-50, 0), near]))
	assert_vector(v.normalized()).is_equal_approx(Vector2.RIGHT, Vector2(0.001, 0.001))


func test_flee_direction_is_diagonal_when_the_player_is() -> void:
	var b := _brain()
	var v: Vector2 = b.tick(DT, HOME, _pos([HOME + Vector2(100, 100)]))
	assert_vector(v).is_equal_approx(Vector2(-1, -1).normalized() * 175.0, Vector2(0.01, 0.01))


func test_flee_speed_follows_a_tuned_value() -> void:
	var b := _brain()
	b.flee_speed = 90.0
	var v: Vector2 = b.tick(DT, HOME, _pos([HOME + Vector2(0, 50)]))
	assert_float(v.length()).is_equal_approx(90.0, 0.001)


func test_a_player_standing_on_him_keeps_the_last_direction() -> void:
	var b := _brain()
	b.tick(DT, HOME, _pos([HOME + Vector2(0, 50)]))  # flees up
	var v: Vector2 = b.tick(DT, HOME, _pos([HOME]))
	assert_vector(v.normalized()).is_equal_approx(Vector2.UP, Vector2(0.001, 0.001))


func test_away_from_nearest_helper() -> void:
	assert_vector(RunnerBrain.away_from_nearest(Vector2.ZERO,
			_pos([Vector2(10, 0), Vector2(0, -3)]))) \
			.is_equal_approx(Vector2.DOWN, Vector2(0.001, 0.001))
	assert_vector(RunnerBrain.away_from_nearest(Vector2.ZERO, _pos([]), Vector2.LEFT)) \
			.is_equal(Vector2.LEFT)
	assert_int(RunnerBrain.nearest_index(Vector2.ZERO, _pos([]))).is_equal(-1)


# --- run 2.2 s, stumble 0.9 s ---

func test_runs_for_2_2_s_then_stumbles_for_0_9_s_then_runs_again() -> void:
	var b := _brain()
	var player := HOME + Vector2(100, 0)
	# Steps of 0.01 s; key = hundredths of a second since spotted (the
	# spotting tick itself is 1).
	var states: Dictionary = {}
	var velocities: Dictionary = {}
	for i: int in 700:
		var v: Vector2 = b.tick(0.01, HOME, _pos([player]))
		states[i + 1] = b.state
		velocities[i + 1] = v
	assert_int(states[219]).is_equal(S.FLEEING)
	assert_int(states[220]).is_equal(S.STUMBLING)
	assert_vector(velocities[220]).is_equal(Vector2.ZERO)
	assert_int(states[309]).is_equal(S.STUMBLING)
	assert_int(states[310]).is_equal(S.FLEEING)
	assert_float((velocities[310] as Vector2).length()).is_equal_approx(175.0, 0.001)
	assert_int(states[529]).is_equal(S.FLEEING)
	assert_int(states[530]).is_equal(S.STUMBLING)
	assert_int(states[619]).is_equal(S.STUMBLING)
	assert_int(states[620]).is_equal(S.FLEEING)


func test_at_60_ticks_a_second_the_first_stumble_starts_on_tick_132() -> void:
	var b := _brain()
	var first_stumble: int = -1
	var first_rerun: int = -1
	for i: int in 300:
		b.tick(DT, HOME, _pos([HOME + Vector2(100, 0)]))
		if b.state == S.STUMBLING and first_stumble < 0:
			first_stumble = i + 1
		if first_stumble > 0 and b.state == S.FLEEING and first_rerun < 0:
			first_rerun = i + 1
	assert_int(first_stumble).is_equal(132)  # 2.2 s
	assert_int(first_rerun).is_equal(186)  # + 0.9 s = 3.1 s


func test_tuned_run_and_stumble_times_apply() -> void:
	var b := _brain()
	b.run_time = 1.0
	b.stumble_time = 0.5
	_run(b, 1.0, HOME + Vector2(100, 0), HOME, 0.01)
	assert_int(b.state).is_equal(S.STUMBLING)
	_run(b, 0.5, HOME + Vector2(100, 0), HOME, 0.01)
	assert_int(b.state).is_equal(S.FLEEING)


# --- escaping ---

func test_escapes_at_14_s_after_first_being_spotted() -> void:
	var b := _brain()
	var escaped: Array = _count(b.escaped)
	_run(b, 13.99, HOME + Vector2(100, 0), HOME, 0.01)
	assert_bool(b.is_active()).is_true()
	assert_array(escaped).is_empty()
	var v: Vector2 = b.tick(0.01, HOME, _pos([HOME + Vector2(100, 0)]))
	assert_int(b.state).is_equal(S.ESCAPED)
	assert_vector(v).is_equal(Vector2.ZERO)
	assert_int(escaped.size()).is_equal(1)


func test_idle_time_does_not_count_toward_the_escape() -> void:
	var b := _brain()
	_run(b, 30.0, HOME + Vector2(5000, 0))  # nobody near: idle for 30 s
	assert_int(b.state).is_equal(S.IDLE)
	_run(b, 13.9, HOME + Vector2(100, 0), HOME, 0.01)
	assert_bool(b.is_active()).is_true()


func test_escape_cuts_a_stumble_short() -> void:
	var b := _brain()
	b.escape_time = 2.5  # inside the first stumble (2.2 to 3.1)
	_run(b, 2.4, HOME + Vector2(100, 0), HOME, 0.01)
	assert_int(b.state).is_equal(S.STUMBLING)
	_run(b, 0.1, HOME + Vector2(100, 0), HOME, 0.01)
	assert_int(b.state).is_equal(S.ESCAPED)


func test_once_escaped_he_stays_gone() -> void:
	var b := _brain()
	var escaped: Array = _count(b.escaped)
	_run(b, 14.0, HOME + Vector2(100, 0), HOME, 0.01)
	var v: Vector2 = _run(b, 5.0, HOME + Vector2(10, 0))
	assert_int(b.state).is_equal(S.ESCAPED)
	assert_bool(b.is_gone()).is_true()
	assert_vector(v).is_equal(Vector2.ZERO)
	assert_int(escaped.size()).is_equal(1)
	b.catch()
	assert_int(b.state).is_equal(S.ESCAPED)


# --- caught ---

func test_catch_while_stumbling_is_final() -> void:
	var b := _brain()
	_run(b, 2.5, HOME + Vector2(100, 0), HOME, 0.01)
	assert_int(b.state).is_equal(S.STUMBLING)
	b.catch()
	assert_int(b.state).is_equal(S.CAUGHT)
	var v: Vector2 = _run(b, 20.0, HOME + Vector2(100, 0))
	assert_int(b.state).is_equal(S.CAUGHT)
	assert_vector(v).is_equal(Vector2.ZERO)


func test_catch_while_idle_is_final_too() -> void:
	var b := _brain()
	b.catch()
	assert_bool(b.is_gone()).is_true()
	var spotted: Array = _count(b.spotted)
	b.tick(DT, HOME, _pos([HOME + Vector2(10, 0)]))
	assert_array(spotted).is_empty()


# --- idle wander ---

func test_idle_wander_stays_within_the_wander_radius() -> void:
	var b := _brain()
	var at: Vector2 = HOME
	var far_out: float = 0.0
	var moved: float = 0.0
	for i: int in 60 * 60:
		var v: Vector2 = b.tick(DT, at, _pos([HOME + Vector2(5000, 0)]))
		at += v * DT
		moved += (v * DT).length()
		far_out = maxf(far_out, at.distance_to(HOME))
	assert_int(b.state).is_equal(S.IDLE)
	assert_float(far_out).is_less_equal(60.0)
	assert_float(moved).is_greater(100.0)  # he does wander


func test_idle_wander_is_slow() -> void:
	var b := _brain()
	var at: Vector2 = HOME + Vector2(-50, 0)
	for i: int in 60 * 30:
		var v: Vector2 = b.tick(DT, at, _pos([HOME + Vector2(5000, 0)]))
		assert_float(v.length()).is_less_equal(RunnerBrain.WANDER_SPEED + 0.01)
		at += v * DT
