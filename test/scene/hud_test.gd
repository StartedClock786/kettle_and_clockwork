extends GdUnitTestSuite
## Chunk 10: each PlayerRig has its own tiny HUD that reflects its PartyState
## (HP, partner portrait, skill and dash pips, swap cooldown) and flashes the
## partner portrait while the opportunity cue is on.
##
## Rigs and enemies have their own physics processing switched off, so only
## the ticks the test drives happen.

const DT: float = 1.0 / 60.0
const RIG: String = "res://scenes/player_rig.tscn"
const SHIELDED: String = "res://scenes/shielded.tscn"
const ORIGIN: Vector2 = Vector2(400, 400)


func after_test() -> void:
	Tuning.load_all()


func _rig() -> Player:
	var p: Player = scene_runner(RIG).scene() as Player
	p.set_physics_process(false)
	p.global_position = ORIGIN
	return p


func _drive(p: Player, ticks: int, move: Vector2 = Vector2.ZERO, dash: bool = false,
		swap: bool = false, skill: bool = false) -> void:
	for i: int in ticks:
		p.step(DT, move, Vector2.ZERO, dash and i == 0, swap and i == 0, false, skill)


func _shielded(offset: Vector2) -> Shielded:
	var s: Shielded = auto_free(load(SHIELDED).instantiate()) as Shielded
	add_child(s)
	s.set_physics_process(false)
	s.global_position = ORIGIN + offset
	s.shield.facing = Vector2.LEFT
	return s


# --- structure ---

func test_hud_lives_in_the_rigs_own_hud_layer_under_the_wipe_fade() -> void:
	var p: Player = _rig()
	assert_object(p.hud_view).is_not_null()
	var layer: CanvasLayer = p.get_node("HUD") as CanvasLayer
	assert_bool(p.hud_view.get_parent() == layer).is_true()
	assert_int(p.hud_view.get_index()).is_less(p.wipe_fade.get_index())
	assert_int(p.hud_view.mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)


func test_each_rig_has_its_own_hud() -> void:
	var a: Player = _rig()
	var b: Player = _rig()
	assert_bool(a.hud_view != b.hud_view).is_true()
	a.take_damage(70.0)
	assert_float(a.hud_view.model.active_hp).is_equal(70.0)
	assert_float(b.hud_view.model.active_hp).is_equal(140.0)


func test_hud_starts_full_and_ready() -> void:
	var m: HudModel = _rig().hud_view.model
	assert_str(String(m.active_hero)).is_equal("brute")
	assert_str(String(m.partner_hero)).is_equal("gunslinger")
	assert_float(m.active_hp_fraction).is_equal(1.0)
	assert_float(m.partner_hp_fraction).is_equal(1.0)
	assert_bool(m.skill_ready and m.dash_ready and m.swap_ready).is_true()


# --- reflects PartyState ---

func test_hp_bar_follows_damage_at_once() -> void:
	var p: Player = _rig()
	p.take_damage(35.0)
	assert_float(p.hud_view.model.active_hp).is_equal(105.0)
	assert_float(p.hud_view.model.active_hp_fraction).is_equal_approx(0.75, 0.0001)


func test_swap_swaps_bar_and_portrait_and_starts_the_swap_indicator() -> void:
	var p: Player = _rig()
	p.take_damage(70.0)
	_drive(p, 1, Vector2.ZERO, false, true)
	var m: HudModel = p.hud_view.model
	assert_str(String(m.active_hero)).is_equal("gunslinger")
	assert_float(m.active_hp).is_equal(80.0)
	assert_str(String(m.partner_hero)).is_equal("brute")
	assert_float(m.partner_hp_fraction).is_equal_approx(0.5, 0.0001)
	assert_bool(m.swap_ready).is_false()
	assert_float(m.swap_fraction).is_greater(0.95)


func test_swap_indicator_counts_down_and_becomes_ready() -> void:
	var p: Player = _rig()
	_drive(p, 1, Vector2.ZERO, false, true)
	_drive(p, 60)  # 1 s of the 2 s cooldown
	assert_float(p.hud_view.model.swap_fraction).is_equal_approx(0.5, 0.02)
	assert_bool(p.hud_view.model.swap_ready).is_false()
	_drive(p, 61)
	assert_bool(p.hud_view.model.swap_ready).is_true()
	assert_float(p.hud_view.model.swap_fraction).is_equal(0.0)


func test_dash_pip_empties_on_dash_and_refills() -> void:
	var p: Player = _rig()
	_drive(p, 1, Vector2.RIGHT, true)
	assert_bool(p.hud_view.model.dash_ready).is_false()
	assert_float(p.hud_view.model.dash_fraction).is_greater(0.9)
	_drive(p, 36)  # about 0.6 s
	assert_float(p.hud_view.model.dash_fraction).is_equal_approx(0.5, 0.03)
	_drive(p, 40)
	assert_bool(p.hud_view.model.dash_ready).is_true()


