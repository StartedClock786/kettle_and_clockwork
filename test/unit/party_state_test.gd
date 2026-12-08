extends GdUnitTestSuite

const DT: float = 1.0 / 60.0

var _tuning: Node
var party: PartyState


func before_test() -> void:
	_tuning = auto_free(load("res://src/autoload/tuning.gd").new())
	_tuning.load_all()
	party = PartyState.new(_tuning.hero(&"brute"), _tuning.hero(&"gunslinger"))


func _hp(index: int) -> float:
	return party.slots[index].health.current


# --- setup ---

func test_starts_with_the_first_hero_active_at_full_hp() -> void:
	assert_int(party.active).is_equal(0)
	assert_str(String(party.active_slot().hero_id())).is_equal("brute")
	assert_str(String(party.stowed_slot().hero_id())).is_equal("gunslinger")
	assert_float(_hp(0)).is_equal(140.0)
	assert_float(_hp(1)).is_equal(80.0)
	assert_bool(party.can_swap()).is_true()
	assert_bool(party.is_wiped()).is_false()


func test_each_hero_has_its_own_cooldown_lengths() -> void:
	assert_float(party.slots[0].skill_cd.duration).is_equal(6.0)
	assert_float(party.slots[1].skill_cd.duration).is_equal(7.0)
	assert_float(party.slots[0].attack_cd.duration).is_equal(0.45)
	assert_float(party.slots[1].attack_cd.duration).is_equal(0.30)
	assert_float(party.slots[0].dash.cooldown.duration).is_equal(1.2)


# --- Quick-Swap ---

func test_swap_succeeds_when_ready() -> void:
	assert_bool(party.request_swap()).is_true()
	assert_int(party.active).is_equal(1)


func test_swap_starts_the_two_second_cooldown() -> void:
	party.request_swap()
	assert_float(party.swap_cd.remaining).is_equal(2.0)
	assert_bool(party.can_swap()).is_false()


func test_swap_is_rejected_on_cooldown() -> void:
	party.request_swap()
	assert_bool(party.request_swap()).is_false()
	assert_int(party.active).is_equal(1)


func test_swap_is_allowed_again_after_exactly_two_seconds() -> void:
	party.request_swap()
	for i: int in 119:
		party.tick(DT)
	assert_bool(party.request_swap()).is_false()
	for i: int in 2:
		party.tick(DT)
	assert_bool(party.request_swap()).is_true()
	assert_int(party.active).is_equal(0)


func test_swap_cooldown_length_follows_the_tuned_value() -> void:
	party.swap_cooldown_time = 1.5
	party.request_swap()
	assert_float(party.swap_cd.remaining).is_equal(1.5)


func test_no_panic_button_with_low_hp() -> void:
	party.request_swap()  # cooldown running
	party.apply_damage(0.0)
	party.tick(0.2)
	party.apply_damage(70.0)  # gunslinger at 10 HP
	assert_float(_hp(1)).is_equal(10.0)
	assert_bool(party.request_swap()).is_false()
	assert_int(party.active).is_equal(1)


func test_swap_gives_the_incoming_hero_brief_invulnerability() -> void:
	party.request_swap()
	assert_bool(party.is_invulnerable()).is_true()
	assert_float(party.apply_damage(30.0)).is_equal(0.0)
	assert_float(_hp(1)).is_equal(80.0)
	party.tick(0.1)
	assert_bool(party.is_invulnerable()).is_true()
	party.tick(0.06)
	assert_bool(party.is_invulnerable()).is_false()
	assert_float(party.apply_damage(30.0)).is_equal(30.0)


func test_each_hero_keeps_its_own_hp_across_swaps() -> void:
	party.apply_damage(40.0)
	party.request_swap()
	party.tick(2.0)
	party.request_swap()
	assert_float(_hp(0)).is_equal(100.0)
	assert_float(_hp(1)).is_equal(80.0)


func test_swap_signal_reports_from_and_to() -> void:
	var events: Array = []
	party.swapped.connect(func(from_index: int, to_index: int) -> void: events.append([from_index, to_index]))
	party.request_swap()
	assert_array(events).is_equal([[0, 1]])


func test_rejected_swap_emits_nothing() -> void:
	var events: Array = []
	party.swapped.connect(func(_f: int, _t: int) -> void: events.append(1))
	party.request_swap()
	party.request_swap()
	assert_int(events.size()).is_equal(1)


func test_swap_cancels_the_outgoing_dash() -> void:
	party.active_slot().dash.try_start(Vector2.RIGHT)
	assert_bool(party.slots[0].dash.is_dashing()).is_true()
	party.request_swap()
	assert_bool(party.slots[0].dash.is_dashing()).is_false()


# --- background cooldowns ---

