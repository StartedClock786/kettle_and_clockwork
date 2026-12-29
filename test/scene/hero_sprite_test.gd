extends GdUnitTestSuite
## Hero sprites: every strip loads with the frames the table says,
## the pose follows motion and the Brute's punch, and heroes without art keep
## the placeholder circle.

const DT: float = 1.0 / 60.0
const RIG: String = "res://scenes/player_rig.tscn"


func after_test() -> void:
	ArtCatalog.reset()
	Tuning.load_all()


func _sprite(id: StringName) -> HeroSprite:
	var s: HeroSprite = auto_free(HeroSprite.new())
	s.set_hero(id)
	return s


## The real table without the Gunslinger's art.
func _artless_gunslinger() -> void:
	var table: Dictionary = ArtCatalog.TABLE.duplicate()
	table.erase(&"gunslinger")
	ArtCatalog.use(table)


# --- art files ---

func test_every_strip_loads_with_the_listed_frames() -> void:
	for id: StringName in ArtCatalog.entries:
		if ArtCatalog.WAITING.has(id) and not ArtCatalog.has_art(id):
			continue  # not painted yet
		var d: int = ArtCatalog.detail(id)
		var frames: SpriteFrames = HeroSprite.build_frames(id)
		for anim: StringName in ArtCatalog.entry(id)["anims"]:
			var spec: Array = ArtCatalog.entry(id)["anims"][anim]
			assert_bool(frames.has_animation(anim)).override_failure_message(
				"%s has no %s" % [id, anim]).is_true()
			assert_int(frames.get_frame_count(anim)).is_equal(int(spec[0]))
			var tex: Texture2D = frames.get_frame_texture(anim, 0)
			assert_int(tex.get_width()).is_equal(int(spec[1]) * d)
			assert_int(tex.get_height()).is_equal(ArtCatalog.frame_height(id) * d)
			# The strip is exactly frame count x frame width wide.
			var sheet: Texture2D = load(HeroSprite.strip_path(id, anim)) as Texture2D
			assert_int(sheet.get_width()).is_equal(int(spec[0]) * int(spec[1]) * d)


func test_sprite_is_smooth_and_two_picture_px_to_a_world_px_with_feet_at_origin() -> void:
	var s: HeroSprite = _sprite(&"brute")
	assert_int(s.texture_filter).is_equal(CanvasItem.TEXTURE_FILTER_LINEAR)
	assert_vector(s.scale).is_equal(Vector2(0.5, 0.5))
	# Frame centre is 32 art px from the top; feet are at 60, so 28 below centre;
	# 4 picture px each.
	assert_vector(s.offset).is_equal(Vector2(0, -28 * 4))


func test_hero_without_art_stays_hidden() -> void:
	_artless_gunslinger()
	var s: HeroSprite = _sprite(&"gunslinger")
	assert_bool(s.visible).is_false()
	assert_object(s.sprite_frames).is_null()


# --- pose ---

func test_facing_snaps_to_the_closest_drawn_direction() -> void:
	assert_str(HeroSprite.facing_for(Vector2.RIGHT)).is_equal("right")
	assert_str(HeroSprite.facing_for(Vector2(-1, 0.4))).is_equal("left")
	assert_str(HeroSprite.facing_for(Vector2(0.3, -1))).is_equal("up")
	assert_str(HeroSprite.facing_for(Vector2(0.3, 1))).is_equal("down")
	assert_str(HeroSprite.facing_for(Vector2.ZERO, &"left")).is_equal("left")


func test_walking_plays_the_walk_for_that_direction() -> void:
	var s: HeroSprite = _sprite(&"vampire")
	s.update_pose(Vector2(0, -150))
	assert_str(s.animation).is_equal("walk_up")
	assert_bool(s.is_playing()).is_true()
	s.update_pose(Vector2(-150, 0))
	assert_str(s.animation).is_equal("walk_left")