func test_skill_pip_empties_after_the_brutes_shockwave_and_refills() -> void:
	var p: Player = _rig()
	_drive(p, 1, Vector2.ZERO, false, false, true)  # press E
	_drive(p, 1)                                      # release: tap wave
	assert_bool(p.hud_view.model.skill_ready).is_false()
	assert_float(p.hud_view.model.skill_fraction).is_greater(0.95)
	_drive(p, 180)  # 3 s of 6 s
	assert_float(p.hud_view.model.skill_fraction).is_equal_approx(0.5, 0.02)
	_drive(p, 181)
	assert_bool(p.hud_view.model.skill_ready).is_true()


func test_downed_partner_shows_on_the_portrait() -> void:
	var p: Player = _rig()
	p.take_damage(140.0)  # Brute falls, Gunslinger auto-tags in
	var m: HudModel = p.hud_view.model
	assert_str(String(m.active_hero)).is_equal("gunslinger")
	assert_bool(m.partner_down).is_true()
	assert_bool(m.swap_ready).is_false()


func test_rest_refills_the_hud() -> void:
	var p: Player = _rig()
	p.take_damage(50.0)
	_drive(p, 1, Vector2.RIGHT, true)
	p.rest()
	var m: HudModel = p.hud_view.model
	assert_float(m.active_hp_fraction).is_equal(1.0)
	assert_bool(m.dash_ready).is_true()


func test_wipe_respawn_shows_the_brute_full_again() -> void:
	var p: Player = _rig()
	p.take_damage(140.0)  # Brute falls, Gunslinger auto-tags in
	_drive(p, 10)          # past the 0.15 s auto-tag invulnerability
	p.take_damage(80.0)    # wipe
	assert_bool(p.wipe_fade.is_playing()).is_true()
	var m: HudModel = p.hud_view.model
	assert_str(String(m.active_hero)).is_equal("brute")
	assert_float(m.active_hp_fraction).is_equal(1.0)
	assert_bool(m.partner_down).is_false()


# --- opportunity cue flash ---

func test_cue_flash_is_off_with_no_shield_around() -> void:
	var p: Player = _rig()
	_drive(p, 2)
	assert_bool(p.hud_view.cue_flashing).is_false()
	assert_bool(p.hud_view.flash_lit()).is_false()
	assert_bool(p.hud_view.model.cue).is_false()


func test_cue_flash_fires_when_a_shield_is_in_range() -> void:
	var p: Player = _rig()
	_shielded(Vector2(200, 0))
	_drive(p, 1)
	assert_bool(p.hud_view.cue_flashing).is_true()
	assert_bool(p.hud_view.model.cue).is_true()
	assert_bool(p.hud_view.flash_lit()).is_true()


func test_cue_flash_pulses() -> void:
	var p: Player = _rig()
	_shielded(Vector2(200, 0))
	_drive(p, 1)
	assert_bool(p.hud_view.flash_lit()).is_true()
	_drive(p, 16)  # past one 0.25 s half-period
	assert_bool(p.hud_view.flash_lit()).is_false()
	_drive(p, 15)
	assert_bool(p.hud_view.flash_lit()).is_true()


func test_cue_flash_clears_when_the_shield_breaks() -> void:
	var p: Player = _rig()
	var s: Shielded = _shielded(Vector2(200, 0))
	_drive(p, 1)
	assert_bool(p.hud_view.cue_flashing).is_true()
	s.shield.break_shield(6.0)
	_drive(p, 1)
	assert_bool(p.hud_view.cue_flashing).is_false()
	assert_bool(p.hud_view.flash_lit()).is_false()
	assert_bool(p.hud_view.model.cue).is_false()


func test_cue_flash_clears_when_the_partner_skill_goes_on_cooldown() -> void:
	var p: Player = _rig()
	_shielded(Vector2(200, 0))
	_drive(p, 1)
	assert_bool(p.hud_view.cue_flashing).is_true()
	p.party.stowed_slot().skill_cd.start()
	_drive(p, 1)
	assert_bool(p.hud_view.cue_flashing).is_false()


func test_cue_flash_is_per_player() -> void:
	var near: Player = _rig()
	var far: Player = _rig()
	far.global_position = ORIGIN + Vector2(-1000, 0)
	_shielded(Vector2(200, 0))
	_drive(near, 1)
	_drive(far, 1)
	assert_bool(near.hud_view.cue_flashing).is_true()
	assert_bool(far.hud_view.cue_flashing).is_false()
