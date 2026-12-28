extends GdUnitTestSuite
## Heroes cannot walk or dash through people or coaches (user, 28 Dec 2026):
## citizens, talkable people, camp residents and the carriages are solid. Things
## you read, and people who are not there, are not. Nobody can be trapped: a
## person who comes to stand on a hero lets that hero walk out.

const DT: float = 1.0 / 60.0
const RIG: String = "res://scenes/player_rig.tscn"
const CITY_STYLE: String = "res://src/data/carriage_style_citadel.tres"
const TOUCH: float = PersonBody.RADIUS + PersonBody.HERO_RADIUS


func after_test() -> void:
	ArtCatalog.reset()
	Tuning.load_all()


func _player(at: Vector2) -> Player:
	var p: Player = auto_free((load(RIG) as PackedScene).instantiate() as Player)
	p.position = at
	add_child(p)
	p.set_physics_process(false)
	return p


func _put(node: Node2D, at: Vector2) -> Node2D:
	auto_free(node)
	node.position = at
	add_child(node)
	return node


func _settle() -> void:
	for i: int in 3:
		await get_tree().physics_frame


## Walks [param p] in [param dir] for [param ticks] frames.
func _walk(p: Player, dir: Vector2, ticks: int = 90, dash: bool = false) -> void:
	for i: int in ticks:
		p.step(DT, dir, Vector2.ZERO, dash and i == 0)


func test_the_hero_radius_is_the_scenes() -> void:
	var p: Player = _player(Vector2.ZERO)
	var circle := (p.get_node("CollisionShape2D") as CollisionShape2D).shape as CircleShape2D
	assert_float(circle.radius).is_equal(PersonBody.HERO_RADIUS)


func test_a_talkable_person_stops_a_walk_and_a_dash() -> void:
	_put(Talkable.new(), Vector2(200, 100))
	for dash: bool in [false, true]:
		var p: Player = _player(Vector2(140, 100))
		await _settle()
		_walk(p, Vector2.RIGHT, 90, dash)
		assert_float(p.global_position.x).is_between(200.0 - TOUCH - 1.0, 200.0 - TOUCH + 0.5)
		p.free()


func test_a_hero_slides_round_a_person_met_off_centre() -> void:
	_put(Talkable.new(), Vector2(200, 100))
	var p: Player = _player(Vector2(140, 92))
	await _settle()
	_walk(p, Vector2.RIGHT, 120)
	assert_float(p.global_position.x).is_greater(230.0)


func test_a_person_can_still_be_talked_to_from_where_he_stops_you() -> void:
	var npc := _put(Talkable.new(), Vector2(200, 100)) as Talkable
	var p: Player = _player(Vector2(140, 100))
	await _settle()
	_walk(p, Vector2.RIGHT)
	await _settle()
	var sensor: Area2D = p.get_node("InteractSensor") as Area2D
	assert_bool(sensor.get_overlapping_areas().has(npc)).is_true()


func test_a_hidden_person_is_not_solid() -> void:
	var npc := _put(Talkable.new(), Vector2(200, 100)) as Talkable
	npc.visible = false
	var p: Player = _player(Vector2(140, 100))
	await _settle()
	_walk(p, Vector2.RIGHT)
	assert_float(p.global_position.x).is_greater(230.0)


func test_a_thing_you_read_is_not_solid() -> void:
	var clue := Kill34Clue.new()
	clue.kind = Kill34Clue.Kind.ROSTER
	_put(clue, Vector2(200, 100))
	var p: Player = _player(Vector2(140, 100))
	await _settle()
	_walk(p, Vector2.RIGHT)
	assert_float(p.global_position.x).is_greater(230.0)


