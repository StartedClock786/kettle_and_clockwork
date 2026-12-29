extends GdUnitTestSuite
## The street cats' rules ([CatBrain]): their rounds, the mouse that always gets
## away, the cork float, the stolen fish, and running from a fight.

const DT: float = 1.0 / 60.0

var _pos: Vector2


func _brain(does: StringName, look: float = 1.0) -> CatBrain:
	var stops: Array[CatBrain.Stop] = [CatBrain.Stop.new(Vector2.ZERO),
		CatBrain.Stop.new(Vector2(500, 0), does, look, Vector2(500 + look * 250.0, -40)),
		CatBrain.Stop.new(Vector2(500, 200), &"eat", 1.0)]
	var out := CatBrain.new(stops)
	out.dice.seed = 7
	_pos = Vector2.ZERO
	return out


func _tick(b: CatBrain, threats: Array[Vector2] = [], heroes: Array[Vector2] = []) -> void:
	_pos += b.step(_pos, DT, threats, heroes)


## Ticks until [param what] holds; fails after [param longest] seconds.
func _until(b: CatBrain, what: Callable, longest: float = 60.0) -> void:
	for i: int in roundi(longest / DT):
		if what.call():
			return
		_tick(b)
	fail("it never happened")


func test_it_walks_its_round_and_does_something_at_each_stop() -> void:
	for does: StringName in [&"rest", &"sleep", &"play", &"hunt", &"fish", &"eat"]:
		var b: CatBrain = _brain(does)
		_until(b, func() -> bool: return b.target == 1 and b.pose() != &"")
		assert_float(_pos.x).is_equal_approx(500.0, CatBrain.REACH + 0.5)
		_until(b, func() -> bool: return b.target == 0, 120.0)
		_until(b, func() -> bool: return b.target == 1)


func test_the_mouse_always_gets_away() -> void:
	for look: float in [1.0, -1.0]:
		var b: CatBrain = _brain(&"hunt", look)
		_until(b, func() -> bool: return b.mouse.out)
		assert_vector(b.mouse.at).is_not_equal(b.mouse_spot(b.stops[1]))
		_until(b, func() -> bool: return b.pose() == &"leap")
		var spot: Vector2 = b.mouse_spot(b.stops[1])
		while b.pose() == &"leap":
			_tick(b)
			assert_float(b.mouse.at.distance_to(_pos)).is_greater(CatBrain.PAWS)
		# Its paws are where the mouse was.
		assert_str(b.pose()).is_equal("land")
		assert_float(_pos.x + look * CatBrain.PAWS).is_equal_approx(spot.x, 2.0)
		_until(b, func() -> bool: return not b.mouse.out, 3.0)


func test_a_hero_scares_the_mouse_and_the_cat_rests_instead() -> void:
	var b: CatBrain = _brain(&"hunt")
	_until(b, func() -> bool: return b.mouse.out and not b.mouse.is_running())
	var hero: Array[Vector2] = [b.mouse.at + Vector2(30, 0)]
	while b.state == CatBrain.State.WALK:
		_tick(b, [], hero)
	assert_bool(b.mouse.out).is_false()
	assert_str(b.pose()).is_equal("sit")


func test_the_float_comes_back_to_its_place_even_after_a_fright() -> void:
	var b: CatBrain = _brain(&"play")
	var home: Vector2 = b.toy
	_until(b, func() -> bool: return b.pose() == &"roll")
	assert_vector(b.toy).is_equal_approx(home, Vector2(2, 2))
	# Frightened while the float lies on the far side, it goes on from there.
	b = _brain(&"play")
	_until(b, func() -> bool: return b.pose() == &"leap")
	_tick(b, [_pos + Vector2(-10, 0)])
	assert_float(b.toy.x).is_greater(home.x + 40.0)
	_until(b, func() -> bool: return b.pose() == &"bat", 90.0)
	assert_float(b.toy.x - _pos.x).is_equal_approx(-CatBrain.TOY_AHEAD, 2.0)
	_until(b, func() -> bool: return b.pose() == &"land")
	assert_vector(b.toy).is_equal_approx(home, Vector2(2, 2))


func test_no_fish_comes_from_nothing() -> void:
	var b: CatBrain = _brain(&"fish")
	b.basket = Vector2(600, 0)
	# Nothing in the basket: it waits, and leaves without one.
	_until(b, func() -> bool: return b.target == 2, 90.0)
	assert_str(b.carrying).is_empty()
	# There is one: it goes there, and has only what it is given.
	b = _brain(&"fish")
	b.basket = Vector2(600, 0)
	b.fish_there = true
	_until(b, func() -> bool: return b.at_basket)
	assert_float(_pos.distance_to(b.basket)).is_less(40.0)
	assert_str(b.carrying).is_empty()
	b.take_fish(&"fish_roach")
	_until(b, func() -> bool: return b.pose() == &"eat")
	assert_str(b.carrying).is_equal("fish_roach")
	_until(b, func() -> bool: return b.pose() == &"wash")
	assert_str(b.carrying).is_empty()


func test_it_gives_up_when_the_basket_is_lifted() -> void:
	var b: CatBrain = _brain(&"fish")
	b.basket = Vector2(700, 0)
	b.fish_there = true
	_until(b, func() -> bool: return b.state == CatBrain.State.SNATCH)
	b.fish_there = false
	_tick(b)
	assert_int(b.target).is_equal(2)
	assert_str(b.carrying).is_empty()


func test_it_runs_from_a_fight_and_comes_back() -> void:
	var b: CatBrain = _brain(&"sleep")
	_until(b, func() -> bool: return b.pose() == &"sleep")
	var enemy: Array[Vector2] = [_pos + Vector2(-60, 10)]
	for i: int in 180:
		_tick(b, enemy)
	assert_bool(b.is_fleeing()).is_true()
	assert_float(_pos.distance_to(enemy[0])).is_greater(195.0)
	_until(b, func() -> bool: return b.pose() == &"sleep", 90.0)


func test_it_never_runs_into_the_water() -> void:
	var b: CatBrain = _brain(&"sleep")
	b.can_stand = func(at: Vector2) -> bool: return at.y < 20.0
	_until(b, func() -> bool: return b.pose() == &"sleep")
	var enemy: Array[Vector2] = [_pos + Vector2(0, -40)]
	for i: int in 240:
		_tick(b, enemy)
		assert_float(_pos.y).is_less(20.0)
	assert_float(_pos.distance_to(enemy[0])).is_greater(150.0)
