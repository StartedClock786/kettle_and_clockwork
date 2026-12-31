extends GdUnitTestSuite
## Slice 5 chunk 0: figures, props and ground with stand-in art ([TestArt]).
## What the pictures do; that they change nothing in play is
## test/slow/art_changes_nothing_test.gd.

const RIG: String = "res://scenes/player_rig.tscn"
const DT: float = 1.0 / 60.0
## Every enemy scene -> the art id it may use ("" = stays a placeholder).
const ENEMIES: Dictionary = {
	"walker": &"walker", "digger": &"digger", "shooter": &"shooter",
	"shielded": &"shielded", "heavy": &"heavy", "loot_runner": &"loot_runner",
	"lamp_warden": &"", "garlic_censer_monk": &"", "brother_pungent": &"",
	"pungent_acolyte": &"", "brass_shield_guard": &"", "clockwork_sentry": &"",
	"tithe_twin": &"", "flyer": &"", "training_dummy": &"", "tax_collector": &"",
	"ame1": &"", "sir_brassbottom": &"",
}


func before_test() -> void:
	ArtCatalog.use(TestArt.entries())


func after_test() -> void:
	ArtCatalog.reset()
	Tuning.load_all()


func _enemy(scene: String) -> Enemy:
	var e: Enemy = auto_free((load("res://scenes/%s.tscn" % scene) as PackedScene).instantiate())
	if e is Walker:
		(e as Walker).female = false
	if e is Shooter:
		(e as Shooter).female = false
	add_child(e)
	e.set_physics_process(false)
	return e


func _rig(at: Vector2 = Vector2.ZERO) -> Player:
	var p: Player = auto_free((load(RIG) as PackedScene).instantiate())
	add_child(p)
	p.set_physics_process(false)
	p.global_position = at
	return p


# --- who has art ---

func test_only_the_six_types_show_art_and_their_subclasses_stay_placeholders() -> void:
	for scene: String in ENEMIES:
		var e: Enemy = _enemy(scene)
		assert_str(e.art_id()).override_failure_message(scene).is_equal(ENEMIES[scene])
		assert_bool(e.shows_art()).override_failure_message(scene).is_equal(ENEMIES[scene] != &"")


func test_a_walker_can_be_a_woman_for_looks_only() -> void:
	ArtCatalog.reset()
	var w: Walker = _enemy("walker") as Walker
	var man: Array = [w.mark_height(24.0, 26.0), ArtCatalog.shadow(w.art_id()), w.stats, w.enemy_id]
	w.female = true
	assert_str(w.art_id()).is_equal("walker_f")
	assert_str(w.body_sprite.art_id).is_equal("walker_f")
	assert_bool(w.shows_art()).is_true()
	assert_array([w.mark_height(24.0, 26.0), ArtCatalog.shadow(w.art_id()), w.stats, w.enemy_id]).is_equal(man)


func test_a_shooter_can_be_a_woman_for_looks_only() -> void:
	ArtCatalog.reset()
	var s: Shooter = _enemy("shooter") as Shooter
	var man: Array = [s.mark_height(24.0, 26.0), ArtCatalog.shadow(s.art_id()), s.stats, s.enemy_id]
	s.female = true
	assert_str(s.art_id()).is_equal("shooter_f")
	assert_str(s.body_sprite.art_id).is_equal("shooter_f")
	assert_bool(s.shows_art()).is_true()
	assert_array([s.mark_height(24.0, 26.0), ArtCatalog.shadow(s.art_id()), s.stats, s.enemy_id]).is_equal(man)


func test_the_rich_shooter_has_her_own_art_and_the_shooters_stats() -> void:
	ArtCatalog.reset()
	var s: Shooter = _enemy("shooter") as Shooter
	var poor: Array = [s.mark_height(24.0, 26.0), ArtCatalog.shadow(s.art_id()), s.stats, s.enemy_id]
	s.rich = true
	for woman: bool in [false, true]:
		s.female = woman
		assert_str(s.body_sprite.art_id).is_equal("shooter_rich")
	assert_bool(s.shows_art()).is_true()
	assert_array([s.mark_height(24.0, 26.0), ArtCatalog.shadow(s.art_id()), s.stats, s.enemy_id]).is_equal(poor)
	for to: StringName in ActorSprite.DIRECTIONS:
		# Left is the right side flipped.
		var drawn: StringName = &"right" if to == &"left" else to
		s.body_sprite.show_state(ActorSprite.DIRECTIONS[to], true)
		assert_str(s.body_sprite.animation).is_equal("walk_%s" % drawn)
		assert_bool(s.body_sprite.flip_h).is_equal(to == &"left")
		s.body_sprite.show_state(ActorSprite.DIRECTIONS[to], false)
		assert_str(s.body_sprite.animation).is_equal("idle_%s" % drawn)


