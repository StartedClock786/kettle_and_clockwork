extends GdUnitTestSuite


func test_format_rounds_to_whole_numbers() -> void:
	assert_str(DamageNumber.format_amount(10.0)).is_equal("10")
	assert_str(DamageNumber.format_amount(8.4)).is_equal("8")
	assert_str(DamageNumber.format_amount(12.0)).is_equal("12")


func test_a_hit_that_did_damage_never_shows_zero() -> void:
	assert_str(DamageNumber.format_amount(0.2)).is_equal("1")


func test_no_damage_shows_zero() -> void:
	assert_str(DamageNumber.format_amount(0.0)).is_equal("0")


func test_spawn_adds_a_tinted_number_next_to_the_host() -> void:
	var parent: Node2D = auto_free(Node2D.new())
	add_child(parent)
	var host: Node2D = Node2D.new()
	parent.add_child(host)
	var n: DamageNumber = DamageNumber.spawn(host, Vector2(50, 60), 12.0, DamageCalc.TINT_BUFF)
	assert_object(n).is_not_null()
	assert_str(n.text).is_equal("12")
	assert_object(n.tint).is_equal(DamageCalc.TINT_BUFF)
	assert_vector(n.global_position).is_equal(Vector2(50, 60))
	assert_object(n.get_parent()).is_same(parent)


func test_spawn_without_a_parent_returns_null() -> void:
	var host: Node2D = auto_free(Node2D.new())
	assert_object(DamageNumber.spawn(host, Vector2.ZERO, 5.0, Color.WHITE)).is_null()


func test_number_rises_over_time() -> void:
	var n: DamageNumber = auto_free(DamageNumber.new())
	n.advance(0.5)
	assert_float(n.position.y).is_equal_approx(-DamageNumber.RISE_SPEED * 0.5, 0.0001)


func test_number_fades_in_the_second_half_and_frees_itself() -> void:
	var n: DamageNumber = DamageNumber.new()
	add_child(n)
	n.advance(DamageNumber.LIFETIME * 0.4)
	assert_float(n.modulate.a).is_equal(1.0)
	n.advance(DamageNumber.LIFETIME * 0.3)  # 70% through
	assert_float(n.modulate.a).is_between(0.1, 0.9)
	assert_bool(n.is_queued_for_deletion()).is_false()
	n.advance(DamageNumber.LIFETIME * 0.31)
	assert_bool(n.is_queued_for_deletion()).is_true()
