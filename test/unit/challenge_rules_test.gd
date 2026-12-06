extends GdUnitTestSuite
## Slice 2 chunk 7 (plan section 4.5): the three mini challenge templates,
## every success and failure path, and the state machine
## IDLE -> ARMED -> RUNNING -> SUCCEEDED | FAILED.

const S := ChallengeRules.State
const G: StringName = &"gunslinger"
const B: StringName = &"brute"


func _heroes(ids: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	for id: Variant in ids:
		out.append(id as StringName)
	return out


func _counter(sig: Signal) -> Array:
	var calls: Array = []
	sig.connect(func(_a: Variant = null) -> void: calls.append(1))
	return calls


# --- state machine ---

func test_starts_idle_and_allows_the_notice() -> void:
	var r := ChallengeRules.time_limit(25.0)
	assert_int(r.state).is_equal(S.IDLE)
	assert_bool(r.notice_allowed()).is_true()


func test_notice_arms_then_aggro_runs() -> void:
	var r := ChallengeRules.time_limit(25.0)
	assert_bool(r.arm()).is_true()
	assert_int(r.state).is_equal(S.ARMED)
	assert_bool(r.arm()).is_false()
	assert_bool(r.start()).is_true()
	assert_int(r.state).is_equal(S.RUNNING)
	assert_bool(r.notice_allowed()).is_false()


func test_aggro_without_the_notice_still_runs() -> void:
	var r := ChallengeRules.time_limit(25.0)
	assert_bool(r.start()).is_true()
	assert_int(r.state).is_equal(S.RUNNING)


func test_a_running_challenge_does_not_restart() -> void:
	var r := ChallengeRules.time_limit(25.0)
	r.start()
	r.tick(5.0)
	assert_bool(r.start()).is_false()
	assert_float(r.elapsed).is_equal_approx(5.0, 1e-6)


func test_clear_before_aggro_does_nothing() -> void:
	var r := ChallengeRules.no_damage()
	r.arm()
	assert_bool(r.on_cleared()).is_false()
	assert_int(r.state).is_equal(S.ARMED)


func test_success_emits_once_and_is_final() -> void:
	var r := ChallengeRules.no_damage()
	var won: Array = _counter(r.succeeded)
	r.start()
	assert_bool(r.on_cleared()).is_true()
	assert_bool(r.on_cleared()).is_false()
	r.on_wipe()
	r.reset()
	assert_int(r.state).is_equal(S.SUCCEEDED)
	assert_int(won.size()).is_equal(1)
	assert_bool(r.notice_allowed()).is_false()


func test_failure_emits_once_and_lasts_until_reset() -> void:
	var r := ChallengeRules.no_damage()
	var lost: Array = _counter(r.failed)
	r.start()
	r.on_damage(1.0)
	r.on_damage(5.0)
	r.on_wipe()
	assert_int(lost.size()).is_equal(1)
	assert_int(r.state).is_equal(S.FAILED)
	assert_bool(r.notice_allowed()).is_false()
	assert_bool(r.start()).is_false()
	assert_bool(r.on_cleared()).is_false()
	assert_int(r.state).is_equal(S.FAILED)
	r.reset()
	assert_int(r.state).is_equal(S.IDLE)
	assert_bool(r.notice_allowed()).is_true()
	assert_bool(r.start()).is_true()


func test_state_changed_reports_each_step() -> void:
	var r := ChallengeRules.time_limit(10.0)
	var seen: Array = []
	r.state_changed.connect(func(st: ChallengeRules.State) -> void: seen.append(st))
	r.arm()
	r.start()
	r.on_cleared()
	assert_array(seen).is_equal([S.ARMED, S.RUNNING, S.SUCCEEDED])


func test_mark_failed_and_mark_completed_restore_without_signals() -> void:
	var r := ChallengeRules.time_limit(10.0)
	var lost: Array = _counter(r.failed)
	var won: Array = _counter(r.succeeded)
	r.mark_failed()
	assert_int(r.state).is_equal(S.FAILED)
	r.mark_completed()
	assert_int(r.state).is_equal(S.SUCCEEDED)
	r.mark_failed()
	assert_int(r.state).is_equal(S.SUCCEEDED)
	assert_int(lost.size() + won.size()).is_equal(0)


# --- TIME_LIMIT ---

func test_time_limit_succeeds_inside_the_limit() -> void:
	var r := ChallengeRules.time_limit(25.0)
	r.start()
	r.tick(24.9)
	assert_bool(r.on_cleared()).is_true()


func test_time_limit_succeeds_exactly_at_the_limit() -> void:
	var r := ChallengeRules.time_limit(25.0)
	r.start()
	for i: int in 25 * 60:
		r.tick(1.0 / 60.0)
	assert_int(r.state).is_equal(S.RUNNING)
	assert_bool(r.on_cleared()).is_true()


func test_time_limit_fails_on_expiry() -> void:
	var r := ChallengeRules.time_limit(25.0)
	var lost: Array = _counter(r.failed)
	r.start()
	for i: int in 25 * 60:
		r.tick(1.0 / 60.0)
	r.tick(1.0 / 60.0)
	assert_int(r.state).is_equal(S.FAILED)
	assert_int(lost.size()).is_equal(1)
	assert_bool(r.on_cleared()).is_false()


func test_time_limit_counts_only_from_aggro() -> void:
	var r := ChallengeRules.time_limit(25.0)
	r.arm()
	r.tick(100.0)
	assert_int(r.state).is_equal(S.ARMED)
	r.start()
	assert_float(r.remaining()).is_equal(25.0)
	r.tick(10.0)
	assert_float(r.remaining()).is_equal_approx(15.0, 1e-6)


func test_remaining_never_goes_below_zero() -> void:
	var r := ChallengeRules.time_limit(5.0)
	r.start()
	r.tick(9.0)
	assert_float(r.remaining()).is_equal(0.0)


func test_time_limit_ignores_damage_and_heroes() -> void:
	var r := ChallengeRules.time_limit(25.0)
	r.start(_heroes([B]))
	r.on_damage(50.0)
	r.observe_heroes(_heroes([B]))
	assert_int(r.state).is_equal(S.RUNNING)


func test_time_limit_fails_on_a_wipe() -> void:
	var r := ChallengeRules.time_limit(25.0)
	r.start()
	r.on_wipe()
	assert_int(r.state).is_equal(S.FAILED)


func test_other_templates_have_no_countdown() -> void:
	assert_float(ChallengeRules.hero_only(G).remaining()).is_equal(INF)
	assert_float(ChallengeRules.no_damage().remaining()).is_equal(INF)


# --- HERO_ONLY ---

func test_hero_only_succeeds_with_the_hero_throughout() -> void:
	var r := ChallengeRules.hero_only(G)
	r.start(_heroes([G]))
	r.observe_heroes(_heroes([G]))
	assert_bool(r.on_cleared()).is_true()


func test_hero_only_fails_with_the_wrong_hero_at_aggro() -> void:
	var r := ChallengeRules.hero_only(G)
	var lost: Array = _counter(r.failed)
	r.start(_heroes([B]))
	assert_int(r.state).is_equal(S.FAILED)
	assert_int(lost.size()).is_equal(1)


func test_hero_only_fails_on_a_swap_mid_fight() -> void:
	var r := ChallengeRules.hero_only(G)
	r.start(_heroes([G]))
	r.observe_heroes(_heroes([B]))
	assert_int(r.state).is_equal(S.FAILED)
	# Swapping back does not undo it.
	r.observe_heroes(_heroes([G]))
	assert_bool(r.on_cleared()).is_false()


func test_hero_only_fails_on_an_auto_tag() -> void:
	# An auto-tag to the Brute is just another change of active hero.
	var r := ChallengeRules.hero_only(G)
	r.start(_heroes([G]))
	r.observe_heroes(_heroes([B]))
	assert_int(r.state).is_equal(S.FAILED)


func test_hero_only_ignores_swaps_before_aggro() -> void:
	var r := ChallengeRules.hero_only(G)
	r.arm()
	r.observe_heroes(_heroes([B]))
	assert_int(r.state).is_equal(S.ARMED)
	r.start(_heroes([G]))
	assert_int(r.state).is_equal(S.RUNNING)


func test_hero_only_in_2p_one_player_holding_it_is_enough() -> void:
	var r := ChallengeRules.hero_only(G)
	r.start(_heroes([G, B]))
	r.observe_heroes(_heroes([B, G]))
	r.observe_heroes(_heroes([G, G]))
	r.observe_heroes(_heroes([G, B]))
	assert_int(r.state).is_equal(S.RUNNING)
	assert_bool(r.on_cleared()).is_true()


func test_hero_only_in_2p_fails_the_moment_no_one_holds_it() -> void:
	var r := ChallengeRules.hero_only(G)
	r.start(_heroes([G, B]))
	r.observe_heroes(_heroes([B, B]))
	assert_int(r.state).is_equal(S.FAILED)


func test_hero_only_in_2p_fails_at_aggro_without_the_hero() -> void:
	var r := ChallengeRules.hero_only(G)
	r.start(_heroes([B, B]))
	assert_int(r.state).is_equal(S.FAILED)


func test_hero_only_has_no_time_limit() -> void:
	var r := ChallengeRules.hero_only(G)
	r.start(_heroes([G]))
	r.tick(1000.0)
	assert_bool(r.on_cleared()).is_true()


func test_hero_only_fails_on_a_wipe() -> void:
	var r := ChallengeRules.hero_only(G)
	r.start(_heroes([G]))
	r.on_wipe()
	assert_int(r.state).is_equal(S.FAILED)


# --- NO_DAMAGE ---

func test_no_damage_succeeds_without_damage() -> void:
	var r := ChallengeRules.no_damage()
	r.start()
	r.tick(60.0)
	r.on_damage(0.0)
	assert_bool(r.on_cleared()).is_true()


func test_no_damage_fails_on_any_damage() -> void:
	var r := ChallengeRules.no_damage()
	r.start()
	r.on_damage(0.5)
	assert_int(r.state).is_equal(S.FAILED)


func test_no_damage_ignores_damage_before_aggro() -> void:
	var r := ChallengeRules.no_damage()
	r.arm()
	r.on_damage(30.0)
	r.start()
	assert_int(r.state).is_equal(S.RUNNING)


func test_no_damage_fails_on_a_wipe() -> void:
	var r := ChallengeRules.no_damage()
	r.start()
	r.on_wipe()
	assert_int(r.state).is_equal(S.FAILED)


# --- abandon ---

func test_leaving_while_running_fails() -> void:
	var r := ChallengeRules.time_limit(25.0)
	r.start()
	r.on_abandon()
	assert_int(r.state).is_equal(S.FAILED)


func test_leaving_before_aggro_changes_nothing() -> void:
	var r := ChallengeRules.time_limit(25.0)
	r.arm()
	r.on_abandon()
	assert_int(r.state).is_equal(S.ARMED)


# --- data ---

func test_challenge_def_builds_its_rules() -> void:
	var c4: ChallengeRules = (load("res://src/data/challenge_test_field_c4.tres") as ChallengeDef).to_rules()
	assert_int(c4.template).is_equal(ChallengeRules.Template.TIME_LIMIT)
	assert_float(c4.seconds).is_equal(25.0)
	var c6: ChallengeRules = (load("res://src/data/challenge_test_field_c6.tres") as ChallengeDef).to_rules()
	assert_int(c6.template).is_equal(ChallengeRules.Template.HERO_ONLY)
	assert_str(String(c6.hero_id)).is_equal("gunslinger")


func test_template_enums_line_up() -> void:
	assert_int(ChallengeDef.Template.TIME_LIMIT).is_equal(ChallengeRules.Template.TIME_LIMIT)
	assert_int(ChallengeDef.Template.HERO_ONLY).is_equal(ChallengeRules.Template.HERO_ONLY)
	assert_int(ChallengeDef.Template.NO_DAMAGE).is_equal(ChallengeRules.Template.NO_DAMAGE)