func test_the_rich_shooter_stares_scolds_and_is_offended_after_a_miss() -> void:
	ArtCatalog.reset()
	var s: Shooter = _enemy("shooter") as Shooter
	s.rich = true
	for to: Vector2 in [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT]:
		s.facing = to
		s._on_missed()
		for pose: Array in [["shock", Shooter.STARE_SHARE], ["scold", Shooter.SCOLD_SHARE - Shooter.STARE_SHARE],
				["huff", 1.0 - Shooter.SCOLD_SHARE]]:
			s._step_blaming(0.001)
			s.update_sprite()
			assert_str(s.body_sprite.animation).is_equal("%s_right" % pose[0])
			assert_bool(s.body_sprite.flip_h).is_equal(to == Vector2.LEFT)
			s._step_blaming(pose[1] * s.stats.miss_time)
		s.update_sprite()
		assert_str(s.body_sprite.animation).is_equal("idle_right")


func test_a_heavy_can_be_rich_for_looks_only() -> void:
	ArtCatalog.reset()
	var h: Heavy = _enemy("heavy") as Heavy
	var poor: Array = [h.mark_height(40.0, 24.0), ArtCatalog.shadow(h.art_id()), h.stats, h.enemy_id]
	assert_str(h.art_id()).is_equal("heavy")
	h.rich = true
	assert_str(h.art_id()).is_equal("heavy_rich")
	assert_str(h.body_sprite.art_id).is_equal("heavy_rich")
	assert_bool(h.shows_art()).is_true()
	assert_array([h.mark_height(40.0, 24.0), ArtCatalog.shadow(h.art_id()), h.stats, h.enemy_id]).is_equal(poor)


func test_the_rich_heavy_gathers_his_coins_before_his_stagger_ends() -> void:
	ArtCatalog.reset()
	var h: Heavy = _enemy("heavy") as Heavy
	h.rich = true
	for to: Vector2 in [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT]:
		h.facing = to
		h.stagger()
		h.update_sprite()
		var s: ActorSprite = h.body_sprite
		assert_str(s.animation).starts_with("stagger_")
		assert_int(s.frame).is_equal(0)
		var spill: float = 1.0 / s.sprite_frames.get_animation_speed(s.animation)
		assert_float(spill).is_less(h.stats.stagger_time / 2.0)
		assert_int(s.sprite_frames.get_frame_count(s.animation)).is_equal(2)
		h.heavy.reset()
		h.update_sprite()
		assert_str(s.animation).starts_with("idle_")


func test_the_rich_heavy_walks_and_stands_in_every_direction() -> void:
	ArtCatalog.reset()
	var s: ActorSprite = auto_free(ActorSprite.new())
	s.set_art(&"heavy_rich")
	for to: StringName in ActorSprite.DIRECTIONS:
		# Left is the right side flipped.
		var drawn: StringName = &"right" if to == &"left" else to
		s.show_state(ActorSprite.DIRECTIONS[to], true)
		assert_str(s.animation).is_equal("walk_%s" % drawn)
		assert_bool(s.flip_h).is_equal(to == &"left")
		s.show_state(ActorSprite.DIRECTIONS[to], false)
		assert_str(s.animation).is_equal("idle_%s" % drawn)


func test_the_glow_is_on_the_drawn_muskets_muzzle() -> void:
	ArtCatalog.reset()
	var s: Shooter = _enemy("shooter") as Shooter
	for who: Array in [[false, false], [true, false], [true, true]]:
		s.female = who[0]
		s.rich = who[1]
		for to: StringName in ActorSprite.DIRECTIONS:
			assert_bool(s.body_sprite.show_pose(&"aim", ActorSprite.DIRECTIONS[to])).is_true()
			var picture: Image = s.body_sprite.sprite_frames.get_frame_texture(s.body_sprite.animation, 0).get_image()
			if s.body_sprite.flip_h:
				picture.flip_x()
			var px: float = ArtCatalog.draw_scale(s.art_id())
			var at: Vector2i = Vector2i(s.muzzle() / px) + Vector2i(picture.get_width() / 2, ArtCatalog.feet(s.art_id()) * ArtCatalog.detail(s.art_id()))
			var near: Image = picture.get_region(Rect2i(at - Vector2i(6, 6), Vector2i(12, 12)))
			assert_bool(near.is_invisible()).override_failure_message("%s %s" % [s.art_id(), to]).is_false()


func test_shooters_are_men_and_women_and_the_quests_one_is_a_man() -> void:
	var women: int = 0
	for i: int in 200:
		women += int((auto_free(Shooter.new()) as Shooter).female)
	assert_int(women).is_between(50, 150)
	var root: Node2D = auto_free(Node2D.new())
	add_child(root)
	for i: int in 10:
		assert_bool((CrownSoldier.place(root, 1, Vector2.ZERO, 1, true) as Shooter).female).is_false()


func test_walkers_are_men_and_women_and_the_pick_leaves_the_games_numbers_alone() -> void:
	seed(7)
	var next: int = randi()
	seed(7)
	var women: int = 0
	for i: int in 200:
		var w: Walker = auto_free(Walker.new())
		women += int(w.female)
	assert_int(randi()).is_equal(next)
	assert_int(women).is_between(50, 150)


