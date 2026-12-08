extends GdUnitTestSuite
## Slice 3 chunk 4: the Heavy and the stagger (plan section 4.4). Its stats
## and layers, the 0.9 s wind-up then a 60 px slam 30 px ahead for 22, 2.5 s
## between slams, immunity to normal knockback, the charged Shockwave's
## 1.2 s stagger that cancels a wind-up (the tap wave and punches do not
## stagger), normal damage while staggered, and the matchups with bleed x1.5.
##
## The player and the Heavy have their own physics processing switched off,
## so only the ticks the test drives happen. Hitboxes still poll in their own
## physics step, so a tick that must land a hit also waits a physics frame.

const DT: float = 1.0 / 60.0
const RIG: String = "res://scenes/player_rig.tscn"
const HEAVY: String = "res://scenes/heavy.tscn"
const WALKER: String = "res://scenes/walker.tscn"
const ORIGIN: Vector2 = Vector2(400, 400)
const HP: float = 160.0
const SLAM: float = 22.0
## 0.9 s at 60 ticks/s: the wind-up starts on the first tick, the slam
## goes live on tick 55.
const WINDUP_TICKS: int = 54
## Extra physics frames for a newly active hitbox to see its overlaps.
const SETTLE: int = 2


func after_test() -> void:
	Tuning.load_all()


## A frozen rig at ORIGIN; [param first] is active.
func _rig(first: StringName = &"brute", second: StringName = &"gunslinger") -> Player:
	var p: Player = scene_runner(RIG).scene() as Player
	p.set_physics_process(false)
	p.global_position = ORIGIN
	var ids: Array[StringName] = [first, second]
	p.setup_party(ids)
	return p


## A frozen Heavy at [param offset] from ORIGIN.
func _heavy(offset: Vector2) -> Heavy:
	var h: Heavy = auto_free(load(HEAVY).instantiate()) as Heavy
	add_child(h)
	h.set_physics_process(false)
	h.global_position = ORIGIN + offset
	return h


## A hit from [param source] (hero [param hero]) for [param damage].
func _hit(source: Node2D, hero: StringName, damage: float, knockback: float = 0.0,
		staggers: bool = false) -> Hitbox:
	var hb: Hitbox = auto_free(Hitbox.new()) as Hitbox
	hb.source = source
	hb.source_id = hero
	hb.damage = damage
	hb.knockback = knockback
	hb.staggers = staggers
	return hb


func _hp(p: Player) -> float:
	return p.party.active_slot().health.current


func _tick(h: Heavy, ticks: int) -> void:
	for i: int in ticks:
		h.step(DT)


## Ticks the Heavy and waits a physics frame after each tick; then waits
## [constant SETTLE] more frames (the Heavy is not ticked, so a live slam
## stays live), because a hitbox that just switched on needs a frame before
## the physics server reports its overlaps.
func _tick_frame(h: Heavy, ticks: int = 1) -> void:
	for i: int in ticks:
		h.step(DT)
		await get_tree().physics_frame
	for i: int in SETTLE:
		await get_tree().physics_frame


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## Drives the rig (Brute active) like the Shockwave tests do.
func _drive(p: Player, ticks: int, skill: bool = false, aim: Vector2 = Vector2.ZERO,
		attack: bool = false) -> void:
	for i: int in ticks:
		p.step(DT, Vector2.ZERO, aim, false, false, attack, skill)
		await get_tree().physics_frame


func _charged(p: Player, aim: Vector2) -> void:
	await _drive(p, 48, true, aim)
	await _drive(p, 1, false, aim)
	await _drive(p, 10)


func _tap(p: Player, aim: Vector2) -> void:
	await _drive(p, 1, true, aim)
	await _drive(p, 1, false, aim)
	await _drive(p, 10)


# --- setup ---

