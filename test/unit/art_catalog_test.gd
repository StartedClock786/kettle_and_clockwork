extends GdUnitTestSuite
## Slice 5 chunk 0: the art table, the art tuning and the tile picker.


func after_test() -> void:
	ArtCatalog.reset()
	Tuning.load_all()


## Section 5: every entry is checked from the table.
func test_every_entry_has_its_files_in_the_listed_size_standing_on_the_ground() -> void:
	for id: StringName in ArtCatalog.entries:
		if ArtCatalog.WAITING.has(id) and not ArtCatalog.has_art(id):
			continue  # not painted yet
		assert_bool(ArtCatalog.has_art(id)).override_failure_message("%s has no art" % id).is_true()
		var anims: Dictionary = ArtCatalog.entry(id)["anims"]
		for anim: StringName in anims:
			var what: String = "%s %s" % [id, anim]
			assert_bool(ArtCatalog.has_strip(id, anim)).override_failure_message(what).is_true()
			var frames: int = anims[anim][0]
			var width: int = anims[anim][1]
			var image: Image = ArtCatalog.strip(id, anim).get_image()
			assert_vector(Vector2(image.get_size())).override_failure_message(what).is_equal(
				Vector2(frames * width, ArtCatalog.frame_height(id)) * ArtCatalog.detail(id))
			# Something solid in the last art px over the ground line, in every frame.
			var d: int = ArtCatalog.detail(id)
			var stands: Array[bool] = []
			stands.resize(frames)
			for y: int in range((ArtCatalog.feet(id) - 1) * d, ArtCatalog.feet(id) * d):
				for x: int in image.get_width():
					if image.get_pixel(x, y).a > 0.5:
						stands[x / (width * d)] = true
			assert_bool(stands.has(false)).override_failure_message(
				"%s: a frame does not touch the ground line" % what).is_false()


func test_a_missing_base_picture_means_no_art() -> void:
	var table: Dictionary = ArtCatalog.TABLE.duplicate(true)
	table[&"brute"]["path"] = "res://assets/heroes/brute/gone_"
	ArtCatalog.use(table)
	assert_bool(ArtCatalog.has_art(&"brute")).is_false()
	assert_bool(ArtCatalog.shown(&"brute")).is_false()
	assert_bool(ArtCatalog.has_art(&"vampire")).is_true()


func test_another_missing_strip_is_left_out() -> void:
	var table: Dictionary = ArtCatalog.TABLE.duplicate(true)
	table[&"brute"]["anims"][&"kick_down"] = [1, 64, 1.0, false]
	ArtCatalog.use(table)
	var frames: SpriteFrames = ArtCatalog.build_frames(&"brute")
	assert_bool(frames.has_animation(&"kick_down")).is_false()
	assert_bool(frames.has_animation(&"walk_up")).is_true()


func test_mark_height_is_todays_without_art_and_over_the_head_with_it() -> void:
	assert_float(ArtCatalog.mark_height(&"nobody", 24.0, 8.0)).is_equal(24.0)
	assert_float(ArtCatalog.mark_height(&"", 24.0, 8.0)).is_equal(24.0)
	assert_float(ArtCatalog.mark_height(&"brute", 24.0, 8.0)).is_equal(46.0 * 2.0 + 8.0)
	ArtCatalog.set_placeholders(true)
	assert_float(ArtCatalog.mark_height(&"brute", 24.0, 8.0)).is_equal(24.0)


func test_bullets_are_lifted_except_with_placeholders() -> void:
	assert_vector(BulletLook.lift()).is_equal(Vector2(0, -36))
	Tuning.art.bullet_lift = 20.0
	assert_vector(BulletLook.lift()).is_equal(Vector2(0, -20))
	ArtCatalog.set_placeholders(true)
	assert_vector(BulletLook.lift()).is_equal(Vector2.ZERO)


# --- section 4.9 ---

func test_art_values_are_the_plans_and_all_on_the_panel() -> void:
	var fresh := ArtTuning.new()
	var on_disk: ArtTuning = load("res://src/data/art_tuning.tres") as ArtTuning
	var want: Dictionary = {"bullet_lift": 36.0, "shoot_pose_time": 0.15, "behind_alpha": 0.35,
		"shield_arc_radius": 28.0, "effect_shape_alpha": 0.5}
	var on_panel: Array[String] = []
	for p: TuningParam in TuningParams.slice5():
		on_panel.append(p.field)
		assert_str(p.group).is_equal("Art")
		TuningParams.write(p, Tuning.globals, Tuning.matchups, p.max_value, Tuning.heroes,
			TuningParams.extra_from(Tuning))
		assert_float(Tuning.art.get(p.field)).is_equal(p.max_value)
	assert_array(on_panel).contains_exactly_in_any_order(want.keys())
	for field: String in want:
		assert_float(fresh.get(field)).is_equal_approx(want[field], 0.0001)
		assert_float(on_disk.get(field)).is_equal_approx(want[field], 0.0001)


func test_print_values_has_an_art_block() -> void:
	var text: String = TuningParams.print_text(Tuning.globals, Tuning.matchups, Tuning.heroes,
		TuningParams.extra_from(Tuning))
	assert_str(text).contains("[art_tuning.tres]\nbullet_lift = 36.0")


# --- ground variants ---

func test_ground_variants_are_fixed_by_place_and_evenly_mixed() -> void:
	var counts: Array[int] = [0, 0, 0, 0]
	var same_as_left: int = 0
	for y: int in 60:
		for x: int in 60:
			var v: int = GroundArt.variant_at(Vector2i(x, y), 4)
			assert_int(v).is_equal(GroundArt.variant_at(Vector2i(x, y), 4))
			counts[v] += 1
			if v == GroundArt.variant_at(Vector2i(x - 1, y), 4):
				same_as_left += 1
	for n: int in counts:
		assert_int(n).is_between(780, 1020)
	assert_int(same_as_left).is_between(780, 1020)
	assert_int(GroundArt.variant_at(Vector2i(-7, -3), 4)).is_between(0, 3)


func test_every_ground_material_is_whole_in_its_atlas() -> void:
	for m: StringName in [&"mud", &"wet_mud", &"planks", &"stone", &"steps"]:
		assert_bool(ArtCatalog.TILES.has(m)).override_failure_message(m).is_true()
	var taken: Dictionary = {}
	for m: StringName in ArtCatalog.TILES:
		if m == &"bridge":
			continue  # the planks again
		var spec: Dictionary = ArtCatalog.TILES[m]
		# The mud fades out over the wet mud.
		var see_through: bool = String(m).begins_with("mud_from_")
		var size: Vector2i = ArtCatalog.tile_size(spec)
		var image: Image = (load(spec["atlas"]) as Texture2D).get_image()
		var area := Rect2i(0, spec["row"], spec["variants"] * size.x, size.y)
		assert_bool(Rect2i(Vector2i.ZERO, image.get_size() / ArtCatalog.CELL_PX).encloses(area)).is_true()
		for y: int in range(area.position.y, area.end.y):
			assert_bool(taken.has(y)).is_false()
			taken[y] = true
			for x: int in area.size.x:
				if not see_through:
					assert_float(image.get_pixel(x * ArtCatalog.CELL_PX + 32, y * ArtCatalog.CELL_PX + 32).a).is_equal(1.0)
