extends GdUnitTestSuite
## Slice 3 chunk 1, plan section 4.1: roster and party selection at a
## Campfire (in the Lab), Rest healing the whole roster, Travel gone from
## the Campfire menu, per-player parties, and the F1 Recruit Vampire button.
##
## Every test uses its own GameState on a temporary save directory and its
## own SceneRouter, as in world_test.gd.

const GAME_STATE: GDScript = preload("res://src/autoload/game_state.gd")
const SCENE_ROUTER: GDScript = preload("res://src/world/scene_router.gd")

var _dir: String
var _gs: Node
var _router: Node
var _host: Node2D


func before_test() -> void:
	_dir = create_temp_dir("party_%d" % Time.get_ticks_usec())
	_gs = auto_free(GAME_STATE.new())
	_gs.configure(SaveStore.new(_dir))
	add_child(_gs)
	_host = auto_free(Node2D.new())
	add_child(_host)
	_router = auto_free(SCENE_ROUTER.new())
	_router.configure(_gs, _host)
	add_child(_router)


func after_test() -> void:
	SaveStoreTestHelper.remove_tree(_dir)


# --- helpers ---

func _lab(recruit_vampire: bool = true) -> Region:
	_gs.new_game()
	if recruit_vampire:
		_gs.recruit_hero(&"vampire")
	_router.start_game()
	_router.go_to(WorldMap.LAB, WorldMap.LAB_START_SPAWN)
	return _region()


func _region() -> Region:
	return _router.current_region()


func _p(index: int = 1) -> Player:
	return _region().player(index)


func _menu(index: int = 1) -> CampfireMenu:
	var p: Player = _p(index)
	_region().campfire(WorldMap.LAB_CAMPFIRE).interact(p)
	return p.modal as CampfireMenu


func _party_page(index: int = 1) -> CampfireMenu:
	var menu: CampfireMenu = _menu(index)
	assert_bool(menu.select_item("Party")).is_true()
	menu.choose()
	assert_int(menu.page).is_equal(CampfireMenu.Page.PARTY)
	return menu


## Presses the hero's row on the Party page.
func _press(menu: CampfireMenu, id: StringName) -> void:
	menu.select(menu.pending.recruited.find(id))
	menu.choose()


## From the default party (Brute, Gunslinger) to Vampire, Brute.
func _pick_vampire_brute(menu: CampfireMenu) -> void:
	_press(menu, &"gunslinger")  # to the front
	_press(menu, &"gunslinger")  # out
	_press(menu, &"vampire")  # in, second
	_press(menu, &"vampire")  # to the front


