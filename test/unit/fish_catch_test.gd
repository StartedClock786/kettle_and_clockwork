extends GdUnitTestSuite
## The eel lady's work at the river (Eel Lady Plan, part 1): [FishCatch], and
## what [CitizenBrain] does with a stop where there is work.

const DT: float = 1.0 / 60.0


func _tuning(count: int = 3) -> CitizenTuning:
	var t := CitizenTuning.new()
	t.catch_count = count
	return t


func _at_the_river() -> FishCatch:
	var c := FishCatch.new()
	c.river = RiverFish.new()
	c.bait = Vector2(7046, 6737)
	return c


func _run_until(c: FishCatch, t: CitizenTuning, phase: FishCatch.Phase, fish: int = 0) -> void:
	for i: int in 6000:
		if c.phase == phase and c.basket.size() == fish:
			return
		c.step(DT, t)
	fail("never came to phase %d with %d fish" % [phase, fish])


func test_the_shares_are_the_plans_and_can_be_tuned() -> void:
	var t := CitizenTuning.new()
	var on_disk: CitizenTuning = load("res://src/data/citizen_tuning.tres") as CitizenTuning
	for from: CitizenTuning in [t, on_disk]:
		assert_array([from.catch_eel, from.catch_roach, from.catch_trout]).is_equal([70.0, 20.0, 10.0])
	var count: Dictionary = {FishCatch.EEL: 0, FishCatch.ROACH: 0, FishCatch.TROUT: 0}
	for i: int in 1000:
		count[FishCatch.kind_for((i + 0.5) / 1000.0, t)] += 1
	assert_dict(count).is_equal({FishCatch.EEL: 700, FishCatch.ROACH: 200, FishCatch.TROUT: 100})
	t.catch_eel = 0.0
	t.catch_roach = 0.0
	assert_str(FishCatch.kind_for(0.0, t)).is_equal("fish_trout")
	t.catch_trout = 0.0
	assert_str(FishCatch.kind_for(0.5, t)).is_equal("fish_eel")


func test_one_fish_at_a_time_from_the_hands_into_the_basket() -> void:
	var t: CitizenTuning = _tuning()
	var c := _at_the_river()
	c.begin(t)
	assert_bool(c.on_ground).is_true()
	var seen: Array[StringName] = []
	var last: FishCatch.Phase = c.phase
	var phases: Array[int] = [last]
	for i: int in 6000:
		var in_hand: StringName = c.in_hand
		var had: int = c.basket.size()
		c.step(DT, t)
		assert_int(c.basket.size() - had).is_between(0, 1)
		if c.basket.size() > had:
			seen.append(in_hand)
		if c.phase != last:
			last = c.phase
			phases.append(last)
		if not c.is_working():
			break
	assert_array(c.basket).is_equal(seen)
	assert_int(c.basket.size()).is_equal(3)
	assert_bool(c.done).is_true()
	assert_bool(c.on_ground).is_false()
	const P := FishCatch.Phase
	var each: Array[int] = [P.READY, P.REACH, P.GRAB, P.HOLD, P.WRIGGLE, P.SHOW, P.STOW]
	assert_array(phases).is_equal([P.PUT_DOWN] + each + each + each + [P.PICK_UP, P.NONE])


func test_a_fright_in_any_phase_keeps_the_basket_and_the_catch() -> void:
	var t: CitizenTuning = _tuning()
	for phase: FishCatch.Phase in FishCatch.Phase.values():
		if phase in [FishCatch.Phase.NONE, FishCatch.Phase.TAKE_NET, FishCatch.Phase.PUT_NET]:
			continue  # those two: with the net, in eel_lady_rules_test
		var c := _at_the_river()
		c.begin(t)
		var fish: int = {FishCatch.Phase.PUT_DOWN: 0, FishCatch.Phase.PICK_UP: 3}.get(phase, 1)
		_run_until(c, t, phase, fish)
		var had: Array[StringName] = c.basket.duplicate()
		c.startle(t)
		assert_bool(c.on_ground).is_false()
		assert_str(c.in_hand).is_empty()
		assert_array(c.basket).is_equal(had)
		assert_bool(c.done).is_equal(phase == FishCatch.Phase.PICK_UP)
		# Back at the river she catches only what is missing.
		c.begin(t)
		_run_until(c, t, FishCatch.Phase.NONE, 3)
		assert_array(c.basket.slice(0, had.size())).is_equal(had)
		assert_bool(c.done).is_true()


func test_sold_it_is_empty_and_the_next_trip_begins() -> void:
	var t: CitizenTuning = _tuning(1)
	var c := _at_the_river()
	c.begin(t)
	_run_until(c, t, FishCatch.Phase.NONE, 1)
	c.begin(t)
	assert_bool(c.is_working()).is_false()
	c.sell()
	assert_array(c.basket).is_empty()
	c.begin(t)
	assert_bool(c.is_working()).is_true()


func test_her_dice_never_touch_the_games() -> void:
	seed(99)
	var want: float = randf()
	seed(99)
	var t: CitizenTuning = _tuning()
	var c := _at_the_river()
	c.begin(t)
	_run_until(c, t, FishCatch.Phase.NONE, 3)
	assert_float(randf()).is_equal(want)


