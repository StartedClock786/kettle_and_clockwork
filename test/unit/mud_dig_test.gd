extends GdUnitTestSuite
## The mud kid's work (Mud Kid Plan, part 1): [MudDig].

const DT: float = 1.0 / 60.0
const P := MudDig.Phase


func _dig(d: MudDig, t: CitizenTuning) -> Array[int]:
	var phases: Array[int] = []
	d.begin()
	for i: int in 6000:
		if not d.is_working():
			return phases
		if phases.is_empty() or phases.back() != d.phase:
			phases.append(d.phase)
		d.step(DT, t)
	fail("he never stops digging")
	return phases


func test_he_fills_his_sieve_as_often_as_tuned() -> void:
	var t := CitizenTuning.new()
	t.dig_scoops = 3
	t.dig_brass = 100.0
	var d := MudDig.new()
	var once: Array[int] = [P.READY, P.SCOOP, P.LIFT, P.SHAKE, P.FIND]
	var all: Array[int] = [P.TAKE_OFF]
	all.append_array(once + once + once)
	all.append(P.PUT_ON)
	assert_array(_dig(d, t)).is_equal(all)
	assert_bool(d.done).is_true()
	assert_array(d.found).is_equal([MudDig.BRASS, MudDig.BRASS, MudDig.BRASS])
	d.begin()
	assert_bool(d.is_working()).is_false()
	d.leave()
	d.begin()
	assert_bool(d.is_working()).is_true()


func test_an_empty_sieve_is_not_held_up() -> void:
	var t := CitizenTuning.new()
	t.dig_scoops = 1
	t.dig_brass = 0.0
	t.dig_nothing = 100.0
	var d := MudDig.new()
	assert_array(_dig(d, t)).is_equal([P.TAKE_OFF, P.READY, P.SCOOP, P.LIFT, P.SHAKE, P.PUT_ON])
	assert_array(d.found).is_empty()


func test_the_shares_are_the_same_on_disk_and_can_be_tuned() -> void:
	var on_disk: CitizenTuning = load("res://src/data/citizen_tuning.tres") as CitizenTuning
	for t: CitizenTuning in [CitizenTuning.new(), on_disk]:
		var count: Dictionary = {MudDig.NOTHING: 0, MudDig.NAIL: 0, MudDig.BUTTON: 0, MudDig.BRASS: 0}
		for i: int in 1000:
			count[MudDig.find_for((i + 0.5) / 1000.0, t)] += 1
		assert_dict(count).is_equal({MudDig.NOTHING: 350, MudDig.NAIL: 275, MudDig.BUTTON: 275, MudDig.BRASS: 100})


func test_a_fright_ends_it_and_he_keeps_what_he_has() -> void:
	var t := CitizenTuning.new()
	t.dig_brass = 100.0
	var d := MudDig.new()
	d.begin()
	while d.phase != P.FIND:
		d.step(DT, t)
	d.startle()
	assert_bool(d.is_working()).is_false()
	assert_bool(d.done).is_false()
	assert_array(d.found).has_size(1)
	d.sell()
	assert_array(d.found).is_empty()


func _finish(d: MudDig, t: CitizenTuning) -> void:
	for i: int in 200:
		d.step(DT, t)


func test_the_sieve_is_fetched_at_the_boat_and_left_there() -> void:
	var t := CitizenTuning.new()
	var d := MudDig.new()
	d.sieve_at = MudDig.Sieve.BOAT
	d.begin()
	assert_bool(d.is_working()).is_false()  # not without his sieve
	assert_bool(d.wants_boat()).is_true()
	d.begin_at_boat()
	assert_int(d.phase).is_equal(P.PUT_ON)
	assert_int(d.sieve_at).is_equal(MudDig.Sieve.HANDS)
	_finish(d, t)
	assert_int(d.sieve_at).is_equal(MudDig.Sieve.BACK)
	assert_bool(d.wants_boat()).is_false()
	d.trip_done = true
	d.leave()
	assert_bool(d.wants_boat()).is_true()
	d.begin_at_boat()
	assert_int(d.phase).is_equal(P.TAKE_OFF)
	d.startle()  # it is with him still, and he wants to leave it again
	assert_int(d.sieve_at).is_equal(MudDig.Sieve.BACK)
	d.begin_at_boat()
	_finish(d, t)
	assert_int(d.sieve_at).is_equal(MudDig.Sieve.BOAT)
	assert_bool(d.wants_boat()).is_false()