func test_heavy_uses_the_heavy_stats_and_layers() -> void:
	var h: Heavy = _heavy(Vector2(300, 0))
	assert_str(String(h.enemy_id)).is_equal("heavy")
	assert_float(h.health.max_hp).is_equal(HP)
	assert_float(h.stats.move_speed).is_equal(45.0)
	assert_bool(h.stats.knockback_immune).is_true()
	assert_bool(h.is_in_group(&"enemies")).is_true()
	assert_int(h.collision_layer).is_equal(CollisionLayers.ENEMIES)


func test_walks_at_45_px_per_s_toward_a_player_out_of_range() -> void:
	_rig()
	var h: Heavy = _heavy(Vector2(300, 0))
	_tick(h, 60)
	assert_float(h.global_position.x).is_equal_approx(ORIGIN.x + 255.0, 0.5)
	assert_int(h.heavy.state).is_equal(HeavyCycle.State.CHASE)


# --- the slam ---

func test_windup_0_9_s_then_the_slam_deals_22() -> void:
	var p: Player = _rig(&"gunslinger", &"brute")
	var h: Heavy = _heavy(Vector2(60, 0))
	var full: float = _hp(p)
	_tick(h, WINDUP_TICKS)
	await _frames(SETTLE)
	assert_int(h.heavy.state).is_equal(HeavyCycle.State.WINDUP)
	assert_float(_hp(p)).is_equal(full)
	await _tick_frame(h, 1)
	# The Gunslinger takes the Heavy's slam at x1.2.
	assert_float(full - _hp(p)).is_equal_approx(SLAM * 1.2, 0.001)


func test_the_brute_takes_the_slam_at_0_85() -> void:
	var p: Player = _rig()
	var h: Heavy = _heavy(Vector2(60, 0))
	var full: float = _hp(p)
	_tick(h, WINDUP_TICKS)
	await _tick_frame(h, 1)
	assert_float(full - _hp(p)).is_equal_approx(SLAM * 0.85, 0.001)


func test_the_slam_is_a_60_px_circle_30_px_ahead() -> void:
	var p: Player = _rig()
	var h: Heavy = _heavy(Vector2(60, 0))
	var points: Array[Vector2] = []
	h.slammed.connect(func(at: Vector2) -> void: points.append(at))
	_tick(h, WINDUP_TICKS + 1)
	assert_array(points).has_size(1)
	assert_vector(points[0]).is_equal_approx(ORIGIN + Vector2(30, 0), Vector2(0.01, 0.01))
	var circle: CircleShape2D = (h.get_node("Hitbox/CollisionShape2D") as CollisionShape2D).shape \
			as CircleShape2D
	assert_float(circle.radius).is_equal(60.0)
	assert_vector((h.get_node("Hitbox") as Hitbox).position).is_equal_approx(
		Vector2(-30, 0), Vector2(0.01, 0.01))
	assert_bool(p != null).is_true()


func test_the_slam_reads_the_live_damage() -> void:
	var p: Player = _rig()
	var h: Heavy = _heavy(Vector2(60, 0))
	h.stats.damage = 30.0
	var full: float = _hp(p)
	_tick(h, WINDUP_TICKS)
	await _tick_frame(h, 1)
	assert_float(full - _hp(p)).is_equal_approx(30.0 * 0.85, 0.001)


func test_the_slam_reads_the_live_radius() -> void:
	_rig()
	var h: Heavy = _heavy(Vector2(60, 0))
	h.stats.slam_radius = 90.0
	_tick(h, WINDUP_TICKS + 1)
	var circle: CircleShape2D = (h.get_node("Hitbox/CollisionShape2D") as CollisionShape2D).shape \
			as CircleShape2D
	assert_float(circle.radius).is_equal(90.0)


func test_stepping_out_of_the_circle_during_the_windup_dodges_it() -> void:
	var p: Player = _rig()
	var h: Heavy = _heavy(Vector2(60, 0))
	var full: float = _hp(p)
	_tick(h, 1)
	# The slam stays aimed where the wind-up began; the player walks behind it.
	p.global_position = ORIGIN + Vector2(160, 0)
	_tick(h, WINDUP_TICKS - 1)
	await _tick_frame(h, 1)
	assert_int(h.heavy.state).is_equal(HeavyCycle.State.SLAM)
	assert_float(_hp(p)).is_equal(full)


