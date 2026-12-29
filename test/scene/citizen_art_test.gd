extends GdUnitTestSuite
## Slice 5 chunk 6: the six painted citizens. They walk and stand in 4 drawn
## directions, in step with their speed, and a standing one turns to the player
## who hears its line, and back afterwards (plan section 2 rows 4, 28 and 29).

const RIG: String = "res://scenes/player_rig.tscn"
const DT: float = 1.0 / 60.0
const PEOPLE: Array[StringName] = [&"citizen_eel_seller", &"citizen_mudlark",
	&"citizen_bargee", &"citizen_net_mender", &"citizen_dock_clerk", &"citizen_night_wanderer"]
const WAYS: Dictionary = {
	"down": Vector2.DOWN, "up": Vector2.UP, "right": Vector2.RIGHT, "left": Vector2.LEFT,
}


func after_test() -> void:
	ArtCatalog.reset()
	Tuning.load_all()


func _citizen(art: StringName, lines: PackedStringArray = PackedStringArray()) -> Citizen:
	var c: Citizen = auto_free(Citizen.new())
	c.citizen_id = &"somebody"
	c.art_id = art
	c.lines = lines
	add_child(c)
	c.set_physics_process(false)
	c.set_process(false)
	c.bubble.set_process(false)
	return c


func _player(at: Vector2) -> Player:
	var p: Player = auto_free((load(RIG) as PackedScene).instantiate() as Player)
	add_child(p)
	p.global_position = at
	p.set_physics_process(false)
	return p


func test_each_walks_and_stands_in_four_drawn_directions() -> void:
	for id: StringName in PEOPLE:
		var c: Citizen = _citizen(id)
		assert_bool(c.body_sprite.is_shown()).override_failure_message(id).is_true()
		for way: String in WAYS:
			c.velocity = WAYS[way] * 50.0
			c.update_sprite()
			assert_str(c.body_sprite.animation).is_equal("walk_" + way)
			assert_bool(c.body_sprite.is_playing()).is_true()
			assert_bool(c.body_sprite.flip_h).is_false()
			c.velocity = Vector2.ZERO
			c.update_sprite()
			assert_str(c.body_sprite.animation).is_equal("walk_" + way)
			assert_bool(c.body_sprite.is_playing()).is_false()
			assert_int(c.body_sprite.frame).is_equal(0)


## Step, stand, other step, stand: the standing picture comes twice and the two
## steps differ.
func test_the_two_steps_differ_and_the_standing_picture_comes_between() -> void:
	for id: StringName in PEOPLE:
		for way: String in WAYS:
			var what: String = "%s %s" % [id, way]
			var image: Image = ArtCatalog.strip(id, StringName("walk_" + way)).get_image()
			var w: int = image.get_width() / 4
			var pictures: Array[PackedByteArray] = []
			for i: int in 4:
				pictures.append(image.get_region(Rect2i(i * w, 0, w, image.get_height())).get_data())
			assert_bool(pictures[0] == pictures[2]).override_failure_message(what).is_true()
			assert_bool(pictures[1] == pictures[3]).override_failure_message(what).is_false()
			assert_bool(pictures[0] == pictures[1]).override_failure_message(what).is_false()


func test_the_walk_keeps_pace_with_the_speed() -> void:
	var c: Citizen = _citizen(&"citizen_bargee")
	for speed: float in [50.0, 140.0]:
		c.velocity = Vector2(speed, 0)
		c.update_sprite()
		var rounds: float = c.body_sprite.speed_scale * ArtCatalog.WALK_FPS / 4.0
		assert_float(speed / rounds).is_equal_approx(ArtCatalog.PEOPLE_STRIDE, 0.01)
	# A figure without a stride plays as before.
	assert_float(ArtCatalog.walk_pace(&"walker", &"walk_down", 300.0)).is_equal(1.0)


## The first picture is the standing one: setting off with it would drag the
## feet, so the walk begins with a step, every time.
func test_setting_off_begins_with_a_step() -> void:
	for id: StringName in PEOPLE:
		var c: Citizen = _citizen(id)
		for way: String in WAYS:
			c.velocity = WAYS[way] * 50.0
			c.update_sprite()
			assert_int(c.body_sprite.frame).override_failure_message("%s %s" % [id, way]).is_equal(1)
			c.velocity = Vector2.ZERO
			c.update_sprite()
			assert_int(c.body_sprite.frame).is_equal(0)


## Turning a corner goes on with the same step, not back to standing.
func test_turning_while_walking_keeps_the_step() -> void:
	var c: Citizen = _citizen(&"citizen_bargee")
	c.velocity = Vector2(50, 0)
	c.update_sprite()
	c.body_sprite.set_frame_and_progress(3, 0.5)
	c.velocity = Vector2(0, 50)
	c.update_sprite()
	assert_str(c.body_sprite.animation).is_equal("walk_down")
	assert_bool(c.body_sprite.is_playing()).is_true()
	assert_int(c.body_sprite.frame).is_equal(3)
	assert_float(c.body_sprite.frame_progress).is_equal_approx(0.5, 0.001)


func test_a_standing_one_turns_to_whoever_hears_it_and_back() -> void:
	_player(Vector2(900, 900))
	var hero: Player = _player(Vector2(800, 800))
	var c: Citizen = _citizen(&"citizen_net_mender", PackedStringArray(["Morning."]))
	for way: String in WAYS:
		c.velocity = Vector2.UP * 50.0
		c.update_sprite()
		c.velocity = Vector2.ZERO
		hero.global_position = WAYS[way] * 40.0
		c.bubble.say("Morning.", 3.0)
		c.update_sprite()
		assert_str(c.body_sprite.facing).is_equal(way)
		c.bubble.clear()
		c.update_sprite()
		assert_str(c.body_sprite.facing).is_equal("up")


func test_a_walking_one_looks_where_it_goes_while_it_talks() -> void:
	_player(Vector2(-40, 0))
	var c: Citizen = _citizen(&"citizen_mudlark")
	c.bubble.say("Morning.", 3.0)
	c.velocity = Vector2(50, 0)
	c.update_sprite()
	assert_str(c.body_sprite.facing).is_equal("right")
	# It stops, turns to the player, walks on and forgets where it looked.
	c.velocity = Vector2.ZERO
	c.update_sprite()
	assert_str(c.body_sprite.facing).is_equal("left")
	c.velocity = Vector2(0, 50)
	c.update_sprite()
	c.bubble.clear()
	c.velocity = Vector2.ZERO
	c.update_sprite()
	assert_str(c.body_sprite.facing).is_equal("down")


func test_the_bubble_is_over_the_eel_sellers_basket() -> void:
	var c: Citizen = _citizen(&"citizen_eel_seller")
	assert_float(-c.bubble.position.y).is_equal(54.0 * ArtCatalog.ART_SCALE + 16.0)


func test_placeholders_bring_the_old_shape_back() -> void:
	ArtCatalog.set_placeholders(true)
	var c: Citizen = _citizen(&"citizen_bargee")
	assert_bool(c.body_sprite.is_shown()).is_false()
	assert_vector(c.bubble.position).is_equal(Citizen.BUBBLE_OFFSET)
	c.velocity = Vector2(50, 0)
	c.update_sprite()