func _ids(a: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	for id: Variant in a:
		out.append(StringName(id))
	return out


func _hp(p: Player, id: StringName) -> float:
	return p.slot_for(id).health.current


func _on_disk() -> SaveData:
	return SaveStore.new(_dir).read().data


# --- the menu ---

func test_the_campfire_menu_has_rest_party_map_and_ledger_and_no_travel() -> void:
	_lab()
	var menu: CampfireMenu = _menu()
	assert_array(menu.items()).is_equal(["Rest", "Party", "Map", "Ledger"])
	assert_bool(menu.items().has("Travel")).is_false()
	assert_bool(_region().has_method(&"travel_to")).is_false()


func test_the_party_page_lists_the_roster_with_party_places() -> void:
	_lab()
	var menu: CampfireMenu = _party_page()
	assert_array(menu.items()).is_equal(["[1] Brute", "[2] Gunslinger", "[ ] Vampire"])
	assert_array(menu.info_lines()).is_equal([CampfireMenu.PARTY_HINT])


func test_with_two_heroes_recruited_the_page_only_swaps_order() -> void:
	_lab(false)
	var menu: CampfireMenu = _party_page()
	assert_array(menu.items()).is_equal(["[1] Brute", "[2] Gunslinger"])
	assert_array(menu.info_lines()).is_equal([CampfireMenu.PARTY_ORDER_HINT])
	_press(menu, &"brute")
	assert_array(menu.items()).is_equal(["[1] Brute", "[2] Gunslinger"])
	_press(menu, &"gunslinger")
	assert_array(menu.items()).is_equal(["[2] Brute", "[1] Gunslinger"])
	menu.back()
	assert_array(_p().party_ids()).is_equal(_ids(["gunslinger", "brute"]))


func test_choose_vampire_and_brute_and_leave_with_the_vampire_active() -> void:
	_lab()
	var menu: CampfireMenu = _party_page()
	_pick_vampire_brute(menu)
	assert_array(menu.items()).is_equal(["[2] Brute", "[ ] Gunslinger", "[1] Vampire"])
	# Nothing changes until the page is confirmed.
	assert_array(_p().party_ids()).is_equal(_ids(["brute", "gunslinger"]))
	menu.back()
	assert_int(menu.page).is_equal(CampfireMenu.Page.MAIN)
	assert_array(_p().party_ids()).is_equal(_ids(["vampire", "brute"]))
	assert_str(String(_p().active_hero_id())).is_equal("vampire")
	menu.back()
	assert_bool(_p().has_modal()).is_false()
	# Leave and swap.
	assert_bool(_p().party.request_swap()).is_true()
	assert_str(String(_p().active_hero_id())).is_equal("brute")


func test_the_party_choice_is_saved_and_survives_a_scene_change_and_continue() -> void:
	_lab()
	var menu: CampfireMenu = _party_page()
	_pick_vampire_brute(menu)
	menu.back()
	assert_array(_gs.data.party).is_equal(_ids(["vampire", "brute"]))
	assert_array(_on_disk().party).is_equal(_ids(["vampire", "brute"]))
	_router.go_to(WorldMap.CAMP, &"camp_fire")
	assert_array(_p().party_ids()).is_equal(_ids(["vampire", "brute"]))
	assert_bool(_gs.continue_game()).is_true()
	_router.start_game()
	assert_array(_p().party_ids()).is_equal(_ids(["vampire", "brute"]))


func test_any_two_of_three_in_any_order() -> void:
	_lab()
	for pair: Array in [["brute", "gunslinger"], ["gunslinger", "brute"],
			["brute", "vampire"], ["vampire", "brute"],
			["gunslinger", "vampire"], ["vampire", "gunslinger"]]:
		var menu: CampfireMenu = _party_page()
		while not menu.pending.party.is_empty():
			_press(menu, menu.pending.party[0])
		_press(menu, StringName(pair[0]))
		_press(menu, StringName(pair[1]))
		menu.back()
		menu.back()
		assert_array(_p().party_ids()).is_equal(_ids(pair))
		assert_str(String(_p().active_hero_id())).is_equal(String(pair[0]))


func test_the_first_hero_is_active_on_leaving_even_after_a_swap() -> void:
	_lab()
	_p().party.request_swap()
	assert_str(String(_p().active_hero_id())).is_equal("gunslinger")
	var menu: CampfireMenu = _party_page()
	menu.back()
	assert_str(String(_p().active_hero_id())).is_equal("brute")
	assert_int(_p().party.active).is_equal(0)


# --- HP and cooldowns ---

func test_changing_the_party_does_not_heal() -> void:
	_lab()
	_p().take_damage(40.0)
	var brute_hp: float = _hp(_p(), &"brute")
	assert_float(brute_hp).is_less(140.0)
	var menu: CampfireMenu = _party_page()
	_pick_vampire_brute(menu)
	menu.back()
	assert_float(_hp(_p(), &"brute")).is_equal(brute_hp)
	assert_float(_p().party.slots[1].health.current).is_equal(brute_hp)


func test_the_active_heros_cooldowns_follow_it() -> void:
	_lab()
	_p().party.slots[0].skill_cd.start()
	_p().party.slots[0].dash.cooldown.start()
	var menu: CampfireMenu = _party_page()
	_pick_vampire_brute(menu)
	menu.back()
	var brute: HeroSlot = _p().party.slots[1]
	assert_str(String(brute.hero_id())).is_equal("brute")
	assert_bool(brute.skill_cd.is_ready()).is_false()
	assert_bool(brute.dash.cooldown.is_ready()).is_false()


func test_a_benched_hero_keeps_its_hp_until_a_rest() -> void:
	_lab()
	_p().party.request_swap()
	_p().party.tick(1.0)  # past the swap invulnerability
	_p().take_damage(30.0)
	var gun_hp: float = _hp(_p(), &"gunslinger")
	assert_float(gun_hp).is_equal(50.0)
	var menu: CampfireMenu = _party_page()
	_pick_vampire_brute(menu)
	menu.back()
	menu.close()
	# Benched across a scene change and back.
	_router.go_to(WorldMap.CAMP, &"camp_fire")
	_router.go_to(WorldMap.LAB, WorldMap.LAB_START_SPAWN)
	assert_float(_hp(_p(), &"gunslinger")).is_equal(gun_hp)
	menu = _party_page()
	_press(menu, &"brute")  # to the front
	_press(menu, &"brute")  # out
	_press(menu, &"gunslinger")  # in, second
	menu.back()
	assert_array(_p().party_ids()).is_equal(_ids(["vampire", "gunslinger"]))
	assert_float(_p().party.slots[1].health.current).is_equal(gun_hp)


func test_rest_heals_and_revives_benched_heroes() -> void:
	_lab()
	var menu: CampfireMenu = _party_page()
	_pick_vampire_brute(menu)
	menu.back()
	_p().slot_for(&"gunslinger").health.current = 0.0
	_p().slot_for(&"gunslinger").skill_cd.start()
	_p().take_damage(25.0)
	assert_bool(_p().down_heroes().has(&"gunslinger")).is_true()
	assert_bool(menu.select_item("Rest")).is_true()
	menu.choose()
	menu.choose()  # Wake at: the current phase (Slice 4 section 2)
	for id: StringName in [&"brute", &"gunslinger", &"vampire"]:
		var slot: HeroSlot = _p().slot_for(id)
		assert_float(slot.health.fraction()).is_equal(1.0)
	assert_bool(_p().slot_for(&"gunslinger").skill_cd.is_ready()).is_true()
	assert_array(_p().down_heroes()).is_empty()


func test_a_downed_hero_is_marked_on_the_party_page() -> void:
	_lab()
	_p().slot_for(&"vampire").health.current = 0.0
	var menu: CampfireMenu = _party_page()
	assert_str(menu.items()[2]).is_equal("[ ] Vampire" + CampfireMenu.DOWN)


func test_the_page_refuses_to_close_without_a_living_hero() -> void:
	_lab()
	_p().slot_for(&"vampire").health.current = 0.0
	var menu: CampfireMenu = _party_page()
	_press(menu, &"brute")  # out
	_press(menu, &"gunslinger")  # out
	menu.back()
	assert_int(menu.page).is_equal(CampfireMenu.Page.PARTY)
	assert_array(menu.info_lines()).is_equal([CampfireMenu.PARTY_REFUSED])
	_press(menu, &"vampire")  # in, but down
	menu.back()
	assert_int(menu.page).is_equal(CampfireMenu.Page.PARTY)
	assert_array(_p().party_ids()).is_equal(_ids(["brute", "gunslinger"]))
	_press(menu, &"brute")
	assert_array(menu.info_lines()).is_equal([CampfireMenu.PARTY_HINT])
	menu.back()
	assert_int(menu.page).is_equal(CampfireMenu.Page.MAIN)
	# A downed first hero hands over to the living one.
	assert_array(_p().party_ids()).is_equal(_ids(["vampire", "brute"]))
	assert_str(String(_p().active_hero_id())).is_equal("brute")


func test_a_party_of_one_leaves_and_cannot_swap() -> void:
	_lab()
	var menu: CampfireMenu = _party_page()
	_press(menu, &"brute")  # out
	menu.back()
	assert_array(_p().party_ids()).is_equal(_ids(["gunslinger"]))
	assert_bool(_p().party.can_swap()).is_false()
	assert_bool(_p().partner_skill_ready()).is_false()
	_p().refresh_hud()
	assert_str(String(_p().hud_view.model.partner_hero)).is_equal("")


# --- 2P-readiness and the F1 button ---

func test_two_rigs_each_pick_their_own_party() -> void:
	_gs.player_count = 2
	_lab()
	var menu2: CampfireMenu = _party_page(2)
	assert_object(menu2.get_parent()).is_same(_p(2).get_node("HUD"))
	assert_bool(_p(1).has_modal()).is_false()
	_press(menu2, &"brute")  # out
	_press(menu2, &"vampire")  # in, second
	menu2.back()
	assert_array(_p(2).party_ids()).is_equal(_ids(["gunslinger", "vampire"]))
	assert_array(_p(1).party_ids()).is_equal(_ids(["brute", "gunslinger"]))
	assert_array(_gs.data.party).is_equal(_ids(["brute", "gunslinger"]))
	var menu1: CampfireMenu = _party_page(1)
	_pick_vampire_brute(menu1)
	menu1.back()
	assert_array(_p(1).party_ids()).is_equal(_ids(["vampire", "brute"]))
	assert_array(_p(2).party_ids()).is_equal(_ids(["gunslinger", "vampire"]))
	_router.go_to(WorldMap.CAMP, &"camp_fire")
	assert_array(_p(1).party_ids()).is_equal(_ids(["vampire", "brute"]))
	assert_array(_p(2).party_ids()).is_equal(_ids(["gunslinger", "vampire"]))


func test_recruit_vampire_button_adds_him_to_the_roster_and_saves() -> void:
	_lab(false)
	var panel: TuningPanel = _region().get_node("TuningPanel") as TuningPanel
	assert_str(panel.recruit_vampire_button.text).is_equal("Recruit Vampire")
	panel.recruit_vampire_button.pressed.emit()
	assert_array(_gs.data.roster).is_equal(_ids(["brute", "gunslinger", "vampire"]))
	assert_array(_on_disk().roster).is_equal(_ids(["brute", "gunslinger", "vampire"]))
	assert_array(_p().party_ids()).is_equal(_ids(["brute", "gunslinger"]))
	var menu: CampfireMenu = _party_page()
	assert_array(menu.items()).is_equal(["[1] Brute", "[2] Gunslinger", "[ ] Vampire"])
	panel.recruit_vampire()
	assert_array(_gs.data.roster).is_equal(_ids(["brute", "gunslinger", "vampire"]))


func test_recruit_hero_refuses_unknown_and_repeated_heroes() -> void:
	_gs.new_game()
	assert_bool(_gs.recruit_hero(&"minotaur")).is_false()
	assert_bool(_gs.recruit_hero(&"brute")).is_false()
	assert_bool(_gs.recruit_hero(&"vampire")).is_true()
	assert_bool(_gs.recruit_hero(&"vampire")).is_false()


# --- on screen (regression: the menu used to sit at (-150, -110), off screen) ---

func test_campfire_menu_is_centred_on_screen() -> void:
	_lab()
	var menu: CampfireMenu = _menu()
	var screen := Rect2(Vector2.ZERO, menu.get_viewport_rect().size)
	var rect: Rect2 = menu.get_global_rect()
	assert_bool(screen.encloses(rect)).override_failure_message(
		"menu %s is not inside the screen %s" % [rect, screen]).is_true()
	assert_float(rect.get_center().x).is_equal_approx(screen.get_center().x, 1.0)