func test_an_empty_catalog_shows_only_placeholders_and_todays_heights() -> void:
	ArtCatalog.use({})
	for scene: String in ENEMIES:
		var e: Enemy = _enemy(scene)
		assert_bool(e.shows_art()).override_failure_message(scene).is_false()
		assert_vector(e.number_at()).is_equal(Vector2(0, -24))
	var p: Player = _rig()
	assert_bool(p.hero_sprite.visible).is_false()
	assert_vector(p.speech_bubble.position).is_equal(SpeechBubble.OFFSET)
	assert_vector(p.talk_bubble.position).is_equal(TalkBubble.OFFSET)
	assert_vector(p.garlic_icons.position).is_equal(Vector2.ZERO)


func test_the_placeholders_switch_goes_there_and_back_on_live_figures() -> void:
	var panel: TuningPanel = auto_free(TuningPanel.new())
	add_child(panel)
	var w: Enemy = _enemy("walker")
	var p: Player = _rig()
	assert_str(panel.placeholders_button.text).is_equal("Placeholders: off")
	panel.placeholders_button.pressed.emit()
	assert_str(panel.placeholders_button.text).is_equal("Placeholders: on")
	await await_idle_frame()
	await await_idle_frame()
	assert_bool(w.shows_art()).is_false()
	assert_bool(p.hero_sprite.visible).is_false()
	assert_vector(p.speech_bubble.position).is_equal(SpeechBubble.OFFSET)
	panel.placeholders_button.pressed.emit()
	await await_idle_frame()
	await await_idle_frame()
	assert_bool(w.shows_art()).is_true()
	assert_bool(p.hero_sprite.visible).is_true()
	assert_float(p.speech_bubble.position.y).is_equal(-(46.0 * 2.0 + 16.0))


# --- the sprite ---

func test_a_side_view_flips_and_never_flickers_when_moving_straight_up() -> void:
	var s: ActorSprite = auto_free(ActorSprite.new())
	s.set_art(&"walker")
	s.show_state(Vector2.LEFT, true)
	assert_bool(s.flip_h).is_true()
	for x: float in [0.01, -0.01, 0.0, 0.05]:
		s.show_state(Vector2(x, -1), true)
		assert_bool(s.flip_h).is_true()
	s.show_state(Vector2(1, -1), true)
	assert_bool(s.flip_h).is_false()
	assert_str(s.animation).is_equal("walk")


func test_a_four_way_figure_without_a_left_strip_flips_the_right_one() -> void:
	var s: ActorSprite = auto_free(ActorSprite.new())
	s.set_art(&"shielded")
	s.show_state(Vector2.LEFT, false, &"windup")
	assert_str(s.animation).is_equal("windup_right")
	assert_bool(s.flip_h).is_true()
	s.show_state(Vector2.UP, false, &"windup")
	assert_str(s.animation).is_equal("windup_up")
	assert_bool(s.flip_h).is_false()


func test_the_walkers_windup_poses_and_flashes_red() -> void:
	var w: Enemy = _enemy("walker")
	w.update_sprite()
	assert_float(w.body_sprite.flash_amount()).is_equal(0.0)
	w.cycle.tick(0.001, true)
	w.cycle.tick(w.stats.windup * 0.5, true)
	assert_int(w.cycle.state).is_equal(MeleeCycle.State.WINDUP)
	w.update_sprite()
	assert_str(w.body_sprite.animation).is_equal("windup")
	assert_float(w.body_sprite.flash_amount()).is_between(0.4, 0.75)
	w.cycle.reset()
	w.update_sprite()
	assert_float(w.body_sprite.flash_amount()).is_equal(0.0)


func test_a_pending_enemy_lies_on_its_side_and_stands_up_again() -> void:
	var w: Enemy = _enemy("walker")
	w.pending = PendingState.new()
	w.pending.start(3.0)
	w.update_sprite()
	assert_float(absf(w.body_sprite.rotation)).is_equal_approx(PI / 2.0, 0.001)
	assert_that(w.body_sprite.modulate).is_equal(Enemy.PENDING_COLOR)
	assert_float(w.body_sprite.position.x).is_equal(-float(TestArt.HEAD))
	w.pending.cancel()
	w.update_sprite()
	assert_float(w.body_sprite.rotation).is_equal(0.0)
	assert_vector(w.body_sprite.position).is_equal(Vector2.ZERO)
	assert_that(w.body_sprite.modulate).is_equal(Color.WHITE)


# --- the game's own enemy sheets (chunk 3) ---

func test_the_digger_shows_mound_strike_and_rest_in_every_direction() -> void:
	ArtCatalog.reset()
	var d: Digger = _enemy("digger") as Digger
	var sprite: ActorSprite = d.body_sprite
	d.velocity = Vector2(0, 80)
	d.update_sprite()
	assert_str(sprite.animation).is_equal("mound")
	d.velocity = Vector2.ZERO
	d.burrow.tick(0.001, true)
	d.burrow.tick(d.stats.telegraph_time + 0.001, true)
	assert_bool(d.burrow.is_striking()).is_true()
	for dir: Array in [[Vector2.DOWN, "down"], [Vector2.UP, "up"], [Vector2.LEFT, "left"], [Vector2.RIGHT, "right"]]:
		d.facing = dir[0]
		d.update_sprite()
		assert_str(sprite.animation).is_equal("strike_" + dir[1])
		assert_bool(sprite.flip_h).is_false()
	d.burrow.tick(d.stats.attack_active + 0.001, false)
	assert_bool(d.burrow.is_exposed()).is_true()
	d.facing = Vector2.UP
	d.velocity = Vector2(90, 0)  # knocked back
	d.update_sprite()
	assert_str(sprite.animation).is_equal("idle_up")


