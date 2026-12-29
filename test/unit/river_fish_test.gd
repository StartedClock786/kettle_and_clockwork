extends GdUnitTestSuite
## The fish that swim in the Wharf's rivers (29 Dec 2026).

const DT: float = 1.0 / 30.0
const EEL_SPOT := Vector2(7046, 6737)


func _river(p_seed: int = 5) -> RiverFish:
	var r := RiverFish.new()
	r.dice.seed = p_seed
	r.restock()
	return r


func _wet(at: Vector2) -> bool:
	# Under the Stair Bridge the river is narrow and nobody sees it.
	return RiverCourse.BRIDGE.grow(40.0).has_point(at) or RiverCourse.inside(at) > 4.0


func test_all_three_kinds_live_at_her_place_and_in_the_east_river() -> void:
	var near: Dictionary = {}
	var east: int = 0
	for f: RiverFish.Fish in _river().fish:
		if f.at.distance_to(EEL_SPOT) < 400.0:
			near[f.kind] = int(near.get(f.kind, 0)) + 1
		east += int(f.at.x > RiverCourse.EAST.x)
	assert_int(near.size()).is_equal(3)
	assert_int(near[FishCatch.EEL]).is_greater_equal(5)
	assert_int(east).is_greater(4)


func test_they_stay_in_the_water_and_on_their_stretch_without_jumps() -> void:
	var r: RiverFish = _river()
	var heroes: Array[Vector2] = []
	for x: int in range(3300, 11400, 900):
		heroes.append(Vector2(x, 6700))
	heroes.append(Vector2(10900, 7400))
	heroes.append(Vector2(10900, 8000))
	for i: int in 30 * 40:
		var was: Array = r.fish.map(func(f: RiverFish.Fish) -> Vector2: return f.at)
		var waders: Array[Vector2] = []
		if i % 300 > 200:
			waders = [EEL_SPOT, Vector2(4060, 6760)]
		r.step(DT, heroes, waders)
		for k: int in r.fish.size():
			var f: RiverFish.Fish = r.fish[k]
			if not _wet(f.at) or f.at.distance_to(was[k]) > RiverFish.DART * DT + 0.1 \
					or absf(RiverFish._s(f) - f.home) > 900.0:
				fail("%s of %d at %s, from %s" % [f.kind, f.home, f.at, was[k]])
				return


func test_they_dart_away_from_a_wader() -> void:
	var r: RiverFish = _river()
	var f: RiverFish.Fish = r.fish[0]
	var hero: Vector2 = f.at + Vector2(20, 0)
	for i: int in 30:
		r.step(DT, [hero], [hero])
	assert_float(f.at.distance_to(hero)).is_greater(RiverFish.FEAR)


func test_far_from_every_hero_they_lie_still() -> void:
	var r: RiverFish = _river()
	var was: Vector2 = r.fish[0].at
	r.step(1.0, [Vector2(3300, 6500)], [])
	assert_vector(r.fish[0].at).is_equal(was)


func test_a_called_fish_comes_to_her_soon_and_through_the_water() -> void:
	var r: RiverFish = _river()
	for kind: StringName in [FishCatch.EEL, FishCatch.ROACH, FishCatch.TROUT]:
		var f: RiverFish.Fish = r.call_fish(kind, EEL_SPOT)
		assert_str(f.kind).is_equal(kind)
		var time: float = 0.0
		while not r.lure(f, EEL_SPOT, 1.0, DT):
			time += DT
			assert_float(time).is_less(5.0)
			assert_bool(_wet(f.at)).is_true()


func test_for_each_one_taken_another_comes_unseen_and_swims_home() -> void:
	var r: RiverFish = _river()
	var count: int = r.fish.size()
	var heroes: Array[Vector2] = [Vector2(7100, 6640), Vector2(7300, 6500)]
	var f: RiverFish.Fish = r.call_fish(FishCatch.EEL, EEL_SPOT)
	r.take(f, heroes)
	assert_int(r.fish.size()).is_equal(count)
	assert_bool(f.called).is_false()
	for h: Vector2 in heroes:
		assert_float(f.at.distance_to(h)).is_greater_equal(RiverFish.UNSEEN)
	assert_bool(_wet(f.at)).is_true()
	for i: int in 30 * 25:
		r.step(DT, heroes, [])
	assert_float(absf(f.at.x - f.home)).is_less_equal(RiverFish.ROAM * 1.4)


func test_their_dice_never_touch_the_games() -> void:
	seed(99)
	var want: float = randf()
	seed(99)
	var r := RiverFish.new()
	for i: int in 200:
		r.step(DT, [EEL_SPOT], [EEL_SPOT])
	assert_float(randf()).is_equal(want)
