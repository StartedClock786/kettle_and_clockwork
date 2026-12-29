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


func test_they_stay_in_the_water_without_jumps() -> void:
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
			if was[k].y > 8130.0:
				continue  # over the edge of the map: another comes in
			if not _wet(f.at) or (f.at.distance_to(was[k]) > RiverFish.DART * DT + 0.1 \
					and RiverFish._near(f.at, heroes, RiverFish.UNSEEN - 1.0)):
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
	var far: float = absf(f.at.x - f.home)
	for i: int in 30 * 15:
		r.step(DT, heroes, [])
	assert_float(absf(f.at.x - f.home)).is_less(far - 150.0)


func test_their_dice_never_touch_the_games() -> void:
	seed(99)
	var want: float = randf()
	seed(99)
	var r := RiverFish.new()
	for i: int in 200:
		r.step(DT, [EEL_SPOT], [EEL_SPOT])
	assert_float(randf()).is_equal(want)


## Playtest, 29 Dec 2026: calm again after a fright, they turned round on the
## spot and slid home tail first.
func test_they_swim_nose_first_and_never_spin() -> void:
	for p_seed: int in [5, 6, 7]:
		var r: RiverFish = _river(p_seed)
		var heroes: Array[Vector2] = [Vector2(7046, 6640), Vector2(4060, 6640), Vector2(11080, 7180)]
		for i: int in 30 * 60:
			var was: Array = r.fish.map(func(f: RiverFish.Fish) -> Array: return [f.at, f.angle, f.fright])
			var waders: Array[Vector2] = []
			if i % 400 < 20:
				waders = [EEL_SPOT, Vector2(4060, 6760), Vector2(11080, 7180)]
			r.step(DT, heroes, waders)
			for k: int in r.fish.size():
				var f: RiverFish.Fish = r.fish[k]
				var moved: Vector2 = f.at - was[k][0]
				if moved.length() > 20.0:
					continue  # it left, and another came in unseen
				if moved.length() > 0.3 and moved.normalized().dot(Vector2.from_angle(f.angle)) < 0.7:
					fail("%s of %d slides at tick %d" % [f.kind, f.home, i])
					return
				if was[k][2] <= 0.0 and f.fright <= 0.0 and f.wary < 1.0 \
						and absf(angle_difference(was[k][1], f.angle)) > RiverFish.TURN * DT + 0.01:
					fail("%s of %d spins at tick %d" % [f.kind, f.home, i])
					return


func test_after_a_fright_they_glide_out_before_they_turn_back() -> void:
	var r: RiverFish = _river()
	for f: RiverFish.Fish in r.fish:
		var hero: Vector2 = f.at + RiverFish._along(f, -f.way) * 30.0
		r.step(DT, [hero], [hero])
		var way: float = f.way
		var was: float = RiverFish.DART
		while f.fright > 0.0:
			r.step(DT, [hero], [])
		for i: int in int(RiverFish.WARY_MIN / DT) - 30:
			was = f.speed
			r.step(DT, [hero], [])
			assert_float(was - f.speed).is_less(12.0)  # no sudden stop
			if RiverFish._s(f) > RiverFish._first(f) + 60.0 and RiverFish._s(f) < RiverFish._last(f) - 60.0:
				assert_float(f.way).is_equal(way)


func test_they_have_different_sizes_and_a_trout_is_longer_than_a_roach() -> void:
	var sizes: Dictionary = {}
	for p_seed: int in 20:
		for f: RiverFish.Fish in _river(p_seed).fish:
			assert_float(f.size).is_between(RiverFish.SIZES[f.kind].x, RiverFish.SIZES[f.kind].y)
			sizes.get_or_add(f.kind, []).append(f.size)
	for kind: StringName in sizes:
		assert_float(sizes[kind].max() - sizes[kind].min()).is_greater(0.3)
	assert_float(CitizenCatch.LENGTH[FishCatch.TROUT] * sizes[FishCatch.TROUT].min()) \
		.is_greater(CitizenCatch.LENGTH[FishCatch.ROACH] * sizes[FishCatch.ROACH].max())


## User, 29 Dec 2026: scared they turn fast; the calm turn stays as it is.
func test_scared_they_whip_round_and_calm_they_take_their_time() -> void:
	for p_seed: int in 6:
		var r: RiverFish = _river(p_seed)
		for f: RiverFish.Fish in r.fish:
			if f.lane != 0.0 or f.fright > 0.0 or f.wary > 0.0 \
					or f.at.x < RiverFish._first(f) + 150.0:
				continue
			var ahead: Vector2 = f.at + Vector2(25.0 * signf(cos(f.angle)), 0.0)
			var away: float = 0.0 if ahead.x < f.at.x else PI
			r.step(DT, [ahead], [ahead])
			for i: int in 13:
				r.step(DT, [ahead], [])
			assert_float(absf(angle_difference(f.angle, away))).is_less(0.6)
	assert_float(RiverFish.TURN).is_equal(1.9)
	assert_float(RiverFish.EASE).is_equal(3.0)