func test_the_rich_digger_tips_his_hat_is_shocked_and_sinks_back() -> void:
	ArtCatalog.reset()
	var d: Digger = _enemy("digger") as Digger
	var plain: Array = [d.stats, d.enemy_id]
	d.rich = true
	assert_str(d.body_sprite.art_id).is_equal("digger_rich")
	assert_array([d.stats, d.enemy_id]).is_equal(plain)
	d.update_sprite()
	assert_str(d.body_sprite.animation).is_equal("mound")
	d.burrow.tick(0.001, true)
	d.update_sprite()
	assert_str(d.body_sprite.animation).is_equal("telegraph")
	d.burrow.tick(d.stats.telegraph_time + 0.001, true)
	var hit: Hitbox = auto_free(Hitbox.new())
	hit.damage = 1.0
	hit.source_id = &"brute"
	for dir: Array in [[Vector2.DOWN, "down", false], [Vector2.UP, "up", false],
			[Vector2.LEFT, "right", true], [Vector2.RIGHT, "right", false]]:
		d.facing = dir[0]
		d._hit_left = 0.0
		d.update_sprite()
		assert_str(d.body_sprite.animation).starts_with("strike_")
		d.receive_hit(hit)
		d.update_sprite()
		assert_str(d.body_sprite.animation).is_equal("hit_" + dir[1])
		assert_bool(d.body_sprite.flip_h).is_equal(dir[2])
	d.step(Digger.HIT_SHOW + 0.001)
	d.facing = Vector2.LEFT
	d.update_sprite()
	assert_str(d.body_sprite.animation).is_equal("idle_left")
	assert_bool(d.body_sprite.flip_h).is_false()
	d.burrow.tick(d.burrow.remaining() - Digger.SINK_SHOW + 0.001, false)
	d.update_sprite()
	assert_str(d.body_sprite.animation).is_equal("sink_right")
	assert_bool(d.body_sprite.flip_h).is_true()
	d.burrow.tick(Digger.SINK_SHOW, false)
	d.update_sprite()
	assert_str(d.body_sprite.animation).is_equal("mound")


func test_a_pending_digger_stays_upright_in_his_hole() -> void:
	ArtCatalog.reset()
	var d: Digger = _enemy("digger") as Digger
	d.pending = PendingState.new()
	d.pending.start(3.0)
	d.update_sprite()
	assert_float(d.body_sprite.rotation).is_equal(0.0)
	assert_vector(d.body_sprite.position).is_equal(Vector2.ZERO)
	assert_that(d.body_sprite.modulate).is_equal(Enemy.PENDING_COLOR)
	assert_bool(String(d.body_sprite.animation).begins_with("idle_")).is_true()


func test_the_loot_runner_runs_stands_and_pants_in_every_direction() -> void:
	ArtCatalog.reset()
	var s: ActorSprite = auto_free(ActorSprite.new())
	s.set_art(&"loot_runner")
	for dir: Array in [[Vector2.DOWN, "down"], [Vector2.UP, "up"], [Vector2.LEFT, "left"], [Vector2.RIGHT, "right"]]:
		s.show_state(dir[0], true)
		assert_str(s.animation).is_equal("walk_" + dir[1])
		assert_int(s.sprite_frames.get_frame_count(s.animation)).is_equal(6)
		assert_bool(s.flip_h).is_false()
		s.show_state(dir[0], false)
		assert_str(s.animation).is_equal("idle_" + dir[1])
		s.show_state(dir[0], false, &"stumble")
		assert_str(s.animation).is_equal("stumble_" + dir[1])


func test_the_walker_walks_in_every_direction_with_his_left_flipped() -> void:
	ArtCatalog.reset()
	var s: ActorSprite = auto_free(ActorSprite.new())
	for who: StringName in [&"walker", &"walker_f"]:
		s.set_art(who)
		for dir: Array in [[Vector2.DOWN, "down", false], [Vector2.UP, "up", false],
				[Vector2.RIGHT, "right", false], [Vector2.LEFT, "right", true]]:
			s.show_state(dir[0], true)
			assert_str(s.animation).is_equal("walk_" + dir[1])
			assert_int(s.sprite_frames.get_frame_count(s.animation)).is_equal(6)
			assert_bool(s.flip_h).is_equal(dir[2])
			s.show_state(dir[0], false)
			assert_str(s.animation).is_equal("idle_" + dir[1])
			assert_bool(s.flip_h).is_equal(dir[2])


