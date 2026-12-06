extends GdUnitTestSuite
## Chunk 9b: shield cover against shockwaves (plan section 4.4). The Brute is
## at the origin; a shield facing him (LEFT) stands at (60, 0).

const BRUTE: Vector2 = Vector2.ZERO
const SHIELD: Vector2 = Vector2(60, 0)
const ARC: float = 60.0
const WIDTH: float = 24.0


func _blocks(target: Vector2, shield_pos: Vector2 = SHIELD, facing: Vector2 = Vector2.LEFT,
		intact: bool = true) -> bool:
	return ShieldCover.blocks(BRUTE, target, shield_pos, facing, ARC, WIDTH, intact)


func test_enemy_straight_behind_a_front_facing_shield_is_covered() -> void:
	assert_bool(_blocks(Vector2(110, 0))).is_true()


func test_exactly_24_px_off_the_line_is_covered() -> void:
	# Target far along +x; the shield sits 24 px off that line.
	assert_bool(_blocks(Vector2(200, 0), Vector2(60, 24), Vector2(-60, -24))).is_true()


func test_25_px_off_the_line_is_not_covered() -> void:
	assert_bool(_blocks(Vector2(200, 0), Vector2(60, 25), Vector2(-60, -25))).is_false()


func test_target_closer_than_the_shield_is_not_covered() -> void:
	assert_bool(_blocks(Vector2(40, 0))).is_false()


func test_target_at_the_same_distance_as_the_shield_is_not_covered() -> void:
	assert_bool(_blocks(Vector2(0, 60))).is_false()


func test_brute_outside_the_front_arc_is_not_covered() -> void:
	# Shield faces up: the Brute, to its left, is 90 degrees off its facing.
	assert_bool(_blocks(Vector2(110, 0), SHIELD, Vector2.UP)).is_false()


func test_brute_exactly_on_the_front_arc_edge_is_covered() -> void:
	var facing: Vector2 = Vector2.LEFT.rotated(deg_to_rad(60.0))
	assert_bool(_blocks(Vector2(110, 0), SHIELD, facing)).is_true()


func test_shield_facing_away_is_not_covered() -> void:
	assert_bool(_blocks(Vector2(110, 0), SHIELD, Vector2.RIGHT)).is_false()


func test_broken_shield_is_not_covered() -> void:
	assert_bool(_blocks(Vector2(110, 0), SHIELD, Vector2.LEFT, false)).is_false()


func test_shield_behind_the_brute_does_not_cover() -> void:
	# Close to the line but behind the Brute's back.
	assert_bool(_blocks(Vector2(110, 0), Vector2(-10, 0), Vector2.RIGHT)).is_false()


func test_line_direction_does_not_matter() -> void:
	var target: Vector2 = Vector2(0, -110)
	assert_bool(_blocks(target, Vector2(0, -60), Vector2.DOWN)).is_true()
	assert_bool(_blocks(target, Vector2(5, -60), Vector2.DOWN)).is_true()


# --- covered(): many shields ---

func _info(id: int, pos: Vector2, facing: Vector2 = Vector2.LEFT, intact: bool = true) -> ShieldInfo:
	return ShieldInfo.new(id, pos, intact, facing, ARC)


func test_no_shields_covers_nothing() -> void:
	var none: Array[ShieldInfo] = []
	assert_bool(ShieldCover.covered(BRUTE, Vector2(110, 0), 99, none, WIDTH)).is_false()


func test_any_one_covering_shield_is_enough() -> void:
	var shields: Array[ShieldInfo] = [
		_info(1, Vector2(60, 80)),   # far off the line
		_info(2, Vector2(60, 0), Vector2.RIGHT),  # facing away
		_info(3, Vector2(70, 5)),    # covers
	]
	assert_bool(ShieldCover.covered(BRUTE, Vector2(110, 0), 99, shields, WIDTH)).is_true()


func test_non_covering_shields_cover_nothing() -> void:
	var shields: Array[ShieldInfo] = [
		_info(1, Vector2(60, 80)),
		_info(2, Vector2(60, 0), Vector2.RIGHT),
		_info(3, Vector2(60, 0), Vector2.LEFT, false),
	]
	assert_bool(ShieldCover.covered(BRUTE, Vector2(110, 0), 99, shields, WIDTH)).is_false()


func test_a_shield_never_covers_its_own_owner() -> void:
	var shields: Array[ShieldInfo] = [_info(7, Vector2(60, 0))]
	assert_bool(ShieldCover.covered(BRUTE, Vector2(60, 0), 7, shields, WIDTH)).is_false()


func test_half_width_is_a_parameter() -> void:
	var shields: Array[ShieldInfo] = [_info(1, Vector2(60, 30), Vector2(-60, -30))]
	assert_bool(ShieldCover.covered(BRUTE, Vector2(200, 0), 99, shields, 24.0)).is_false()
	assert_bool(ShieldCover.covered(BRUTE, Vector2(200, 0), 99, shields, 30.0)).is_true()