func test_stowed_hero_keeps_ticking_every_cooldown() -> void:
	var brute: HeroSlot = party.slots[0]
	brute.skill_cd.start()
	brute.attack_cd.start()
	brute.dash.try_start(Vector2.RIGHT)
	party.request_swap()  # the Brute is stowed now
	party.tick(0.3)
	assert_float(brute.skill_cd.remaining).is_equal_approx(5.7, 0.0001)
	assert_float(brute.attack_cd.remaining).is_equal_approx(0.15, 0.0001)
	assert_float(brute.dash.cooldown.remaining).is_equal_approx(0.9, 0.0001)


func test_stowed_cooldown_is_ready_when_swapping_back() -> void:
	var brute: HeroSlot = party.slots[0]
	brute.skill_cd.start()
	party.request_swap()
	for i: int in 360:  # 6 seconds in the background
		party.tick(DT)
	assert_bool(brute.skill_cd.is_ready()).is_true()
	assert_bool(party.request_swap()).is_true()
	assert_bool(party.active_slot().skill_cd.is_ready()).is_true()


func test_active_hero_cooldowns_tick_too() -> void:
	party.active_slot().skill_cd.start()
	party.tick(1.0)
	assert_float(party.active_slot().skill_cd.remaining).is_equal_approx(5.0, 0.0001)


# --- auto-tag ---

func test_auto_tag_when_the_active_hero_falls() -> void:
	party.apply_damage(140.0)
	assert_bool(party.slots[0].is_dead()).is_true()
	assert_int(party.active).is_equal(1)
	assert_bool(party.is_wiped()).is_false()


func test_auto_tag_ignores_the_swap_cooldown() -> void:
	party.request_swap()  # swap cooldown now running (2.0)
	party.tick(0.5)
	assert_bool(party.can_swap()).is_false()
	party.apply_damage(80.0)  # the Gunslinger falls
	assert_int(party.active).is_equal(0)
	assert_bool(party.slots[1].is_dead()).is_true()


func test_auto_tag_sets_the_swap_cooldown_to_two_seconds() -> void:
	party.request_swap()
	party.tick(1.5)  # 0.5 s of swap cooldown left
	party.apply_damage(80.0)
	assert_float(party.swap_cd.remaining).is_equal(2.0)


func test_auto_tag_starts_the_cooldown_even_when_it_was_ready() -> void:
	assert_bool(party.swap_cd.is_ready()).is_true()
	party.apply_damage(140.0)
	assert_float(party.swap_cd.remaining).is_equal(2.0)


func test_auto_tag_grants_the_incoming_hero_invulnerability() -> void:
	party.apply_damage(140.0)
	assert_bool(party.is_invulnerable()).is_true()
	assert_float(party.apply_damage(20.0)).is_equal(0.0)


func test_downed_signal_fires_once_per_fall() -> void:
	var downed: Array = []
	party.hero_downed.connect(func(index: int) -> void: downed.append(index))
	party.apply_damage(140.0)
	assert_array(downed).is_equal([0])


func test_fallen_hero_is_not_swappable_in() -> void:
	party.apply_damage(140.0)  # Brute down, Gunslinger active
	party.tick(10.0)
	assert_bool(party.can_swap()).is_false()
	assert_bool(party.request_swap()).is_false()
	assert_int(party.active).is_equal(1)


func test_fallen_hero_stays_down_until_rest() -> void:
	party.apply_damage(140.0)
	party.tick(60.0)
	assert_float(_hp(0)).is_equal(0.0)


# --- damage ---

func test_damage_reports_the_hp_actually_removed() -> void:
	assert_float(party.apply_damage(30.0)).is_equal(30.0)
	assert_float(party.apply_damage(500.0)).is_equal(110.0)


func test_damage_only_hits_the_active_hero() -> void:
	party.apply_damage(30.0)
	assert_float(_hp(0)).is_equal(110.0)
	assert_float(_hp(1)).is_equal(80.0)


func test_zero_and_negative_damage_do_nothing() -> void:
	assert_float(party.apply_damage(0.0)).is_equal(0.0)
	assert_float(party.apply_damage(-5.0)).is_equal(0.0)
	assert_float(_hp(0)).is_equal(140.0)


func test_dash_makes_the_party_invulnerable() -> void:
	party.active_slot().dash.try_start(Vector2.RIGHT)
	assert_bool(party.is_invulnerable()).is_true()
	assert_float(party.apply_damage(50.0)).is_equal(0.0)
	assert_float(_hp(0)).is_equal(140.0)


# --- wipe ---

func _wipe() -> void:
	party.apply_damage(140.0)  # Brute down, auto-tag
	party.tick(0.2)  # let the swap invulnerability end
	party.apply_damage(80.0)  # Gunslinger down


func test_wipe_when_both_heroes_are_at_zero() -> void:
	_wipe()
	assert_bool(party.is_wiped()).is_true()
	assert_float(_hp(0)).is_equal(0.0)
	assert_float(_hp(1)).is_equal(0.0)


