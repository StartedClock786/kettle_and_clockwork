extends GdUnitTestSuite
## The gulls' rules ([GullBrain]): they fly from perch to perch, up from whoever
## comes close, and not down to where somebody is.

const DT: float = 1.0 / 60.0

var _shy_of: Array[Vector2] = []
var _walkers: Array[Vector2] = []


func before_test() -> void:
	_shy_of = []
	_walkers = []


## A post, the ground, and a crate.
func _brain() -> GullBrain:
	var perches: Array[GullBrain.Perch] = [GullBrain.Perch.new(Vector2.ZERO, 26.0, 1.0),
		GullBrain.Perch.new(Vector2(500, 60), 0.0, -1.0), GullBrain.Perch.new(Vector2(-400, 0), 70.0, 1.0)]
	var out := GullBrain.new(perches)
	out.dice.seed = 7
	return out


func _tick(b: GullBrain) -> void:
	b.step(DT, _shy_of, _walkers)


## Ticks until [param what] holds; fails after [param longest] seconds.
func _until(b: GullBrain, what: Callable, longest: float = 60.0) -> void:
	for i: int in roundi(longest / DT):
		if what.call():
			return
		_tick(b)
	fail("it never happened")


func _sits_on(b: GullBrain, index: int) -> bool:
	return b.state == GullBrain.State.SIT and b.target == index


func test_it_visits_every_perch_and_screeches() -> void:
	var b: GullBrain = _brain()
	var been: Dictionary = {}
	var cried: bool = false
	for i: int in roundi(300.0 / DT):
		_tick(b)
		cried = cried or b.pose() == &"cry"
		if b.state == GullBrain.State.SIT:
			been[b.target] = true
			assert_vector(b.pos).is_equal(b.perches[b.target].at)
			assert_float(b.height).is_equal(b.perches[b.target].height)
	assert_int(been.size()).is_equal(3)
	assert_bool(cried).is_true()


func test_it_never_jumps_and_never_flies_under_the_ground() -> void:
	var b: GullBrain = _brain()
	for i: int in roundi(120.0 / DT):
		var pos: Vector2 = b.pos
		var height: float = b.height
		# Somebody walks about and scares it now and then, also in the air.
		_shy_of = [Vector2(600.0 * sin(i * DT * 0.7), 0.0)]
		_tick(b)
		assert_float(b.pos.distance_to(pos)).is_less(GullBrain.FAST * DT * 1.6)
		assert_float(absf(b.height - height)).is_less(12.0)
		assert_float(b.height).is_greater_equal(0.0)


func test_a_hero_sends_it_up_and_it_looks_where_it_flies() -> void:
	var b: GullBrain = _brain()
	_shy_of = [Vector2(GullBrain.SHY + 5.0, 0)]
	_tick(b)
	assert_int(b.state).is_equal(GullBrain.State.SIT)
	_shy_of = [Vector2(GullBrain.SHY - 5.0, 0)]
	_tick(b)
	assert_str(b.pose()).is_equal("fly")
	for i: int in 20:
		_tick(b)
	assert_float(b.height).is_greater(26.0)
	assert_float(b.look).is_equal(signf(b.perches[b.target].at.x))


func test_it_does_not_come_down_beside_a_hero() -> void:
	for hero: int in [1, 2]:
		var b: GullBrain = _brain()
		_shy_of = [b.perches[hero].at]
		_until(b, func() -> bool: return b.state == GullBrain.State.FLY)
		assert_int(b.target).is_equal(3 - hero)


func test_it_turns_away_in_the_air_when_somebody_steps_in() -> void:
	var b: GullBrain = _brain()
	_until(b, func() -> bool: return b.state == GullBrain.State.FLY and b.way > 0.4)
	var first: int = b.target
	_shy_of = [b.perches[first].at]
	_tick(b)
	assert_int(b.target).is_not_equal(first)
	_until(b, func() -> bool: return b.state == GullBrain.State.SIT, 10.0)
	assert_int(b.target).is_not_equal(first)


func test_with_people_everywhere_it_goes_where_they_are_furthest() -> void:
	var b: GullBrain = _brain()
	_shy_of = [Vector2(10, 0), Vector2(500, 60), Vector2(-440, 0)]
	_tick(b)
	assert_int(b.target).is_equal(2)


func test_a_citizen_or_a_cat_bothers_it_only_on_the_ground() -> void:
	var b: GullBrain = _brain()
	_walkers = [Vector2(10, 0)]
	_tick(b)
	assert_bool(_sits_on(b, 0)).is_true()
	_walkers = []
	_until(b, func() -> bool: return _sits_on(b, 1), 300.0)
	assert_bool(b.on_ground()).is_true()
	_walkers = [Vector2(520, 60)]
	_tick(b)
	assert_int(b.state).is_equal(GullBrain.State.FLY)


func test_after_a_blow_it_stays_away_until_all_is_calm() -> void:
	var b: GullBrain = _brain()
	b.frighten(Vector2(500, 60), 200.0, 3.0)
	assert_bool(b._is_free(1, _shy_of, _walkers, 1.0)).is_false()
	assert_bool(b._is_free(0, _shy_of, _walkers, 1.0)).is_true()
	b.frighten(Vector2(20, 0), 200.0, 3.0)
	_tick(b)
	assert_int(b.state).is_equal(GullBrain.State.FLY)
	for i: int in roundi(3.1 / DT):
		_tick(b)
	assert_bool(b._is_free(0, _shy_of, _walkers, 1.0)).is_true()