func test_a_walk_that_is_not_drawn_stands_or_is_seen_from_the_side() -> void:
	var table: Dictionary = TestArt.entries()
	table[&"stands"] = TestArt._four(&"idle_down", {&"idle": 1})
	table[&"side_only"] = TestArt._entry(ArtCatalog.FOUR, &"walk_right", {&"walk_right": 6})
	ArtCatalog.use(table)
	var s: ActorSprite = auto_free(ActorSprite.new())
	s.set_art(&"stands")
	s.show_state(Vector2.UP, true)
	assert_str(s.animation).is_equal("idle_up")
	s.set_art(&"side_only")
	for step: Array in [[Vector2.LEFT, true], [Vector2.UP, true], [Vector2.DOWN, true], [Vector2.RIGHT, false], [Vector2.DOWN, false]]:
		s.show_state(step[0], true)
		assert_str(s.animation).is_equal("walk_right")
		assert_bool(s.flip_h).is_equal(step[1])


func test_only_militia_without_art_get_the_drawn_scarf() -> void:
	ArtCatalog.reset()
	var w: Enemy = _enemy("walker")
	assert_bool(w._needs_scarf()).is_false()
	w.militia = true
	assert_bool(w._needs_scarf()).is_false()
	ArtCatalog.set_placeholders(true)
	w.body_sprite.set_art(&"walker")
	assert_bool(w._needs_scarf()).is_true()


func test_every_attack_pose_is_drawn_in_every_direction() -> void:
	ArtCatalog.reset()
	var s: ActorSprite = auto_free(ActorSprite.new())
	for figure: Array in [[&"shooter", [&"aim", &"shoot"]], [&"heavy", [&"windup", &"slam", &"stagger"]],
			[&"heavy_rich", [&"windup", &"slam", &"stagger"]],
			[&"shielded", [&"windup", &"strike"]], [&"walker", [&"windup", &"strike"]],
			[&"walker_f", [&"windup", &"strike"]], [&"shooter_f", [&"aim", &"shoot"]],
			[&"shooter_rich", [&"aim", &"shoot"]]]:
		s.set_art(figure[0])
		for pose: StringName in figure[1]:
			for dir: Vector2 in [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT]:
				assert_bool(s.show_pose(pose, dir)).override_failure_message(
					"%s %s %s" % [figure[0], pose, dir]).is_true()


func test_the_shooters_walk_in_every_direction_and_stand_when_they_stop() -> void:
	ArtCatalog.reset()
	for id: StringName in [&"shooter", &"shooter_f"]:
		var s: ActorSprite = auto_free(ActorSprite.new())
		s.set_art(id)
		for to: StringName in ActorSprite.DIRECTIONS:
			s.show_state(ActorSprite.DIRECTIONS[to], true)
			assert_str(s.animation).is_equal("walk_%s" % to)
			assert_bool(s.is_playing()).is_true()
			assert_bool(s.flip_h).is_false()
			s.show_state(ActorSprite.DIRECTIONS[to], false)
			assert_str(s.animation).is_equal("idle_%s" % to)


func test_an_enemys_steps_keep_pace_with_its_speed() -> void:
	ArtCatalog.reset()
	var s: Shooter = _enemy("shooter") as Shooter
	s.female = true
	s.facing = Vector2.RIGHT
	# 8 pictures for 50 px: at 50 px/s a round takes one second. Backing off, she
	# walks backwards.
	for speed: float in [50.0, 25.0, -50.0]:
		s.velocity = Vector2(speed, 0.0)
		s.update_sprite()
		assert_str(s.body_sprite.animation).is_equal("walk_right")
		var fps: float = ArtCatalog.entry(&"shooter_f")["anims"][&"walk_right"][2]
		assert_float(s.body_sprite.speed_scale * fps).is_equal_approx(8.0 * speed / 50.0, 0.001)
	# The man's walk has no stride: it plays as before.
	s.female = false
	s.update_sprite()
	assert_float(s.body_sprite.speed_scale).is_equal(1.0)
	# The Heavy's has.
	var h: Enemy = _enemy("heavy")
	h.velocity = Vector2(25.5, 0.0)
	h.facing = Vector2.RIGHT
	h.update_sprite()
	var heavy_fps: float = ArtCatalog.entry(&"heavy")["anims"][&"walk_right"][2]
	assert_float(h.body_sprite.speed_scale * heavy_fps).is_equal_approx(8.0 / 2.0, 0.001)


func test_the_heavy_walks_and_stands_in_every_direction() -> void:
	ArtCatalog.reset()
	var s: ActorSprite = auto_free(ActorSprite.new())
	s.set_art(&"heavy")
	for to: StringName in ActorSprite.DIRECTIONS:
		s.show_state(ActorSprite.DIRECTIONS[to], true)
		assert_str(s.animation).is_equal("walk_%s" % to)
		assert_bool(s.is_playing()).is_true()
		assert_bool(s.flip_h).is_false()
		s.show_state(ActorSprite.DIRECTIONS[to], false)
		# From the front and back he stands on the first picture of the walk.
		var side: bool = to == &"left" or to == &"right"
		assert_str(s.animation).is_equal("%s_%s" % ["idle" if side else "walk", to])
		assert_bool(s.is_playing()).is_false()