func test_a_person_who_comes_to_stand_on_a_hero_lets_him_out_then_is_solid() -> void:
	var npc := _put(Talkable.new(), Vector2(400, 100)) as Talkable
	var p: Player = _player(Vector2(200, 100))
	var other: Player = _player(Vector2(260, 100))
	other.player_index = 2
	await _settle()
	npc.position = Vector2(203, 100)
	await _settle()
	assert_vector(p.global_position).is_equal(Vector2(200, 100))
	# The other player is stopped by him all the same.
	_walk(other, Vector2.LEFT)
	assert_float(other.global_position.x).is_between(203.0 + TOUCH - 0.5, 203.0 + TOUCH + 1.0)
	_walk(p, Vector2.LEFT, 30)
	assert_float(p.global_position.x).is_less(170.0)
	await _settle()
	_walk(p, Vector2.RIGHT)
	assert_float(p.global_position.x).is_between(203.0 - TOUCH - 1.0, 203.0 - TOUCH + 0.5)


func test_a_citizen_is_solid_and_does_not_walk_through_a_hero() -> void:
	var c := Citizen.new()
	var marker := Marker2D.new()
	marker.position = Vector2(-200, 0)
	c.add_child(marker)
	_put(c, Vector2(300, 100))
	c.set_physics_process(false)
	var p: Player = _player(Vector2(240, 100))
	await _settle()
	for i: int in 180:
		c.process_tick(DT)
	assert_float(c.global_position.x).is_between(240.0 + TOUCH - 0.5, 240.0 + TOUCH + 1.0)
	# Held up, he stands: no walking on the spot.
	assert_float(c.velocity.length()).is_less(ActorSprite.MOVING_SPEED)
	await _settle()
	var before: Vector2 = p.global_position
	_walk(p, Vector2.RIGHT, 30)
	assert_float(p.global_position.distance_to(before)).is_less(1.5)


func test_a_citizen_indoors_leaves_the_door_free_and_is_solid_again_outside() -> void:
	var c := Citizen.new()
	var door := RoundStop.new()
	door.indoors = true
	door.pause = 1.0
	c.add_child(door)
	var next := Marker2D.new()
	next.position = Vector2(0, 200)
	c.add_child(next)
	_put(c, Vector2(200, 100))
	c.set_physics_process(false)
	var p: Player = _player(Vector2(140, 100))
	await _settle()
	c.process_tick(DT)
	c.process_tick(DT)
	assert_bool(c.is_indoors()).is_true()
	await _settle()
	_walk(p, Vector2.RIGHT)
	assert_float(p.global_position.x).is_greater(230.0)
	for i: int in 60 * 2:
		if not c.is_indoors():
			break
		c.process_tick(DT)
	c.process_tick(DT)
	assert_int(c.collision_layer).is_equal(CollisionLayers.NPCS)


func test_a_camp_resident_is_solid_only_while_present() -> void:
	var r := _put(IvyResident.new(), Vector2(200, 100)) as CampResident
	var p: Player = _player(Vector2(140, 100))
	await _settle()
	_walk(p, Vector2.RIGHT)
	assert_float(p.global_position.x).is_less(200.0 - TOUCH + 0.5)
	r.set_present(false)
	await _settle()
	_walk(p, Vector2.RIGHT)
	assert_float(p.global_position.x).is_greater(230.0)


func test_both_coaches_are_solid_from_every_side_with_or_without_art() -> void:
	for style: String in [CITY_STYLE, CarriageStop.DEFAULT_STYLE]:
		for placeholders: bool in [false, true]:
			ArtCatalog.set_placeholders(placeholders)
			var stop := CarriageStop.new()
			stop.style = load(style) as CarriageStyle
			_put(stop, Vector2(1000, 1000))
			var solid: Rect2 = stop.coach.footprint
			solid.position += stop.coach.global_position
			var mid: Vector2 = solid.get_center()
			for dir: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
				var p: Player = _player(mid - dir * (solid.size / 2.0 + Vector2(40, 40)))
				await _settle()
				_walk(p, dir)
				assert_bool(solid.grow(9.0).has_point(p.global_position)).override_failure_message(
					"%s, walking %s, ended at %s" % [style, dir, p.global_position]).is_false()
				assert_float((mid - p.global_position).dot(dir)).is_greater(0.0)
				p.free()
			stop.free()