func test_standing_holds_the_first_frame_of_the_last_facing() -> void:
	var s: HeroSprite = _sprite(&"vampire")
	s.update_pose(Vector2(150, 0))
	s.update_pose(Vector2.ZERO)
	assert_str(s.animation).is_equal("idle_right")
	assert_bool(s.is_playing()).is_false()
	assert_int(s.frame).is_equal(0)


func test_brute_standing_facing_down_uses_the_idle_pose() -> void:
	var s: HeroSprite = _sprite(&"brute")
	s.update_pose(Vector2.ZERO)
	assert_str(s.animation).is_equal("idle_down")


func test_punch_shows_the_pose_for_its_direction() -> void:
	var s: HeroSprite = _sprite(&"brute")
	for dir: Vector2 in [Vector2.DOWN, Vector2.UP, Vector2.RIGHT, Vector2.LEFT]:
		s.update_pose(Vector2.ZERO, &"punch", dir)
		assert_str(s.animation).is_equal("punch_%s" % HeroSprite.facing_for(dir))
		assert_bool(s.flip_h).is_false()


func test_after_a_pose_the_hero_keeps_facing_that_way() -> void:
	var s: HeroSprite = _sprite(&"vampire")
	s.update_pose(Vector2.ZERO, &"claw", Vector2.UP)
	assert_str(s.animation).is_equal("claw_up")
	s.update_pose(Vector2.ZERO)
	assert_str(s.animation).is_equal("idle_up")


## Six pictures are two steps: the second is never a copy of the first.
func test_a_six_picture_walk_has_six_different_pictures() -> void:
	for walk: Array in [[&"vampire", "down"], [&"vampire", "up"], [&"vampire", "right"],
			[&"vampire", "left"], [&"brute", "right"], [&"brute", "left"],
			[&"brute", "down"], [&"brute", "up"]]:
		var way: String = walk[1]
		var image: Image = ArtCatalog.strip(walk[0], StringName("walk_" + way)).get_image()
		var w: int = image.get_width() / 6
		var seen: Array[PackedByteArray] = []
		for i: int in 6:
			var data: PackedByteArray = image.get_region(Rect2i(i * w, 0, w, image.get_height())).get_data()
			assert_bool(seen.has(data)).override_failure_message("%s %s %d" % [walk[0], way, i]).is_false()
			seen.append(data)


## Standing is drawn by itself, so the walk begins with its first step, keeps
## its step round a corner, and its feet keep pace with the ground.
func test_the_vampire_sets_off_turns_and_keeps_pace() -> void:
	var s: HeroSprite = _sprite(&"vampire")
	s.update_pose(Vector2(175, 0))
	assert_int(s.frame).is_equal(0)
	s.set_frame_and_progress(4, 0.5)
	s.update_pose(Vector2(0, 175))
	assert_str(s.animation).is_equal("walk_down")
	assert_int(s.frame).is_equal(4)
	for speed: float in [60.0, 175.0]:
		s.update_pose(Vector2(0, speed))
		var rounds: float = s.speed_scale * ArtCatalog.WALK_FPS / 6.0
		assert_float(speed / rounds).is_equal_approx(ArtCatalog.VAMPIRE_STRIDE, 0.01)
	s.update_pose(Vector2.ZERO)
	assert_str(s.animation).is_equal("idle_down")


## To the side both her steps have the same outline, so at full speed the legs
## must stay slow enough to follow (user, 29 Dec 2026: too fast, a moonwalk).
func test_the_vampires_side_steps_are_slow_enough_to_follow() -> void:
	var s: HeroSprite = _sprite(&"vampire")
	var speed: float = Tuning.hero(&"vampire").move_speed
	for dir: Vector2 in [Vector2.RIGHT, Vector2.LEFT]:
		s.update_pose(dir * speed)
		var steps: float = s.speed_scale * ArtCatalog.WALK_FPS / 3.0
		assert_float(steps).is_between(2.5, 3.6)