func test_the_shielded_walks_in_every_direction_and_stands_when_he_stops() -> void:
	ArtCatalog.reset()
	var s: ActorSprite = auto_free(ActorSprite.new())
	s.set_art(&"shielded")
	for to: StringName in ActorSprite.DIRECTIONS:
		# Left is the right side flipped.
		var drawn: StringName = &"right" if to == &"left" else to
		s.update_pose(ActorSprite.DIRECTIONS[to] * 50.0)
		assert_str(s.animation).is_equal("walk_%s" % drawn)
		assert_bool(s.is_playing()).is_true()
		assert_bool(s.flip_h).is_equal(to == &"left")
		s.show_state(ActorSprite.DIRECTIONS[to], false)
		assert_str(s.animation).is_equal("idle_%s" % drawn)


func test_the_shielded_keeps_step_with_the_floor() -> void:
	ArtCatalog.reset()
	var s: Shielded = _enemy("shielded") as Shielded
	for to: Vector2 in [Vector2.RIGHT, Vector2.DOWN]:
		s.facing = to
		for share: float in [0.5, 1.0]:
			s.velocity = to * s.stats.move_speed * share
			s.update_sprite()
			var sprite: ActorSprite = s.body_sprite
			var pictures: int = sprite.sprite_frames.get_frame_count(sprite.animation)
			var rounds: float = sprite.speed_scale * ArtCatalog.WALK_FPS / pictures
			assert_float(rounds * ArtCatalog.SHIELDED_STRIDE).is_equal_approx(
				s.stats.move_speed * share, 0.01)
	# Knocked back, his legs do not whirl.
	var walking: float = s.body_sprite.speed_scale
	s.velocity = Vector2.DOWN * 600.0
	s.update_sprite()
	assert_float(s.body_sprite.speed_scale).is_equal_approx(walking, 0.001)


# --- the shield ---

func test_the_shield_is_drawn_whole_and_broken_in_every_direction() -> void:
	ArtCatalog.reset()
	var s: ActorSprite = auto_free(ActorSprite.new())
	s.set_art(&"shielded_shield")
	assert_bool(s.is_shown()).is_true()
	for pose: StringName in [&"whole", &"broken"]:
		for to: StringName in ActorSprite.DIRECTIONS:
			assert_bool(s.show_pose(pose, ActorSprite.DIRECTIONS[to])).override_failure_message(
				"%s %s" % [pose, to]).is_true()


func test_shield_and_body_can_point_different_ways() -> void:
	var s: Shielded = _enemy("shielded") as Shielded
	s.facing = Vector2.DOWN
	s.shield.facing = Vector2.LEFT
	s.update_sprite()
	assert_str(s.body_sprite.facing).is_equal("down")
	assert_str(s.shield_sprite.facing).is_equal("left")
	assert_str(s.shield_sprite.animation).is_equal("whole_right")
	assert_bool(s.shield_sprite.flip_h).is_true()
	s.shield.break_shield(6.0)
	s.update_sprite()
	assert_str(s.shield_sprite.animation).is_equal("broken_right")


func test_a_shield_held_away_from_the_viewer_is_behind_the_body() -> void:
	var s: Shielded = _enemy("shielded") as Shielded
	for dir: Vector2 in [Vector2.DOWN, Vector2.UP, Vector2.RIGHT, Vector2.UP]:
		s.shield.facing = dir
		s.update_sprite()
		s.update_sprite()
		assert_bool(s.shield_sprite.get_index() < s.body_sprite.get_index()).is_equal(
			dir == Vector2.UP)
		assert_int(s.overhead.get_index()).is_greater(s.shield_sprite.get_index())
		assert_int(s.overhead.get_index()).is_greater(s.body_sprite.get_index())


# --- over the head ---

func test_marks_sit_above_a_tall_sprite_and_are_drawn_after_it() -> void:
	var head: float = TestArt.HEAD * ArtCatalog.ART_SCALE
	for scene: String in ["walker", "digger", "shooter", "shielded", "heavy", "loot_runner"]:
		var e: Enemy = _enemy(scene)
		assert_float(-e.number_at().y).override_failure_message(scene).is_greater(head)
		assert_int(e.overhead.get_index()).is_greater(e.body_sprite.get_index())


func test_talk_prompt_and_citizens_bubble_follow_the_head() -> void:
	var head: float = TestArt.HEAD * ArtCatalog.ART_SCALE
	var t: Talkable = auto_free(Talkable.new())
	t.art_id = &"person"
	add_child(t)
	assert_bool(t.body_sprite.is_shown()).is_true()
	assert_float(-t._prompt.position.y).is_greater(head)
	assert_float(-t.talk_bubble.position.y).is_greater(head)
	var c: Citizen = auto_free(Citizen.new())
	c.citizen_id = &"person"
	add_child(c)
	c.set_physics_process(false)
	assert_float(-c.bubble.position.y).is_greater(head)
	c.velocity = Vector2(-50, 0)
	c._process(DT)
	assert_str(c.body_sprite.animation).is_equal("walk")
	assert_bool(c.body_sprite.flip_h).is_true()
	c.velocity = Vector2.ZERO
	c._process(DT)
	assert_str(c.body_sprite.animation).is_equal("idle")


