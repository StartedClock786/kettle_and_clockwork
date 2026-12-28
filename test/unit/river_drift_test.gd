extends GdUnitTestSuite
## The wood that drifts down the Wharf's rivers and breaks (28 Dec 2026).

const DT: float = 1.0 / 20.0


func test_it_drifts_from_the_falls_past_the_drawbridge_and_starts_again() -> void:
	var d := RiverDrift.new()
	var w: RiverDrift.Wood = d.add(Vector2(3200, RiverDrift.SOURCE_Y), 0)
	var last: Vector2 = w.at
	var passed_bridge: bool = false
	var passed_drawbridge: bool = false
	for i: int in int(700.0 / DT):
		d.step(DT)
		if w.waiting:
			break
		# Never a jump, and never out of the water it floats on.
		assert_float(w.at.distance_to(last)).is_less(5.0)
		last = w.at
		passed_bridge = passed_bridge or RiverCourse.BRIDGE.has_point(w.at)
		passed_drawbridge = passed_drawbridge or (w.at.x > RiverCourse.EAST.x and absf(w.at.y - 7392.0) < 5.0)
	assert_bool(passed_bridge).is_true()
	assert_bool(passed_drawbridge).is_true()
	# It went only once all of it was below the map's edge (y 8096).
	assert_bool(w.waiting).is_true()
	assert_float(last.y).is_greater(8096.0 + RiverDrift.HALF_WIDTH)
	d.step(DT)
	assert_bool(w.waiting).is_false()
	assert_float(w.at.y).is_less(RiverDrift.SOURCE_Y + 40.0)


func test_the_river_is_wide_enough_for_it_all_the_way() -> void:
	var d := RiverDrift.new()
	for lane: int in RiverDrift.LANES.size():
		var w: RiverDrift.Wood = d.add(Vector2(3200, RiverDrift.SOURCE_Y), 0)
		w.lane = lane
		for i: int in 6000:
			d.step(0.1)
			if w.waiting:
				break
			if RiverCourse.BRIDGE.grow(40.0).has_point(w.at) or w.at.y > 8040.0:
				continue
			var turn := Transform2D(w.angle, w.at)
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var at: Vector2 = turn * (corner * Vector2(RiverDrift.HALF_LENGTH, RiverDrift.HALF_WIDTH))
				if RiverCourse.inside(at) < 4.0:
					fail("lane %d: aground at %s" % [lane, at])
					return
		d.woods.clear()


func test_a_blow_breaks_it_once_and_the_pieces_drift_on_to_the_end() -> void:
	var d := RiverDrift.new()
	var w: RiverDrift.Wood = d.add(Vector2(6620, 6780), 0)
	assert_bool(d.break_up(w)).is_true()
	assert_bool(d.break_up(w)).is_false()
	var last: float = 0.0
	for i: int in int(600.0 / DT):
		d.step(DT)
		if w.waiting:
			break
		assert_float(w.broken).is_greater(0.0)
		assert_float(d.shown(w)).is_equal(1.0)
		last = d.spot(w, -RiverDrift.SPREAD).y
		if i % 40 == 0 and w.at.y < 8000.0:
			for along: float in [-RiverDrift.SPREAD, -42.0, 42.0, RiverDrift.SPREAD]:
				for across: float in [-9.0, 9.0]:
					var at: Vector2 = d.spot(w, along, across)
					if not RiverCourse.BRIDGE.grow(40.0).has_point(at):
						assert_float(RiverCourse.inside(at)).override_failure_message(str(at)).is_greater(4.0)
	# The last splinter was below the map's edge (y 8096) before they went.
	assert_bool(w.waiting).is_true()
	assert_float(last).is_greater(8096.0 + 6.0)


func test_new_wood_is_whole_and_keeps_its_distance() -> void:
	var d := RiverDrift.new()
	var w: RiverDrift.Wood = d.add(Vector2(11090, 8090), 0)
	var near_falls: RiverDrift.Wood = d.add(Vector2(3400, 6750), 2)
	d.break_up(w)
	for i: int in int(60.0 / DT):
		d.step(DT)
		if w.is_whole():
			break
	assert_bool(w.is_whole()).is_true()
	assert_float(near_falls.gone).is_greater_equal(RiverDrift.GAP)
