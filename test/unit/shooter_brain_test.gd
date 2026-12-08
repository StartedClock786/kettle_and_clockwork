extends GdUnitTestSuite
## Slice 3 chunk 3: the pure ShooterBrain (plan section 4.3). Distance band,
## strafe, the 0.5 s glow and its locked aim point, exactly one shot per glow,
## and 2.2 s from shot to shot.

const DT: float = 1.0 / 60.0
const HERE: Vector2 = Vector2(0, 0)


func _brain() -> ShooterBrain:
	var b := ShooterBrain.new()
	var stats: EnemyStats = load("res://src/data/shooter_stats.tres") as EnemyStats
	b.configure(stats)
	return b


func _record(sig: Signal) -> Array:
	var got: Array = []
	sig.connect(func(arg: Variant) -> void: got.append(arg))
	return got


## Ticks [param b] [param ticks] times with a target at [param target].
func _run(b: ShooterBrain, ticks: int, target: Vector2, has_target: bool = true) -> Vector2:
	var v := Vector2.ZERO
	for i: int in ticks:
		v = b.tick(DT, HERE, target, has_target)
	return v


func test_configure_reads_the_shipped_shooter_values() -> void:
	var b: ShooterBrain = _brain()
	assert_float(b.keep_min).is_equal(160.0)
	assert_float(b.keep_max).is_equal(240.0)
	assert_float(b.move_speed).is_equal(60.0)
	assert_float(b.glow_time).is_equal(0.5)
	assert_float(b.interval.duration).is_equal(2.2)


# --- distance band ---

func test_steps_back_when_the_player_is_closer_than_160() -> void:
	var v: Vector2 = _brain().desired_velocity(Vector2(100, 0))
	assert_vector(v).is_equal_approx(Vector2(-60, 0), Vector2(0.001, 0.001))


func test_closes_in_when_the_player_is_farther_than_240() -> void:
	var v: Vector2 = _brain().desired_velocity(Vector2(0, 300))
	assert_vector(v).is_equal_approx(Vector2(0, 60), Vector2(0.001, 0.001))


func test_strafes_slowly_sideways_inside_the_band() -> void:
	var b: ShooterBrain = _brain()
	for dist: float in [160.0, 200.0, 240.0]:
		var v: Vector2 = b.desired_velocity(Vector2(dist, 0))
		assert_float(v.x).is_equal_approx(0.0, 0.001)
		assert_float(absf(v.y)).is_equal_approx(30.0, 0.001)


func test_no_target_means_no_motion_and_no_glow() -> void:
	var b: ShooterBrain = _brain()
	var glows: Array = _record(b.glow_started)
	var v: Vector2 = _run(b, 60, Vector2(200, 0), false)
	assert_vector(v).is_equal(Vector2.ZERO)
	assert_array(glows).is_empty()


func test_far_player_is_approached_not_shot() -> void:
	var b: ShooterBrain = _brain()
	var glows: Array = _record(b.glow_started)
	var v: Vector2 = _run(b, 30, Vector2(300, 0))
	assert_array(glows).is_empty()
	assert_float(v.x).is_greater(0.0)


# --- glow and shot ---

func test_glows_0_5_s_standing_still_then_fires_exactly_once() -> void:
	var b: ShooterBrain = _brain()
	var shots: Array = _record(b.fired)
	var v: Vector2 = _run(b, 1, Vector2(200, 0))
	assert_bool(b.is_glowing()).is_true()
	assert_vector(v).is_equal(Vector2.ZERO)
	# 30 ticks of 1/60 s is the 0.5 s glow: 29 more and it still glows.
	_run(b, 29, Vector2(200, 0))
	assert_bool(b.is_glowing()).is_true()
	assert_array(shots).is_empty()
	_run(b, 1, Vector2(200, 0))
	assert_bool(b.is_glowing()).is_false()
	assert_array(shots).has_size(1)
	_run(b, 60, Vector2(200, 0))
	assert_array(shots).has_size(1)


func test_shot_goes_where_the_player_was_when_the_glow_began() -> void:
	var b: ShooterBrain = _brain()
	var shots: Array = _record(b.fired)
	b.tick(DT, HERE, Vector2(200, 0), true)
	# The player walks away during the glow; the shot does not follow.
	for i: int in 30:
		b.tick(DT, HERE, Vector2(200, 10.0 * i), true)
	assert_array(shots).has_size(1)
	assert_vector(shots[0] as Vector2).is_equal(Vector2(200, 0))


func test_2_2_s_from_shot_to_shot() -> void:
	var b: ShooterBrain = _brain()
	var times: Array[float] = []
	var t: Array[float] = [0.0]
	b.fired.connect(func(_p: Vector2) -> void: times.append(t[0]))
	for i: int in 60 * 7:
		t[0] += DT
		b.tick(DT, HERE, Vector2(200, 0), true)
	assert_int(times.size()).is_equal(3)
	assert_float(times[1] - times[0]).is_equal_approx(2.2, 0.001)
	assert_float(times[2] - times[1]).is_equal_approx(2.2, 0.001)


func test_strafe_flips_after_a_shot() -> void:
	var b: ShooterBrain = _brain()
	var before: float = b.strafe_sign
	# The glow starts on the first tick and fires 30 ticks later.
	_run(b, 31, Vector2(200, 0))
	assert_float(b.strafe_sign).is_equal(-before)


func test_glow_progress_runs_0_to_1() -> void:
	var b: ShooterBrain = _brain()
	assert_float(b.glow_progress()).is_equal(0.0)
	_run(b, 1, Vector2(200, 0))
	_run(b, 15, Vector2(200, 0))
	assert_float(b.glow_progress()).is_equal_approx(0.5, 0.001)


func test_reset_stops_a_glow_and_readies_the_interval() -> void:
	var b: ShooterBrain = _brain()
	var shots: Array = _record(b.fired)
	_run(b, 10, Vector2(200, 0))
	b.reset()
	assert_bool(b.is_glowing()).is_false()
	assert_bool(b.interval.is_ready()).is_true()
	assert_array(shots).is_empty()