func test_the_brute_keeps_pace_and_stands_in_his_own_picture() -> void:
	var s: HeroSprite = _sprite(&"brute")
	for dir: Vector2 in DIRS:
		for speed: float in [75.0, 150.0]:
			s.update_pose(dir * speed)
			var rounds: float = s.speed_scale * ArtCatalog.WALK_FPS / 6.0
			assert_float(speed / rounds).is_equal_approx(ArtCatalog.BRUTE_STRIDE, 0.01)
		s.update_pose(Vector2.ZERO)
		assert_str(s.animation).is_equal("idle_%s" % HeroSprite.facing_for(dir))
		assert_bool(s.flip_h).is_false()


func test_a_pose_without_art_falls_back_to_walking() -> void:
	var s: HeroSprite = _sprite(&"brute")
	s.update_pose(Vector2(150, 0), &"claw", Vector2.RIGHT)
	assert_str(s.animation).is_equal("walk_right")


## The revolver is in his right hand from both sides, so nothing is flipped, and
## the six steps of a side walk are six pictures.
func test_the_gunslingers_sides_are_drawn_and_his_feet_keep_pace() -> void:
	var s: HeroSprite = _sprite(&"gunslinger")
	for way: String in ["right", "left"]:
		var dir: Vector2 = Vector2.RIGHT if way == "right" else Vector2.LEFT
		for speed: float in [95.0, 190.0]:
			s.update_pose(dir * speed)
			assert_str(s.animation).is_equal("walk_" + way)
			assert_int(s.sprite_frames.get_frame_count(s.animation)).is_equal(6)
			var rounds: float = s.speed_scale * ArtCatalog.WALK_FPS / 6.0
			assert_float(speed / rounds).is_equal_approx(ArtCatalog.GUNSLINGER_STRIDE, 0.01)
		assert_bool(s.flip_h).is_false()
		s.update_pose(Vector2.ZERO)
		assert_str(s.animation).is_equal("idle_" + way)
		assert_bool(s.flip_h).is_false()
		var image: Image = ArtCatalog.strip(&"gunslinger", StringName("walk_" + way)).get_image()
		var w: int = image.get_width() / 6
		var pictures: Dictionary = {}
		for i: int in 6:
			pictures[image.get_region(Rect2i(i * w, 0, w, image.get_height())).get_data()] = true
		assert_int(pictures.size()).is_equal(6)
	# His front walk has no stride and plays as before, from its first picture.
	s.update_pose(Vector2(0, 190))
	assert_str(s.animation).is_equal("walk_down")
	assert_float(s.speed_scale).is_equal(1.0)
	assert_int(s.frame).is_equal(0)


# --- on the player ---

func test_player_shows_the_brute_sprite_and_hides_it_for_a_gunslinger_without_art() -> void:
	_artless_gunslinger()
	var runner: GdUnitSceneRunner = scene_runner(RIG)
	var p: Player = runner.scene() as Player
	assert_object(p.hero_sprite).is_not_null()
	assert_str(p.hero_sprite.hero_id).is_equal("brute")
	assert_bool(p.hero_sprite.visible).is_true()
	p.step(DT, Vector2.ZERO, Vector2.ZERO, false, true)
	assert_str(p.active_hero_id()).is_equal("gunslinger")
	assert_bool(p.hero_sprite.visible).is_false()


## The body moves in the physics tick. A camera that follows in every drawn frame
## makes the hero shake on a screen faster than 60 Hz (user, 29 Dec 2026).
func test_the_camera_moves_in_step_with_the_hero() -> void:
	var runner: GdUnitSceneRunner = scene_runner(RIG)
	var camera: Camera2D = runner.scene().get_node("Camera2D") as Camera2D
	assert_int(camera.process_callback).is_equal(Camera2D.CAMERA2D_PROCESS_PHYSICS)


