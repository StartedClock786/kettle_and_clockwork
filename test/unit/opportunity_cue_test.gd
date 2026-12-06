extends GdUnitTestSuite
## Chunk 7: the opportunity cue is a pure function of partner-skill readiness
## and the intact shields within 400 px (plan section 4.4).

const RANGE: float = 400.0
const ORIGIN: Vector2 = Vector2(100, 100)


func _shields(list: Array) -> Array[ShieldInfo]:
	var out: Array[ShieldInfo] = []
	for s: Variant in list:
		out.append(s as ShieldInfo)
	return out


func _intact_at(dist: float, id: int = 1) -> ShieldInfo:
	return ShieldInfo.new(id, ORIGIN + Vector2(dist, 0), true)


func _broken_at(dist: float, id: int = 1) -> ShieldInfo:
	return ShieldInfo.new(id, ORIGIN + Vector2(dist, 0), false)


# Skill ready x shield present / broken / absent / out of range.

func test_ready_and_intact_shield_in_range_is_true() -> void:
	assert_bool(OpportunityCue.applies(true, ORIGIN, _shields([_intact_at(300)]), RANGE)).is_true()


func test_ready_and_broken_shield_is_false() -> void:
	assert_bool(OpportunityCue.applies(true, ORIGIN, _shields([_broken_at(300)]), RANGE)).is_false()


func test_ready_and_no_shield_is_false() -> void:
	assert_bool(OpportunityCue.applies(true, ORIGIN, _shields([]), RANGE)).is_false()


func test_ready_and_shield_out_of_range_is_false() -> void:
	assert_bool(OpportunityCue.applies(true, ORIGIN, _shields([_intact_at(401)]), RANGE)).is_false()


func test_not_ready_and_intact_shield_in_range_is_false() -> void:
	assert_bool(OpportunityCue.applies(false, ORIGIN, _shields([_intact_at(300)]), RANGE)).is_false()


func test_not_ready_and_broken_shield_is_false() -> void:
	assert_bool(OpportunityCue.applies(false, ORIGIN, _shields([_broken_at(300)]), RANGE)).is_false()


func test_not_ready_and_no_shield_is_false() -> void:
	assert_bool(OpportunityCue.applies(false, ORIGIN, _shields([]), RANGE)).is_false()


func test_not_ready_and_shield_out_of_range_is_false() -> void:
	assert_bool(OpportunityCue.applies(false, ORIGIN, _shields([_intact_at(401)]), RANGE)).is_false()


# Edges.

func test_range_boundary_counts_as_inside() -> void:
	assert_bool(OpportunityCue.applies(true, ORIGIN, _shields([_intact_at(400)]), RANGE)).is_true()


func test_range_is_measured_in_any_direction() -> void:
	var diag: ShieldInfo = ShieldInfo.new(1, ORIGIN + Vector2(250, -250), true)  # ~354 px
	assert_bool(OpportunityCue.applies(true, ORIGIN, _shields([diag]), RANGE)).is_true()


func test_one_intact_shield_among_broken_ones_is_enough() -> void:
	var list: Array[ShieldInfo] = _shields([_broken_at(100, 1), _intact_at(350, 2), _intact_at(900, 3)])
	assert_bool(OpportunityCue.applies(true, ORIGIN, list, RANGE)).is_true()


func test_glowing_lists_only_intact_shields_in_range() -> void:
	var list: Array[ShieldInfo] = _shields([_broken_at(100, 1), _intact_at(350, 2), _intact_at(900, 3), _intact_at(10, 4)])
	assert_array(OpportunityCue.glowing(true, ORIGIN, list, RANGE)).contains_exactly_in_any_order([2, 4])


func test_glowing_is_empty_when_the_partner_is_not_ready() -> void:
	assert_array(OpportunityCue.glowing(false, ORIGIN, _shields([_intact_at(10)]), RANGE)).is_empty()


func test_range_follows_the_argument() -> void:
	var list: Array[ShieldInfo] = _shields([_intact_at(300)])
	assert_bool(OpportunityCue.applies(true, ORIGIN, list, 250.0)).is_false()
	assert_bool(OpportunityCue.applies(true, ORIGIN, list, 320.0)).is_true()


func test_null_entries_are_ignored() -> void:
	var list: Array[ShieldInfo] = [null, _intact_at(50)]
	assert_bool(OpportunityCue.applies(true, ORIGIN, list, RANGE)).is_true()