func test_wipe_signal_fires_exactly_once() -> void:
	var count: Array = [0]
	party.wiped.connect(func() -> void: count[0] += 1)
	_wipe()
	party.apply_damage(10.0)
	party.tick(1.0)
	party.apply_damage(10.0)
	assert_int(count[0]).is_equal(1)


func test_wiped_party_takes_no_damage_and_cannot_swap() -> void:
	_wipe()
	assert_float(party.apply_damage(10.0)).is_equal(0.0)
	party.tick(5.0)
	assert_bool(party.request_swap()).is_false()


func test_not_wiped_with_one_hero_standing() -> void:
	party.apply_damage(140.0)
	assert_bool(party.is_wiped()).is_false()


# --- campfire rest and reset ---

func test_rest_heals_and_revives_everyone() -> void:
	_wipe()
	party.rest()
	assert_bool(party.is_wiped()).is_false()
	assert_float(_hp(0)).is_equal(140.0)
	assert_float(_hp(1)).is_equal(80.0)


func test_rest_revives_a_single_fallen_hero() -> void:
	party.apply_damage(140.0)
	party.rest()
	assert_float(_hp(0)).is_equal(140.0)
	party.tick(5.0)
	assert_bool(party.request_swap()).is_true()


func test_rest_resets_every_cooldown() -> void:
	party.slots[0].skill_cd.start()
	party.slots[1].attack_cd.start()
	party.slots[1].dash.cooldown.start()
	party.request_swap()
	party.rest()
	assert_bool(party.slots[0].skill_cd.is_ready()).is_true()
	assert_bool(party.slots[1].attack_cd.is_ready()).is_true()
	assert_bool(party.slots[1].dash.cooldown.is_ready()).is_true()
	assert_bool(party.swap_cd.is_ready()).is_true()
	assert_bool(party.is_invulnerable()).is_false()


func test_rest_keeps_the_active_hero() -> void:
	party.request_swap()
	party.rest()
	assert_int(party.active).is_equal(1)


func test_reset_to_start_makes_the_first_hero_active() -> void:
	_wipe()
	party.reset_to_start()
	assert_int(party.active).is_equal(0)
	assert_bool(party.is_wiped()).is_false()
	assert_float(_hp(0)).is_equal(140.0)


func test_party_can_be_wiped_again_after_a_reset() -> void:
	var count: Array = [0]
	party.wiped.connect(func() -> void: count[0] += 1)
	_wipe()
	party.reset_to_start()
	_wipe()
	assert_int(count[0]).is_equal(2)


# --- Slice 3 chunk 1 (section 4.1): shared slots and a party of one ---

func test_from_slots_shares_the_slots_hp_and_cooldowns() -> void:
	var brute := HeroSlot.new(_tuning.hero(&"brute"))
	var vampire := HeroSlot.new(_tuning.hero(&"vampire"))
	var built: Array[HeroSlot] = [vampire, brute]
	var p := PartyState.from_slots(built)
	assert_object(p.slots[0]).is_same(vampire)
	assert_object(p.slots[1]).is_same(brute)
	assert_int(p.active).is_equal(0)
	p.apply_damage(30.0)
	assert_float(vampire.health.current).is_equal(70.0)
	vampire.skill_cd.start()
	var again: Array[HeroSlot] = [brute, vampire]
	var other := PartyState.from_slots(again)
	assert_float(other.slots[1].health.current).is_equal(70.0)
	assert_bool(other.slots[1].skill_cd.is_ready()).is_false()


func test_a_party_of_one_has_no_partner_and_cannot_swap() -> void:
	var solo: Array[HeroSlot] = [HeroSlot.new(_tuning.hero(&"gunslinger"))]
	var p := PartyState.from_slots(solo)
	assert_bool(p.has_partner()).is_false()
	assert_object(p.stowed_slot()).is_null()
	assert_int(p.stowed_index()).is_equal(-1)
	assert_bool(p.can_swap()).is_false()
	assert_bool(p.request_swap()).is_false()
	assert_int(p.active).is_equal(0)


func test_a_party_of_one_wipes_when_its_hero_falls() -> void:
	var solo: Array[HeroSlot] = [HeroSlot.new(_tuning.hero(&"gunslinger"))]
	var p := PartyState.from_slots(solo)
	var wiped: Array[bool] = [false]
	p.wiped.connect(func() -> void: wiped[0] = true)
	p.apply_damage(99999.0)
	assert_bool(p.is_wiped()).is_true()
	assert_bool(wiped[0]).is_true()
	assert_int(p.active).is_equal(0)


func test_hud_model_of_a_party_of_one_has_no_partner() -> void:
	var solo: Array[HeroSlot] = [HeroSlot.new(_tuning.hero(&"brute"))]
	var m: HudModel = HudModel.from_party(PartyState.from_slots(solo))
	assert_str(String(m.active_hero)).is_equal("brute")
	assert_str(String(m.partner_hero)).is_equal("")
	assert_bool(m.swap_ready).is_false()