func test_a_person_without_art_keeps_todays_heights() -> void:
	var t: Talkable = auto_free(Talkable.new())
	add_child(t)
	assert_bool(t.body_sprite.is_shown()).is_false()
	assert_vector(t._prompt.position).is_equal(Vector2(-30, -44))
	assert_vector(t.talk_bubble.position).is_equal(TalkBubble.OFFSET)
	var c: Citizen = auto_free(Citizen.new())
	add_child(c)
	assert_vector(c.bubble.position).is_equal(Citizen.BUBBLE_OFFSET)


func test_swapping_to_a_hero_without_art_lowers_the_bubble() -> void:
	var table: Dictionary = TestArt.entries()
	table.erase(&"gunslinger")
	ArtCatalog.use(table)
	var p: Player = _rig()
	assert_float(p.speech_bubble.position.y).is_equal(-(46.0 * 2.0 + 16.0))
	p.step(DT, Vector2.ZERO, Vector2.ZERO, false, true)
	assert_str(p.active_hero_id()).is_equal("gunslinger")
	assert_vector(p.speech_bubble.position).is_equal(SpeechBubble.OFFSET)


# --- the Gunslinger's shooting pose (chunk 1) ---

func _gunslinger() -> Player:
	var p: Player = _rig()
	p.step(DT, Vector2.ZERO, Vector2.ZERO, false, true)
	assert_str(p.active_hero_id()).is_equal("gunslinger")
	return p


func test_a_shot_a_volley_and_a_flare_hold_the_shooting_pose() -> void:
	var p: Player = _gunslinger()
	var kit: GunslingerKit = p.active_kit() as GunslingerKit
	var ticks: int = roundi(Tuning.art.shoot_pose_time / DT)
	for fire: Callable in [kit.fire_shot, kit.fire_volley, kit.fire_flare]:
		fire.call(Vector2.LEFT)
		p.update_sprite()
		assert_str(p.hero_sprite.animation).is_equal("shoot_right")
		assert_bool(p.hero_sprite.flip_h).is_true()
		for i: int in ticks - 1:
			p.step(DT, Vector2.ZERO, Vector2.ZERO, false)
		assert_bool(kit.is_shooting()).is_true()
		for i: int in 2:
			p.step(DT, Vector2.ZERO, Vector2.ZERO, false)
		assert_bool(kit.is_shooting()).is_false()
		p.update_sprite()
		assert_str(p.hero_sprite.animation).is_equal("walk_right")


## Slice 5 chunk 2: every way of shooting, by the button, in every direction.
func test_a_tap_a_volley_and_a_held_flare_shoot_in_all_directions() -> void:
	ArtCatalog.reset()
	var p: Player = _gunslinger()
	var kit: GunslingerKit = p.active_kit() as GunslingerKit
	kit.upgrades = UpgradeState.new()
	var fired: Array[String] = []
	kit.shot_fired.connect(func(_b: Projectile) -> void: fired.append("shot"))
	kit.volley_fired.connect(func(_d: Vector2) -> void: fired.append("volley"))
	for dir: Vector2 in [Vector2.DOWN, Vector2.UP, Vector2.RIGHT, Vector2.LEFT]:
		var want: String = "shoot_%s" % ActorSprite.facing_for(dir)
		for skill: bool in [false, true]:
			kit.cancel()
			p.party.active_slot().attack_cd.remaining = 0.0
			p.party.active_slot().skill_cd.remaining = 0.0
			fired.clear()
			kit.step(DT, dir, false, false)
			kit.step(DT, dir, not skill, skill)
			assert_bool(fired.has("volley" if skill else "shot")).is_true()
			p.update_sprite()
			assert_str(p.hero_sprite.animation).is_equal(want)
			assert_bool(p.hero_sprite.flip_h).is_false()
		kit.cancel()
		kit.fire_flare(dir)
		p.update_sprite()
		assert_str(p.hero_sprite.animation).is_equal(want)


## The flash sits on the drawn muzzle: close by when he aims at the viewer.
func test_the_muzzle_flash_is_where_the_revolver_ends() -> void:
	var p: Player = _gunslinger()
	var kit: GunslingerKit = p.active_kit() as GunslingerKit
	for dir: Vector2 in [Vector2.DOWN, Vector2.UP, Vector2.RIGHT, Vector2.LEFT]:
		kit.shot_dir = dir
		assert_float(kit.muzzle()).is_equal(
			GunslingerKit.MUZZLES[ActorSprite.facing_for(dir)])
	kit.shot_dir = Vector2.DOWN
	# Above the ground line, not under his boots.
	assert_float(kit.muzzle()).is_less(Tuning.art.bullet_lift)
	ArtCatalog.set_placeholders(true)
	p.hero_sprite.set_art(p.hero_sprite.art_id)
	kit.shot_dir = Vector2.RIGHT
	assert_float(kit.muzzle()).is_equal(14.0)


