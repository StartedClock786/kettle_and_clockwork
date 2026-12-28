extends GdUnitTestSuite
## The rings and drops of whoever wades through the river (28 Dec 2026).

const DT: float = 1.0 / 60.0
const START := Vector2(4700, 6750)


func _at(p: Vector2) -> Dictionary[int, Vector2]:
	return {1: p}


## Walks figure 1 to the right at [param speed] and counts the rings made.
func _walk(w: RiverWakes, speed: float, ticks: int) -> int:
	var made: int = 0
	for i: int in ticks:
		var before: Array = w.rings.duplicate()
		w.step(DT, _at(START + Vector2(speed * DT * i, 0)))
		made += w.rings.filter(func(r: RiverWakes.Ring) -> bool: return not before.has(r)).size()
	return made


func test_stepping_in_splashes_but_not_when_the_scene_opens() -> void:
	var w := RiverWakes.new()
	w.step(DT, _at(START), false)
	assert_array(w.rings).is_empty()
	w = RiverWakes.new()
	w.step(DT, _at(START))
	assert_int(w.rings.size()).is_equal(1)
	assert_array(w.waders[1].drops).is_not_empty()


func test_a_ring_per_step_not_per_tick() -> void:
	# 200 px in 60 ticks: the ring of going in, and one each 28 px.
	assert_int(_walk(RiverWakes.new(), 200.0, 61)).is_equal(1 + int(200.0 / RiverWakes.STEP_GAP))


func test_a_dash_splashes_more_than_a_walk() -> void:
	var slow := RiverWakes.new()
	_walk(slow, 200.0, 12)
	var fast := RiverWakes.new()
	_walk(fast, 600.0, 12)
	assert_int(fast.waders[1].drops.size()).is_greater(slow.waders[1].drops.size())


func test_standing_still_makes_only_a_faint_ring_now_and_then() -> void:
	var w := RiverWakes.new()
	w.step(DT, _at(START), false)
	for i: int in ceili((RiverWakes.STILL_GAP + 0.1) / DT):
		w.step(DT, _at(START))
	assert_int(w.rings.size()).is_equal(1)
	assert_float(w.rings[0].strength).is_less(0.5)
	assert_array(w.waders[1].drops).is_empty()


func test_being_moved_far_away_leaves_no_wake() -> void:
	var w := RiverWakes.new()
	w.step(DT, _at(START), false)
	w.step(DT, _at(START + Vector2(900, 0)))
	assert_array(w.rings).is_empty()


func test_all_ends_after_the_figure_has_left() -> void:
	var w := RiverWakes.new()
	_walk(w, 300.0, 60)
	for i: int in ceili(RiverWakes.RING_TIME / DT) + 1:
		w.step(DT, {})
	assert_array(w.rings).is_empty()
	assert_dict(w.waders).is_empty()


func test_never_more_rings_than_the_shader_takes() -> void:
	var w := RiverWakes.new()
	for i: int in 60:
		var many: Dictionary[int, Vector2] = {}
		for k: int in 20:
			many[k] = START + Vector2(i * 8.0, k)
		w.step(DT, many)
		assert_int(w.packed().size()).is_less_equal(RiverWakes.MAX_RINGS)
	assert_str(RiverArt.SHADER.code).contains("uniform vec4 rings[%d]" % RiverWakes.MAX_RINGS)