## User, 29 Dec 2026: hit by an attack, it lies on its side and disappears.
func test_a_hit_fish_drifts_dead_and_then_another_comes_unseen() -> void:
	var r: RiverFish = _river()
	var count: int = r.fish.size()
	var f: RiverFish.Fish = r.fish[0]
	var heroes: Array[Vector2] = [f.at + Vector2(0, -60)]
	assert_bool(r.strike(f)).is_true()
	assert_bool(r.strike(f)).is_false()
	assert_float(RiverFish.shown(f)).is_equal(1.0)
	var was: Vector2 = f.at
	while f.struck < RiverFish.DEAD_TIME - 2.0 * DT:
		r.step(DT, heroes, heroes)
		assert_bool(f.is_alive()).is_false()
		assert_float(f.fright).is_equal(0.0)
		assert_bool(_wet(f.at)).is_true()
	assert_float(RiverFish.shown(f)).is_less(0.1)
	assert_float(f.at.x).is_greater(was.x + 30.0)  # with the river
	for i: int in 3:
		r.step(DT, heroes, [])
	assert_bool(f.is_alive()).is_true()
	assert_int(r.fish.size()).is_equal(count)
	assert_float(f.at.distance_to(heroes[0])).is_greater_equal(RiverFish.UNSEEN - 5.0)


func test_a_blow_frightens_the_others_and_spares_her_fish() -> void:
	var r: RiverFish = _river()
	var hers: RiverFish.Fish = r.call_fish(FishCatch.EEL, EEL_SPOT)
	assert_bool(r.strike(hers)).is_false()
	var hit: RiverFish.Fish = r.call_fish(FishCatch.EEL, EEL_SPOT)
	hit.called = false
	assert_bool(r.strike(hit)).is_true()
	for f: RiverFish.Fish in r.fish:
		if f != hit and f != hers and f.at.distance_to(hit.at) < RiverFish.STRUCK_FEAR:
			assert_float(f.fright).is_greater(0.0)
	# She never catches a dead one.
	for i: int in 6:
		assert_object(r.call_fish(FishCatch.EEL, EEL_SPOT)).is_not_same(hit)


## User, 29 Dec 2026: not bound to one place; under the bridge and away with the
## river, like the driftwood.
func test_they_travel_under_the_bridge_and_away_and_the_river_stays_full() -> void:
	var r: RiverFish = _river()
	var heroes: Array[Vector2] = [Vector2(5760, 6640), Vector2(10950, 7300)]
	var bridge: Rect2 = RiverCourse.BRIDGE
	var under: int = 0
	var left: int = 0
	var fewest: int = 99
	for i: int in 30 * 240:
		var was: Array = r.fish.map(func(f: RiverFish.Fish) -> Vector2: return f.at)
		r.step(DT, heroes, [])
		var near: int = 0
		for k: int in r.fish.size():
			var at: Vector2 = r.fish[k].at
			under += int(signf(was[k].x - bridge.get_center().x) != signf(at.x - bridge.get_center().x) \
				and bridge.has_point(at) and bridge.has_point(was[k]))
			left += int(was[k].y > 8130.0 and at.y < 8100.0)
			near += int(absf(at.x - 5760.0) < 700.0)
		fewest = mini(fewest, near)
	assert_int(under).is_greater(5)
	assert_int(left).is_greater(0)
	assert_int(fewest).is_greater(3)


func test_they_find_the_way_from_one_river_into_the_other() -> void:
	var r: RiverFish = _river()
	var heroes: Array[Vector2] = [Vector2(10700, 6800)]
	var out: int = 0
	var into: int = 0
	for i: int in 30 * 400:
		var was: Array = r.fish.map(func(f: RiverFish.Fish) -> Array: return [f.lane, f.at])
		r.step(DT, heroes, [])
		for k: int in r.fish.size():
			var f: RiverFish.Fish = r.fish[k]
			if f.at.distance_to(was[k][1]) > 20.0:
				continue
			out += int(was[k][0] == 0.0 and f.lane != 0.0)
			into += int(was[k][0] != 0.0 and f.lane == 0.0)
			if f.awake and not _wet(f.at):
				fail("%s on land at %s" % [f.kind, f.at])
				return
	assert_int(out).is_greater(0)
	assert_int(into).is_greater(0)