func test_it_stands_still_during_the_windup() -> void:
	_rig()
	var h: Heavy = _heavy(Vector2(60, 0))
	_tick(h, 1)
	var at: Vector2 = h.global_position
	_tick(h, 40)
	assert_vector(h.global_position).is_equal(at)


func test_slams_are_2_5_s_apart() -> void:
	_rig()
	# No physics frames: the slam never polls, only its timing is tested.
	var h: Heavy = _heavy(Vector2(60, 0))
	var at: Array[int] = []
	var tick: Array[int] = [0]
	h.slammed.connect(func(_p: Vector2) -> void: at.append(tick[0]))
	for t: int in range(1, 330):
		tick[0] = t
		h.step(DT)
	assert_array(at).is_equal([55, 205])


# --- knockback ---

func test_normal_knockback_is_ignored() -> void:
	var p: Player = _rig()
	var h: Heavy = _heavy(Vector2(200, 0))
	var w: Walker = auto_free(load(WALKER).instantiate()) as Walker
	add_child(w)
	w.set_physics_process(false)
	w.global_position = ORIGIN + Vector2(0, 200)
	h.dormant = true
	w.dormant = true
	var h_at: Vector2 = h.global_position
	var w_at: Vector2 = w.global_position
	h.receive_hit(_hit(p, &"brute", 5.0, 300.0))
	w.receive_hit(_hit(p, &"brute", 5.0, 300.0))
	_tick(h, 12)
	for i: int in 12:
		w.step(DT)
	assert_vector(h.global_position).is_equal(h_at)
	assert_float(w.global_position.distance_to(w_at)).is_greater(20.0)


# --- stagger ---

func test_the_charged_shockwave_staggers_and_cancels_the_windup() -> void:
	var p: Player = _rig()
	var h: Heavy = _heavy(Vector2(60, 0))
	_tick(h, 1)
	assert_int(h.heavy.state).is_equal(HeavyCycle.State.WINDUP)
	var interrupted: Array = []
	h.staggered.connect(func(i: bool) -> void: interrupted.append(i))
	var at: Vector2 = h.global_position
	await _charged(p, Vector2.RIGHT)
	assert_bool(h.is_staggered()).is_true()
	assert_array(interrupted).is_equal([true])
	# 35 at Brute x1.00; the wave's knockback does not move it.
	assert_float(h.health.current).is_equal_approx(HP - 35.0, 0.001)
	assert_vector(h.global_position).is_equal(at)
	var full: float = _hp(p)
	# The cancelled slam never lands; 1.2 s later it chases again.
	_tick(h, 71)
	await _frames(SETTLE)
	assert_bool(h.is_staggered()).is_true()
	assert_vector(h.global_position).is_equal(at)
	assert_float(_hp(p)).is_equal(full)
	_tick(h, 1)
	assert_bool(h.is_staggered()).is_false()


func test_the_tap_wave_does_not_stagger() -> void:
	var p: Player = _rig()
	var h: Heavy = _heavy(Vector2(60, 0))
	_tick(h, 1)
	await _tap(p, Vector2.RIGHT)
	assert_float(h.health.current).is_equal_approx(HP - 20.0, 0.001)
	assert_bool(h.is_staggered()).is_false()
	assert_int(h.heavy.state).is_equal(HeavyCycle.State.WINDUP)


func test_a_punch_does_not_stagger() -> void:
	var p: Player = _rig()
	var h: Heavy = _heavy(Vector2(40, 0))
	_tick(h, 1)
	await _drive(p, 1, false, Vector2.RIGHT, true)
	await _drive(p, 12, false, Vector2.RIGHT)
	assert_float(h.health.current).is_less(HP)
	assert_bool(h.is_staggered()).is_false()