func test_swapping_out_ends_the_shooting_pose() -> void:
	var p: Player = _gunslinger()
	var kit: GunslingerKit = p.active_kit() as GunslingerKit
	kit.fire_shot(Vector2.RIGHT)
	kit.cancel()
	assert_bool(kit.is_shooting()).is_false()


# --- a door on a painted front (chunk 1) ---

func test_a_doors_name_is_over_the_roof_only_while_its_front_shows() -> void:
	var gate: RegionGate = auto_free(RegionGate.new())
	gate.size = Vector2(48, 32)
	assert_float(gate.label_height()).is_equal(22.0)
	gate.front_art = &"front"
	assert_float(gate.label_height()).is_equal(22.0 + 64.0 * 2.0)
	ArtCatalog.set_placeholders(true)
	assert_float(gate.label_height()).is_equal(22.0)


# --- props ---

func _prop(fades: bool, footprint: Rect2 = Rect2()) -> ArtProp:
	var prop: ArtProp = auto_free(ArtProp.new())
	prop.art_id = &"front"
	prop.fades = fades
	prop.footprint = footprint
	add_child(prop)
	prop.global_position = Vector2(500, 500)
	return prop


func test_a_prop_goes_see_through_for_either_player_and_back() -> void:
	var prop: ArtProp = _prop(true)
	var p1: Player = _rig(Vector2(500, 700))
	var p2: Player = _rig(Vector2(900, 480))
	prop.update_fade()
	assert_float(prop.picture.modulate.a).is_equal(1.0)
	for p: Player in [p1, p2]:
		var was: Vector2 = p.global_position
		p.global_position = Vector2(520, 460)
		prop.update_fade()
		assert_float(prop.picture.modulate.a).is_equal_approx(0.35, 0.001)
		p.global_position = was
		prop.update_fade()
		assert_float(prop.picture.modulate.a).is_equal(1.0)


func test_a_prop_that_does_not_fade_stays_solid_to_look_at() -> void:
	var prop: ArtProp = _prop(false)
	_rig(Vector2(520, 460))
	prop.update_fade()
	assert_float(prop.picture.modulate.a).is_equal(1.0)


func test_a_props_footprint_is_there_with_and_without_art() -> void:
	for table: Dictionary in [TestArt.entries(), {}]:
		ArtCatalog.use(table)
		var prop: ArtProp = _prop(false, Rect2(-100, -64, 200, 64))
		assert_int(prop.body.collision_layer).is_equal(CollisionLayers.WORLD)
		var shape: CollisionShape2D = prop.body.get_child(0) as CollisionShape2D
		assert_vector((shape.shape as RectangleShape2D).size).is_equal(Vector2(200, 64))
		assert_vector(shape.position).is_equal(Vector2(0, -32))
		prop.update_fade()
	assert_object(_prop(false).body).is_null()


func test_a_prop_shows_the_state_it_is_told() -> void:
	var prop: ArtProp = _prop(false)
	assert_str(prop.picture.animation).is_equal("idle")
	prop.state = &"open"
	assert_str(prop.picture.animation).is_equal("open")


# --- ground ---

func test_a_ground_picture_lies_whole_over_its_cells() -> void:
	ArtCatalog.use({}, TestArt.tiles({&"mud": 3}))
	var g: GroundArt = auto_free(GroundArt.new())
	g.areas = [Rect2i(-3, 0, 12, 6)] as Array[Rect2i]
	g.materials = PackedStringArray(["mud"])
	add_child(g)
	for by: int in 2:
		for bx: int in range(-1, 3):
			var first: Vector2i = g.get_cell_atlas_coords(Vector2i(bx * 3, by * 3))
			assert_int(first.x % 3).is_equal(0)
			for y: int in 3:
				for x: int in 3:
					assert_vector(g.get_cell_atlas_coords(Vector2i(bx * 3 + x, by * 3 + y))) \
						.is_equal(first + Vector2i(x, y))


func test_ground_art_lays_its_areas_without_collision() -> void:
	ArtCatalog.use({}, TestArt.tiles({&"mud": 3, &"planks": 2}))
	var g: GroundArt = auto_free(GroundArt.new())
	g.areas = [Rect2i(0, 0, 6, 4), Rect2i(1, 1, 2, 2), Rect2i(9, 9, 2, 2)] as Array[Rect2i]
	g.materials = PackedStringArray(["mud", "planks", "not_painted_yet"])
	add_child(g)
	assert_int(g.get_used_cells().size()).is_equal(24)
	assert_int(g.get_cell_atlas_coords(Vector2i(2, 2)).y).is_equal(3)
	assert_int(g.get_cell_atlas_coords(Vector2i(0, 0)).y).is_equal(0)
	assert_int(g.tile_set.get_physics_layers_count()).is_equal(0)
	assert_bool(g.collision_enabled).is_false()
	assert_float(g.tile_set.tile_size.x * g.scale.x).is_equal(32.0)
	ArtCatalog.set_placeholders(true)
	g.rebuild()
	assert_int(g.get_used_cells().size()).is_equal(0)