func test_player_walk_drives_the_sprite() -> void:
	var runner: GdUnitSceneRunner = scene_runner(RIG)
	var p: Player = runner.scene() as Player
	for i: int in 5:
		p.step(DT, Vector2.UP, Vector2.ZERO, false)
	assert_str(p.hero_sprite.animation).is_equal("walk_up")
	assert_bool(p.hero_sprite.is_playing()).is_true()


func test_brute_punch_shows_the_attack_pose() -> void:
	var runner: GdUnitSceneRunner = scene_runner(RIG)
	var p: Player = runner.scene() as Player
	var shown: bool = false
	for i: int in 20:
		p.step(DT, Vector2.ZERO, Vector2.RIGHT, false, false, i < 2)
		if p.hero_sprite.animation == &"punch_right":
			shown = true
	assert_bool(shown).is_true()


func test_vampire_claw_and_dash_show_their_poses() -> void:
	var runner: GdUnitSceneRunner = scene_runner(RIG)
	var p: Player = runner.scene() as Player
	p.setup_party([&"vampire", &"brute"] as Array[StringName])
	var seen: Dictionary = {}
	for i: int in 20:
		p.step(DT, Vector2.ZERO, Vector2.UP, false, false, i < 2)
		seen[p.hero_sprite.animation] = true
	assert_bool(seen.has(&"claw_up")).override_failure_message(str(seen.keys())).is_true()
	seen.clear()
	for i: int in 20:
		p.step(DT, Vector2.LEFT, Vector2.LEFT, i == 0)
		seen[p.hero_sprite.animation] = true
	assert_bool(seen.has(&"dash_left")).override_failure_message(str(seen.keys())).is_true()


# --- every hero, every state (Slice 5 chunk 2) ---

const DIRS: Array[Vector2] = [Vector2.DOWN, Vector2.UP, Vector2.RIGHT, Vector2.LEFT]


func test_every_pose_has_its_own_art_in_all_four_directions() -> void:
	var poses: Dictionary = {
		&"brute": [&"walk", &"punch"], &"vampire": [&"walk", &"dash", &"claw"],
		&"gunslinger": [&"walk", &"dash", &"shoot"],
	}
	for id: StringName in poses:
		for pose: StringName in poses[id]:
			for dir: Vector2 in DIRS:
				var anim: String = "%s_%s" % [pose, HeroSprite.facing_for(dir)]
				assert_bool(ArtCatalog.has_strip(id, StringName(anim))).override_failure_message(
					"%s has no %s" % [id, anim]).is_true()


func test_no_hero_falls_back_to_a_circle_in_any_state() -> void:
	var runner: GdUnitSceneRunner = scene_runner(RIG)
	var p: Player = runner.scene() as Player
	for id: StringName in [&"brute", &"gunslinger", &"vampire"]:
		var other: StringName = &"brute" if id != &"brute" else &"vampire"
		p.setup_party([id, other] as Array[StringName])
		for dir: Vector2 in DIRS:
			# Stand, walk, attack, skill, dash: 25 ticks each.
			for state: int in 5:
				for i: int in 25:
					var on: bool = i < 2
					p.step(DT, dir if state in [1, 4] else Vector2.ZERO, dir,
						state == 4 and on, false, state == 2 and on, state == 3 and on)
					assert_bool(p.hero_sprite.is_shown()).override_failure_message(
						"%s, state %d, %s" % [id, state, dir]).is_true()


func test_the_gunslingers_dash_shows_its_pose_in_every_direction() -> void:
	var runner: GdUnitSceneRunner = scene_runner(RIG)
	var p: Player = runner.scene() as Player
	p.setup_party([&"gunslinger", &"brute"] as Array[StringName])
	for dir: Vector2 in DIRS:
		var want := StringName("dash_%s" % HeroSprite.facing_for(dir))
		var seen: bool = false
		for i: int in 240:
			p.step(DT, dir, dir, i % 60 == 0)
			seen = seen or p.hero_sprite.animation == want
		assert_bool(seen).override_failure_message(String(want)).is_true()
