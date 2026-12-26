extends GdUnitTestSuite
## Slice 4.5 chunk 4 (plan sections 2 and 4.6): tonics and max HP in play.
## R heals the active hero 35% from one save-wide belt; every refusal keeps
## the tonic; the pip comes and goes; it works in every boss arena. Max HP is
## the hero's own plus 5% per certificate and 15% while soup lasts.
##
## Regions run with their processing off, so only the ticks a test drives
## happen; the real key is in test/input/tonic_input_test.gd.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")
const PANEL: GDScript = preload("res://src/ui/tuning_panel.gd")
const DT: float = 1.0 / 60.0
const BASE: Dictionary = {&"brute": 140.0, &"gunslinger": 80.0, &"vampire": 100.0}

var _dir: String
var _gs: Node
var _router: Node


func before_test() -> void:
	Tuning.load_all()
	_dir = create_temp_dir("tonic_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	var host: Node2D = auto_free(Node2D.new())
	add_child(host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, host)
	add_child(_router)


func after_test() -> void:
	Tuning.load_all()
	SaveStoreTestHelper.remove_tree(_dir)


# --- helpers ---

## A new game with the Vampire recruited, in the Test Field, carrying
## [param tonics].
func _field(tonics: int = 0, players: int = 1) -> Region:
	_gs.player_count = players
	_gs.new_game()
	_gs.recruit_hero(&"vampire")
	_gs.data.tonics = tonics
	_router.start_game()
	return _go(WorldMap.TEST_FIELD, &"field_fire")


func _go(scene: StringName, spawn: StringName) -> Region:
	var r: Region = _router.go_to(scene, spawn) as Region
	r.process_mode = Node.PROCESS_MODE_DISABLED
	return r


func _p(index: int = 1) -> Player:
	return _router.current_region().player(index)


func _hp(index: int = 1) -> Health:
	return _p(index).party.active_slot().health


## One tick, pressing R when [param press].
func _tick(press: bool = false, p: Player = null) -> void:
	(p if p != null else _p()).step(DT, Vector2.ZERO, Vector2.ZERO, false, false, false, false,
		press)


func _wait(seconds: float) -> void:
	for i: int in ceili(seconds / DT) + 1:
		_tick()


func _on_disk() -> SaveData:
	return SaveStore.new(_dir).read().data


func _certificates(count: int) -> void:
	_gs.data.health_certificates.clear()
	for i: int in count:
		_gs.data.health_certificates.append(StringName("region_%d" % i))


func _assert_max(hero: StringName, expected: float) -> void:
	assert_float(_p().slot_for(hero).health.max_hp).override_failure_message(
		"%s: %s, not %s" % [hero, _p().slot_for(hero).health.max_hp, expected]).is_equal(expected)


func _labels() -> Array[String]:
	var out: Array[String] = []
	for n: Node in _p().get_parent().get_children():
		if n is DamageNumber:
			out.append((n as DamageNumber).text)
	return out


# --- drinking ---

func test_a_tonic_heals_the_active_hero_35_percent_and_saves() -> void:
	_field(2)
	_hp().current = 40.0
	var partner: Health = _p().party.stowed_slot().health
	partner.current = 10.0
	_tick(true)
	assert_float(_hp().current).is_equal_approx(89.0, 0.001)
	assert_float(partner.current).is_equal(10.0)
	assert_int(_gs.data.tonics).is_equal(1)
	assert_int(_on_disk().tonics).is_equal(1)
	assert_array(_labels()).is_equal(["+35%"])


func test_a_tonic_never_heals_past_max() -> void:
	_field(1)
	_hp().current = 130.0
	_tick(true)
	assert_float(_hp().current).is_equal(140.0)


func test_a_tonic_counts_the_raised_max() -> void:
	_field(1)
	_certificates(1)
	_tick()
	_hp().current = 10.0
	_tick(true)
	assert_float(_hp().current).is_equal_approx(10.0 + 147.0 * 0.35, 0.001)


func test_it_works_while_moving_and_attacking() -> void:
	_field(1)
	_hp().current = 40.0
	_p().step(DT, Vector2.DOWN, Vector2.RIGHT, false, false, true, false, true)
	assert_float(_hp().current).is_equal_approx(89.0, 0.001)
	assert_float(_p().velocity.length()).is_greater(0.0)


func test_after_a_swap_on_the_same_tick_the_hero_who_came_in_drinks() -> void:
	_field(1)
	for s: HeroSlot in _p().party.slots:
		s.health.current = 20.0
	_p().step(DT, Vector2.ZERO, Vector2.ZERO, false, true, false, false, true)
	assert_float(_p().slot_for(&"gunslinger").health.current).is_equal_approx(48.0, 0.001)
	assert_float(_p().slot_for(&"brute").health.current).is_equal(20.0)


func test_the_gap_between_two_drinks_is_one_second() -> void:
	_field(3)
	_hp().current = 1.0
	_tick(true)
	for i: int in 58:
		_tick(true)
	assert_int(_gs.data.tonics).is_equal(2)
	_tick()
	_tick()
	_tick(true)
	assert_int(_gs.data.tonics).is_equal(1)


func test_every_refusal_keeps_the_tonic_and_says_nothing() -> void:
	_field(2)
	_tick(true)  # full HP
	assert_int(_gs.data.tonics).is_equal(2)
	_hp().current = 40.0
	var menu: Node = auto_free(Node.new())  # any menu or talk is a modal
	_p().open_modal(menu)
	_tick(true)
	_p().close_modal(menu)
	assert_int(_gs.data.tonics).is_equal(2)
	var load_carried: Node = auto_free(Node.new())
	add_child(load_carried)
	_p().carrying = load_carried
	_tick(true)
	_p().carrying = null
	assert_int(_gs.data.tonics).is_equal(2)
	assert_float(_hp().current).is_equal(40.0)
	assert_array(_labels()).is_empty()
	# None of them started the gap.
	_tick(true)
	assert_int(_gs.data.tonics).is_equal(1)


func test_with_none_left_nothing_happens() -> void:
	_field(0)
	_hp().current = 40.0
	_tick(true)
	assert_float(_hp().current).is_equal(40.0)
	assert_int(_gs.data.tonics).is_equal(0)
	assert_array(_labels()).is_empty()


func test_the_pip_comes_and_goes() -> void:
	_field(0)
	_tick()
	assert_bool(_p().hud_view.model.shows_tonics()).is_false()
	_gs.add_tonic()
	_tick()
	assert_int(_p().hud_view.model.tonics).is_equal(1)
	assert_bool(_p().hud_view.model.shows_tonics()).is_true()
	_hp().current = 40.0
	_tick(true)
	assert_bool(_p().hud_view.model.shows_tonics()).is_false()


func test_a_wipe_keeps_the_tonics() -> void:
	_field(2)
	for s: HeroSlot in _p().party.slots:
		s.health.current = 1.0
	_p().take_damage(1000.0)
	_wait(0.3)
	_p().take_damage(1000.0)
	_router.respawn_after_wipe()
	assert_float(_hp().fraction()).is_equal(1.0)
	assert_int(_gs.data.tonics).is_equal(2)
	assert_int(_on_disk().tonics).is_equal(2)


func test_two_players_share_the_belt_but_not_the_gap() -> void:
	_field(2, 2)
	for i: int in [1, 2]:
		_hp(i).current = 20.0
		_tick(true, _p(i))
	assert_float(_hp(1).current).is_equal_approx(69.0, 0.001)
	assert_float(_hp(2).current).is_equal_approx(69.0, 0.001)
	assert_int(_gs.data.tonics).is_equal(0)
	_tick(false, _p(1))
	assert_bool(_p(1).hud_view.model.shows_tonics()).is_false()


func test_the_live_tuning_counts() -> void:
	_field(1)
	Tuning.economy.tonic_heal = 0.5
	_hp().current = 10.0
	_tick(true)
	assert_float(_hp().current).is_equal_approx(80.0, 0.001)
	assert_array(_labels()).is_equal(["+50%"])


# --- the boss and mini-boss arenas ---

func test_it_works_in_the_boss_fight() -> void:
	_field(1)
	_go(WorldMap.GREAT_TALLY_WORKS, WorldMap.TALLY_WORKS_DOOR_SPAWN)
	var arena: BossArena = _router.current_region().get_node("BossArena") as BossArena
	arena.start_fight()
	_hp().current = 40.0
	_tick(true)
	assert_float(_hp().current).is_equal_approx(89.0, 0.001)
	assert_bool(arena.is_fighting()).is_true()


func test_it_works_against_ame1() -> void:
	_field(1)
	_gs.data.quests[DeathAndTaxes.QUEST] = {"stage": DeathAndTaxes.AME1_STAGE, "done": false}
	var r: Region = _arena("impound_vault")
	var arena: Ame1Arena = r.get_node("Ame1Arena") as Ame1Arena
	arena._setup()
	arena.start_fight()
	_drink_in(r)
	assert_bool(arena.boss.alive).is_true()


func test_it_works_in_a_tax_arena_bout() -> void:
	_field(1)
	_gs.data.set_flag(QuestGate.standin_flag(&"duelist"), true)
	_gs.data.quests[EnGarde.QUEST] = {"stage": EnGarde.BOUTS_STAGE, "done": false}
	var r: Region = _arena("tax_arena")
	var arena: EnGardeArena = r.get_node("EnGardeArena") as EnGardeArena
	arena._setup()
	assert_bool(arena.call_bout()).is_true()
	_drink_in(r)
	assert_int(arena.state).is_equal(EnGardeArena.State.BOUT)


func _arena(id: String) -> Region:
	var r: Region = (load("res://scenes/regions/citadel/interiors/%s.tscn" % id)
		as PackedScene).instantiate() as Region
	r.game_state = _gs
	r.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(r)
	auto_free(r)
	return r


func _drink_in(r: Region) -> void:
	var p: Player = r.player(1)
	p.party.active_slot().health.current = 40.0
	_tick(true, p)
	assert_float(p.party.active_slot().health.current).is_equal_approx(89.0, 0.001)
	assert_int(_gs.data.tonics).is_equal(0)


# --- max HP ---

@warning_ignore("unused_parameter")
func test_max_hp_for_every_hero(certificates: int, soup: bool, share: float,
		test_parameters := [
			[0, false, 1.0], [1, false, 1.05], [6, false, 1.3],
			[0, true, 1.15], [1, true, 1.2], [6, true, 1.45]]) -> void:
	_field()
	_certificates(certificates)
	if soup:
		assert_bool(_gs.use_until_rest(ConsumableRules.SOUP)).is_true()
	_tick()
	for hero: StringName in BASE:
		_assert_max(hero, roundf(float(BASE[hero]) * share))
		assert_float(_p().slot_for(hero).health.fraction()).is_equal(1.0)


func test_a_certificate_gives_a_hurt_hero_its_hp_at_once_and_only_once() -> void:
	_field()
	_hp().current = 40.0
	assert_bool(_gs.give_certificate(&"citadel")).is_true()
	assert_bool(_gs.give_certificate(&"citadel")).is_false()
	assert_bool(_gs.give_certificate(&"atlantis")).is_false()
	for i: int in 5:
		_tick()
	assert_float(_hp().max_hp).is_equal(147.0)
	assert_float(_hp().current).is_equal(47.0)
	assert_array(_on_disk().health_certificates).is_equal([&"citadel"])


func test_a_certificate_survives_everything() -> void:
	var r: Region = _field()
	_gs.give_certificate(&"citadel")
	_tick()
	r.rest_at(r.campfire(&"field"))
	_assert_max(&"brute", 147.0)
	_tick()
	_p().step(DT, Vector2.ZERO, Vector2.ZERO, false, true)
	assert_str(String(_p().active_hero_id())).is_equal("gunslinger")
	assert_float(_hp().max_hp).is_equal(84.0)
	_p().change_party([&"vampire", &"brute"] as Array[StringName])
	assert_float(_hp().max_hp).is_equal(105.0)
	_router.respawn_after_wipe()
	_assert_max(&"brute", 147.0)
	assert_float(_hp().fraction()).is_equal(1.0)
	# Another scene keeps the HP as it was, with no free heal on the way.
	_hp().current = 30.0
	var hero: StringName = _p().active_hero_id()
	_go(WorldMap.CAMP, &"camp_fire")
	_tick()
	assert_float(_p().slot_for(hero).health.current).is_equal(30.0)
	_assert_max(&"brute", 147.0)
	# Quit and continue.
	_gs.save()
	_gs.end_game()
	assert_bool(_gs.continue_game()).is_true()
	_router.start_game()
	_assert_max(&"brute", 147.0)
	_assert_max(&"vampire", 105.0)
	assert_float(_hp().fraction()).is_equal(1.0)


func test_soup_ends_exactly_at_the_base_on_a_rest_and_on_a_wipe() -> void:
	var r: Region = _field()
	for wipe: bool in [false, true]:
		assert_bool(_gs.use_until_rest(ConsumableRules.SOUP)).is_true()
		assert_bool(_gs.use_until_rest(ConsumableRules.SOUP)).is_false()
		_tick()
		_assert_max(&"brute", 161.0)
		if wipe:
			_router.respawn_after_wipe()
		else:
			r.rest_at(r.campfire(&"field"))
		for hero: StringName in BASE:
			_assert_max(hero, BASE[hero])
			assert_float(_p().slot_for(hero).health.current).is_equal(BASE[hero])
		assert_float(_p().hud_view.model.active_max_hp).is_equal(140.0)
		assert_array(_on_disk().until_rest).is_empty()


func test_soup_survives_quit_and_continue() -> void:
	_field()
	_gs.use_until_rest(ConsumableRules.SOUP)
	_gs.end_game()
	assert_bool(_gs.continue_game()).is_true()
	_router.start_game()
	_assert_max(&"brute", 161.0)


func test_soup_reaches_both_players_and_revives_nobody() -> void:
	_field(0, 2)
	_p(2).party.stowed_slot().health.current = 0.0
	_gs.use_until_rest(ConsumableRules.SOUP)
	for i: int in [1, 2]:
		_tick(false, _p(i))
		assert_float(_hp(i).max_hp).is_equal(161.0)
	assert_bool(_p(2).party.stowed_slot().is_dead()).is_true()


# --- F1 ---

func test_the_f1_certificate_and_soup_buttons() -> void:
	_field()
	var panel: Node = auto_free(PANEL.new())
	panel.game_state = _gs
	add_child(panel)
	panel.give_certificate_button.pressed.emit()
	panel.eat_soup_button.pressed.emit()
	assert_bool(panel.give_certificate()).is_false()
	assert_bool(panel.eat_soup()).is_false()
	_tick()
	_assert_max(&"brute", 168.0)
	assert_array(_on_disk().health_certificates).is_equal([&"citadel"])
	assert_array(_on_disk().until_rest).is_equal([&"soup"])
