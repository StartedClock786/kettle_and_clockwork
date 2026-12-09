extends GdUnitTestSuite
## Slice 3 chunk 5: the pure garlic rules (plan section 4.5). Rings zero the
## Vampire's life-steal, a garlic bullet blocks his bleed for 3 s, a censer
## cloud makes him take x1.2 (several clouds do not stack), and nothing
## touches the Brute or the Gunslinger.

const V: StringName = &"vampire"
const B: StringName = &"brute"
const G: StringName = &"gunslinger"

var _t: GarlicTuning


func before_test() -> void:
	_t = GarlicTuning.new()


func _v(points: Array) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for p: Vector2 in points:
		out.append(p)
	return out


func test_shipped_defaults() -> void:
	var t: GarlicTuning = load("res://src/data/garlic_tuning.tres") as GarlicTuning
	assert_float(t.ring_radius).is_equal(72.0)
	assert_float(t.ring_lifesteal_mult).is_equal(0.0)
	assert_float(t.bullet_bleed_block_time).is_equal(3.0)
	assert_float(t.censer_radius).is_equal(96.0)
	assert_float(t.censer_damage_taken_mult).is_equal(1.2)


func test_only_the_vampire_is_affected() -> void:
	assert_bool(GarlicRules.affects(V)).is_true()
	assert_bool(GarlicRules.affects(B)).is_false()
	assert_bool(GarlicRules.affects(G)).is_false()


func test_inside_any_includes_the_edge() -> void:
	var c: Array[Vector2] = _v([Vector2(100, 0), Vector2(0, 500)])
	assert_bool(GarlicRules.inside_any(Vector2(28, 0), c, 72.0)).is_true()
	assert_bool(GarlicRules.inside_any(Vector2(27, 0), c, 72.0)).is_false()
	assert_bool(GarlicRules.inside_any(Vector2(0, 430), c, 72.0)).is_true()
	assert_bool(GarlicRules.inside_any(Vector2.ZERO, _v([]), 72.0)).is_false()


func test_ring_zeroes_life_steal_inside_and_not_outside() -> void:
	var g := GarlicRules.new()
	g.update(Vector2.ZERO, _v([Vector2(60, 0)]), _v([]), _t)
	assert_float(g.lifesteal_mult(V, _t)).is_equal(0.0)
	g.update(Vector2.ZERO, _v([Vector2(80, 0)]), _v([]), _t)
	assert_float(g.lifesteal_mult(V, _t)).is_equal(1.0)


func test_ring_and_cloud_radii_are_separate() -> void:
	var g := GarlicRules.new()
	# 90 px: outside a 72 px ring, inside a 96 px cloud.
	g.update(Vector2.ZERO, _v([Vector2(90, 0)]), _v([Vector2(90, 0)]), _t)
	assert_bool(g.in_ring).is_false()
	assert_bool(g.in_cloud).is_true()


func test_censer_takes_1_2_and_two_clouds_do_not_stack() -> void:
	var g := GarlicRules.new()
	g.update(Vector2.ZERO, _v([]), _v([Vector2(50, 0)]), _t)
	assert_float(g.damage_taken_mult(V, _t)).is_equal_approx(1.2, 0.0001)
	g.update(Vector2.ZERO, _v([]), _v([Vector2(50, 0), Vector2(-50, 0)]), _t)
	assert_float(g.damage_taken_mult(V, _t)).is_equal_approx(1.2, 0.0001)
	g.update(Vector2.ZERO, _v([]), _v([Vector2(200, 0)]), _t)
	assert_float(g.damage_taken_mult(V, _t)).is_equal(1.0)


func test_bullet_blocks_bleed_for_3_s() -> void:
	var g := GarlicRules.new()
	g.bullet_hit(V, _t)
	assert_bool(g.bleed_blocked(V)).is_true()
	g.tick(2.9)
	assert_bool(g.bleed_blocked(V)).is_true()
	g.tick(0.15)
	assert_bool(g.bleed_blocked(V)).is_false()


func test_a_new_bullet_restarts_the_block() -> void:
	var g := GarlicRules.new()
	g.bullet_hit(V, _t)
	g.tick(2.0)
	g.bullet_hit(V, _t)
	g.tick(2.0)
	assert_bool(g.bleed_blocked(V)).is_true()


func test_starters_are_untouched_by_every_source() -> void:
	var g := GarlicRules.new()
	g.update(Vector2.ZERO, _v([Vector2.ZERO]), _v([Vector2.ZERO]), _t)
	for hero: StringName in [B, G]:
		g.bullet_hit(hero, _t)
		assert_float(g.lifesteal_mult(hero, _t)).is_equal(1.0)
		assert_float(g.damage_taken_mult(hero, _t)).is_equal(1.0)
		assert_bool(g.bleed_blocked(hero)).is_false()
		assert_array(g.effects(hero)).is_empty()
	# A bullet on a starter does not block the Vampire's bleed either.
	assert_bool(g.bleed_blocked(V)).is_false()


func test_effects_list_in_icon_order_and_clear() -> void:
	var g := GarlicRules.new()
	g.update(Vector2.ZERO, _v([Vector2.ZERO]), _v([Vector2.ZERO]), _t)
	g.bullet_hit(V, _t)
	assert_array(g.effects(V)).is_equal([GarlicRules.EFFECT_RING, GarlicRules.EFFECT_BULLETS,
		GarlicRules.EFFECT_CENSER])
	g.update(Vector2.ZERO, _v([]), _v([]), _t)
	g.tick(3.0)
	assert_array(g.effects(V)).is_empty()


func test_reset_clears_everything() -> void:
	var g := GarlicRules.new()
	g.update(Vector2.ZERO, _v([Vector2.ZERO]), _v([Vector2.ZERO]), _t)
	g.bullet_hit(V, _t)
	g.reset()
	assert_array(g.effects(V)).is_empty()
	assert_float(g.bleed_block_remaining).is_equal(0.0)


func test_values_are_read_live() -> void:
	var g := GarlicRules.new()
	_t.ring_lifesteal_mult = 0.25
	_t.censer_damage_taken_mult = 1.5
	_t.ring_radius = 10.0
	g.update(Vector2.ZERO, _v([Vector2(50, 0)]), _v([Vector2(50, 0)]), _t)
	assert_bool(g.in_ring).is_false()
	g.update(Vector2.ZERO, _v([Vector2(5, 0)]), _v([Vector2(50, 0)]), _t)
	assert_float(g.lifesteal_mult(V, _t)).is_equal(0.25)
	assert_float(g.damage_taken_mult(V, _t)).is_equal(1.5)


func test_the_f2_line_lists_the_effects() -> void:
	var none: Array[StringName] = []
	var two: Array[StringName] = [GarlicRules.EFFECT_RING, GarlicRules.EFFECT_CENSER]
	assert_str(DebugReadout.garlic_line(1, none)).is_equal("P1 garlic: none")
	assert_str(DebugReadout.garlic_line(2, two)).is_equal("P2 garlic: ring, censer")