## No fish from nothing (29 Dec 2026): what she has was in the river, right where
## she reached for it, and it is there no more.
func test_every_fish_comes_out_of_the_river() -> void:
	for net: bool in [false, true]:
		var t: CitizenTuning = _tuning(5)
		var c: FishCatch = _at_the_river()
		c.heroes = [Vector2(7100, 6640)]
		c.sell(net)
		if net:
			c.net_at = FishCatch.Net.BASKET
		c.begin(t)
		var landed: int = 0
		for i: int in 60 * 120:
			var called: Array[RiverFish.Fish] = c.called.duplicate()
			var from: Array = called.map(func(f: RiverFish.Fish) -> Vector2: return f.at)
			c.step(DT, t)
			var got: Array[StringName] = c.in_net.duplicate()
			if c.in_hand != &"":
				got.append(c.in_hand)
			if c.phase == FishCatch.Phase.HOLD and not called.is_empty():
				landed += got.size()
				assert_int(got.size()).is_equal(called.size())
				for k: int in called.size():
					assert_str(got[k]).is_equal(called[k].kind)
					assert_float(from[k].distance_to(c.bait)).is_less(35.0)
					assert_float(called[k].at.distance_to(c.heroes[0])).is_greater_equal(RiverFish.UNSEEN)
			if not c.is_working():
				break
		assert_bool(c.done).is_true()
		assert_int(landed).is_equal(c.basket.size())
		assert_bool(c.river.fish.any(func(f: RiverFish.Fish) -> bool: return f.called)).is_false()


func test_without_a_fish_she_waits_and_catches_nothing() -> void:
	var t: CitizenTuning = _tuning()
	for river: bool in [false, true]:
		var c: FishCatch = _at_the_river()
		c.river.fish.clear()
		if not river:
			c.river = null
		c.begin(t)
		for i: int in 60 * 30:
			c.step(DT, t)
		assert_int(c.phase).is_equal(FishCatch.Phase.REACH)
		assert_array(c.basket).is_empty()
		c.river = RiverFish.new()
		_run_until(c, t, FishCatch.Phase.NONE, 3)


func test_a_fright_lets_the_called_fish_go() -> void:
	var t: CitizenTuning = _tuning()
	var c: FishCatch = _at_the_river()
	c.begin(t)
	_run_until(c, t, FishCatch.Phase.GRAB)
	var f: RiverFish.Fish = c.called[0]
	c.startle(t)
	assert_bool(f.called).is_false()
	assert_float(f.fright).is_greater(0.0)
	assert_array(c.called).is_empty()


# --- the round ---

## Out along the top, back along nearly the same way: stop 2 is the work.
func _brain() -> CitizenBrain:
	var b := CitizenBrain.new(Rect2(), [Vector2.ZERO, Vector2(0, 100), Vector2(0, 200),
		Vector2(5, 200), Vector2(5, 100)])
	b.pauses = [1.0, 0.0, 1.0, 0.0, 1.0]
	b.work_stop = 2
	return b


func _scare_at(b: CitizenBrain, pos: Vector2) -> void:
	b.alarm(pos + Vector2(b.scatter_radius, 0))
	for i: int in 400:
		b.step(pos, DT)
		if not b.is_scattering():
			return


func test_after_a_fright_it_goes_on_on_the_right_side_of_its_work() -> void:
	for y: float in [10.0, 90.0, 150.0, 199.0]:
		var b: CitizenBrain = _brain()
		_scare_at(b, Vector2(4, y))
		assert_int(b.target_index).is_between(1, 2)
		b.work_done = true
		_scare_at(b, Vector2(1, y))
		assert_bool(b.target_index in [3, 4, 0]).is_true()


func test_the_pause_waits_for_the_work() -> void:
	var b: CitizenBrain = _brain()
	b.target_index = 2
	b.step(Vector2(0, 200), DT)
	b.busy = true
	for i: int in 600:
		b.step(Vector2(0, 200), DT)
	assert_bool(b.is_pausing()).is_true()
	b.busy = false
	for i: int in 70:
		b.step(Vector2(0, 200), DT)
	assert_int(b.target_index).is_equal(3)


func test_it_waits_at_its_own_door_instead_of_going_round_again() -> void:
	var b: CitizenBrain = _brain()
	b.work_done = true
	b.target_index = 0
	for i: int in 300:
		b.step(Vector2(0, 25), DT)
	assert_int(b.target_index).is_equal(0)


func test_it_waits_for_someone_in_the_way_and_gives_up_only_from_afar() -> void:
	var b: CitizenBrain = _brain()
	b.target_index = 2
	for i: int in 300:
		b.step(Vector2(0, 180), DT)
	assert_int(b.target_index).is_equal(2)
	assert_bool(b.work_done).is_false()
	for i: int in 30:
		b.step(Vector2(0, 120), DT)
	assert_int(b.target_index).is_equal(3)
	assert_bool(b.work_done).is_true()