func test_it_stands_still_while_staggered() -> void:
	_rig()
	var h: Heavy = _heavy(Vector2(300, 0))
	h.stagger()
	var at: Vector2 = h.global_position
	_tick(h, 71)
	assert_vector(h.global_position).is_equal(at)
	_tick(h, 2)
	assert_float(h.global_position.x).is_less(at.x)


func test_it_takes_normal_damage_while_staggered() -> void:
	var p: Player = _rig()
	var h: Heavy = _heavy(Vector2(200, 0))
	h.stagger()
	assert_bool(h.is_staggered()).is_true()
	h.receive_hit(_hit(p, &"brute", 10.0))
	assert_float(h.health.current).is_equal_approx(HP - 10.0, 0.001)


func test_a_staggering_hit_that_kills_does_not_stagger() -> void:
	var p: Player = _rig()
	var h: Heavy = _heavy(Vector2(200, 0))
	h.receive_hit(_hit(p, &"brute", HP, 0.0, true))
	assert_bool(h.alive).is_false()
	assert_bool(h.is_staggered()).is_false()


func test_other_enemies_ignore_a_staggering_hit() -> void:
	var p: Player = _rig()
	var w: Walker = auto_free(load(WALKER).instantiate()) as Walker
	add_child(w)
	w.set_physics_process(false)
	w.global_position = ORIGIN + Vector2(30, 0)
	for i: int in 3:
		w.step(DT)
	assert_int(w.cycle.state).is_equal(MeleeCycle.State.WINDUP)
	w.receive_hit(_hit(p, &"brute", 1.0, 0.0, true))
	assert_int(w.cycle.state).is_equal(MeleeCycle.State.WINDUP)


func test_death_resets_the_cycle_and_switches_the_slam_off() -> void:
	var p: Player = _rig()
	var h: Heavy = _heavy(Vector2(60, 0))
	_tick(h, WINDUP_TICKS + 1)
	assert_int(h.heavy.state).is_equal(HeavyCycle.State.SLAM)
	h.receive_hit(_hit(p, &"brute", HP))
	assert_int(h.heavy.state).is_equal(HeavyCycle.State.CHASE)
	assert_bool((h.get_node("Hitbox") as Hitbox).is_active()).is_false()


func test_stagger_reads_the_live_stagger_time() -> void:
	var h: Heavy = _heavy(Vector2(200, 0))
	h.stats.stagger_time = 2.0
	h.stagger()
	assert_float(h.heavy.stagger_remaining()).is_equal(2.0)


# --- matchups ---

func test_matchup_rows_apply() -> void:
	var p: Player = _rig()
	var h: Heavy = _heavy(Vector2(200, 0))
	h.receive_hit(_hit(p, &"gunslinger", 10.0))
	assert_float(h.health.current).is_equal_approx(HP - 8.0, 0.001)
	h.receive_hit(_hit(p, &"brute", 10.0))
	assert_float(h.health.current).is_equal_approx(HP - 18.0, 0.001)
	assert_float(Tuning.matchups.get_dealt(&"vampire", &"heavy")).is_equal(1.0)
	assert_float(Tuning.matchups.get_taken(&"vampire", &"heavy")).is_equal(1.15)
	assert_float(Tuning.matchups.get_taken(&"brute", &"heavy")).is_equal(0.85)
	assert_float(Tuning.matchups.get_taken(&"gunslinger", &"heavy")).is_equal(1.2)


func test_a_real_heavy_takes_bleed_times_1_5() -> void:
	var p: Player = _rig(&"vampire", &"brute")
	var h: Heavy = _heavy(Vector2(200, 0))
	h.add_bleed(1, p.active_stats(), p, &"vampire")
	h.tick_bleed(0.5)
	assert_float(HP - h.health.current).is_equal_approx(1.5 * 1.5, 0.0001)
