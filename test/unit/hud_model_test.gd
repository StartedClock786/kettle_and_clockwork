extends GdUnitTestSuite
## Chunk 10: the pure HUD snapshot follows the PartyState (HP, partner, skill
## and dash pips, swap cooldown, cue).

const DT: float = 1.0 / 60.0

var _tuning: Node


func before_test() -> void:
	_tuning = auto_free(load("res://src/autoload/tuning.gd").new())
	_tuning.load_all()


func _party() -> PartyState:
	return PartyState.new(_tuning.hero(&"brute"), _tuning.hero(&"gunslinger"))


func _tick(party: PartyState, seconds: float) -> void:
	for i: int in roundi(seconds / DT):
		party.tick(DT)


func test_null_party_gives_an_empty_model() -> void:
	var m: HudModel = HudModel.from_party(null)
	assert_float(m.active_hp_fraction).is_equal(0.0)
	assert_bool(m.cue).is_false()


func test_fresh_party_is_full_and_ready() -> void:
	var m: HudModel = HudModel.from_party(_party())
	assert_str(String(m.active_hero)).is_equal("brute")
	assert_float(m.active_hp).is_equal(140.0)
	assert_float(m.active_max_hp).is_equal(140.0)
	assert_float(m.active_hp_fraction).is_equal(1.0)
	assert_str(String(m.partner_hero)).is_equal("gunslinger")
	assert_float(m.partner_hp).is_equal(80.0)
	assert_float(m.partner_hp_fraction).is_equal(1.0)
	assert_bool(m.partner_down).is_false()
	assert_bool(m.skill_ready).is_true()
	assert_bool(m.dash_ready).is_true()
	assert_bool(m.swap_ready).is_true()
	assert_float(m.skill_fraction).is_equal(0.0)
	assert_float(m.dash_fraction).is_equal(0.0)
	assert_float(m.swap_fraction).is_equal(0.0)


func test_damage_lowers_the_active_hp_bar() -> void:
	var party: PartyState = _party()
	party.apply_damage(35.0)
	var m: HudModel = HudModel.from_party(party)
	assert_float(m.active_hp).is_equal(105.0)
	assert_float(m.active_hp_fraction).is_equal_approx(0.75, 0.0001)
	assert_float(m.partner_hp_fraction).is_equal(1.0)


func test_swap_moves_heroes_between_bar_and_portrait() -> void:
	var party: PartyState = _party()
	party.apply_damage(70.0)  # Brute at 70 / 140
	party.request_swap()
	var m: HudModel = HudModel.from_party(party)
	assert_str(String(m.active_hero)).is_equal("gunslinger")
	assert_float(m.active_hp_fraction).is_equal(1.0)
	assert_str(String(m.partner_hero)).is_equal("brute")
	assert_float(m.partner_hp_fraction).is_equal_approx(0.5, 0.0001)


func test_swap_cooldown_fraction_counts_down() -> void:
	var party: PartyState = _party()
	party.request_swap()
	var m: HudModel = HudModel.from_party(party)
	assert_bool(m.swap_ready).is_false()
	assert_float(m.swap_fraction).is_equal(1.0)
	_tick(party, 0.5)
	assert_float(HudModel.from_party(party).swap_fraction).is_equal_approx(0.75, 0.001)
	_tick(party, 1.5)
	m = HudModel.from_party(party)
	assert_bool(m.swap_ready).is_true()
	assert_float(m.swap_fraction).is_equal(0.0)


func test_skill_pip_follows_the_active_heros_skill_cooldown() -> void:
	var party: PartyState = _party()
	party.active_slot().skill_cd.start()  # Brute, 6 s
	var m: HudModel = HudModel.from_party(party)
	assert_bool(m.skill_ready).is_false()
	assert_float(m.skill_fraction).is_equal(1.0)
	_tick(party, 3.0)
	assert_float(HudModel.from_party(party).skill_fraction).is_equal_approx(0.5, 0.001)


func test_skill_pip_shows_the_incoming_heros_own_cooldown_after_a_swap() -> void:
	var party: PartyState = _party()
	party.active_slot().skill_cd.start()  # only the Brute's skill is cooling down
	party.request_swap()
	var m: HudModel = HudModel.from_party(party)
	assert_bool(m.skill_ready).is_true()
	assert_float(m.skill_fraction).is_equal(0.0)


func test_dash_pip_follows_the_dash_cooldown() -> void:
	var party: PartyState = _party()
	party.active_slot().dash.try_start(Vector2.RIGHT)
	party.tick(DT)
	var m: HudModel = HudModel.from_party(party)
	assert_bool(m.dash_ready).is_false()
	assert_float(m.dash_fraction).is_greater(0.9)
	_tick(party, 1.2)
	m = HudModel.from_party(party)
	assert_bool(m.dash_ready).is_true()
	assert_float(m.dash_fraction).is_equal(0.0)


func test_downed_partner_shows_down_and_blocks_swap() -> void:
	var party: PartyState = _party()
	party.apply_damage(140.0)  # Brute falls, Gunslinger auto-tags in
	_tick(party, 2.5)           # swap cooldown long over
	var m: HudModel = HudModel.from_party(party)
	assert_str(String(m.active_hero)).is_equal("gunslinger")
	assert_bool(m.partner_down).is_true()
	assert_float(m.partner_hp_fraction).is_equal(0.0)
	assert_bool(m.swap_ready).is_false()
	assert_float(m.swap_fraction).is_equal(0.0)


func test_cue_is_carried_through() -> void:
	assert_bool(HudModel.from_party(_party(), true).cue).is_true()
	assert_bool(HudModel.from_party(_party(), false).cue).is_false()
